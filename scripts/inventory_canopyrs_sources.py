#!/usr/bin/env python3
"""Pinned upstream sources of the CanopyRS imagery arm: record them or check them.

Metadata only. The script reads JSON from the Hugging Face Hub's model API
and the GitHub REST API: commit objects (identity and date, without the
changed files or patches), file lists, sizes, git blob ids and the SHA-256
that the Hub publishes for files stored with Git Large File Storage (LFS). It
never downloads model weights or the contents of any file, and never
executes anything it fetches. Requests carry a generic User-Agent and no
credentials.

    python3 scripts/inventory_canopyrs_sources.py [MODE=check] \
        [SOURCES=docs/canopyrs-arm-sources.json]
    python3 scripts/inventory_canopyrs_sources.py MODE=record \
        SOURCES=<pins.json> OUT=<new.json>

check   Fetches the metadata of every pinned revision in SOURCES and compares
        it with the recorded values. Exits 0 when everything matches. Any
        difference in a revision's identity, file list, size, blob id,
        published SHA-256, licence tag or gating prints the differences and
        "REFUSED" and exits 1, and so does a pinned revision, commit or
        repository that the API no longer finds (HTTP 401 or 404). A request
        that fails for another reason exits 2, with its own message when the
        API reports rate limiting. Whether a Hub
        repository's main branch has moved past the pinned revision is
        reported and does not fail the check, because the pin, not main, is
        what the arm uses.
record  Reads the pins (repositories, commits, revisions, tracked paths and
        the descriptive fields) from SOURCES, fetches their metadata and writes
        a complete record to OUT, which must not exist yet.
"""
import datetime
import json
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
DEFAULT_SOURCES = REPO / 'docs' / 'canopyrs-arm-sources.json'
USER_AGENT = 'canopyrs-inventory-client'
ALLOWED_HOSTS = {'huggingface.co', 'api.github.com'}
SHA40 = re.compile(r'^[0-9a-f]{40}$')
SHA64 = re.compile(r'^[0-9a-f]{64}$')
KEYS = {'MODE', 'SOURCES', 'OUT'}
# Fields of an entry that the script fetches; everything else is descriptive
# and copied unchanged from the pins by MODE=record.
HF_FETCHED = ('revision_date', 'licence_tag', 'gated', 'accessed_utc', 'files')
GH_FETCHED = ('commit_date', 'licence_spdx', 'accessed_utc', 'files')


class Refused(Exception):
    """A pinned source cannot be confirmed; the run must not continue."""


class RateLimited(Exception):
    """The API refused the request for its rate limit; nothing was checked."""


def parse_args(argv):
    """KEY=VALUE arguments as a dict; unknown or malformed keys are refused."""
    args = {}
    for a in argv:
        if '=' not in a:
            raise SystemExit(f'expected KEY=VALUE, got: {a}')
        k, v = a.split('=', 1)
        if k not in KEYS:
            raise SystemExit(f'unknown argument: {k} (known: {", ".join(sorted(KEYS))})')
        args[k] = v
    mode = args.get('MODE', 'check')
    if mode not in ('check', 'record'):
        raise SystemExit(f'MODE must be check or record, got: {mode}')
    if mode == 'record' and 'OUT' not in args:
        raise SystemExit('MODE=record needs OUT=<new file>')
    args['MODE'] = mode
    return args


def utc_now():
    return datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')


def require_sha(value, what, pattern=SHA40):
    if not isinstance(value, str) or not pattern.match(value):
        raise Refused(f'{what} must be a full lowercase hex digest, got: {value!r}')
    return value


def check_url(url):
    """Only HTTPS requests to the two metadata APIs are allowed."""
    u = urllib.parse.urlsplit(url)
    if u.scheme != 'https' or u.hostname not in ALLOWED_HOSTS:
        raise Refused(f'refusing to contact {url}')
    if u.hostname == 'huggingface.co' and not u.path.startswith('/api/'):
        raise Refused(f'refusing a non-API Hub URL (it could serve file contents): {url}')
    return url


def hf_revision_url(repo, revision):
    return check_url(f'https://huggingface.co/api/models/{repo}/revision/{revision}')


def hf_main_url(repo):
    return check_url(f'https://huggingface.co/api/models/{repo}/revision/main')


def hf_tree_url(repo, revision):
    return check_url(f'https://huggingface.co/api/models/{repo}/tree/{revision}?recursive=true')


def gh_commit_url(repo, commit):
    # The git commit object only: the /commits/ endpoint would add the
    # changed files with their patches.
    return check_url(f'https://api.github.com/repos/{repo}/git/commits/{commit}')


def gh_tree_url(repo, commit):
    return check_url(f'https://api.github.com/repos/{repo}/git/trees/{commit}?recursive=1')


def gh_repo_url(repo):
    return check_url(f'https://api.github.com/repos/{repo}')


def next_link(link_header):
    """The rel="next" URL of an HTTP Link header, or None."""
    for part in (link_header or '').split(','):
        m = re.match(r'\s*<([^>]+)>\s*;\s*rel="next"', part)
        if m:
            return m.group(1)
    return None


class _CheckedRedirect(urllib.request.HTTPRedirectHandler):
    """Follow a redirect only to another allowed metadata URL."""

    def redirect_request(self, req, fp, code, msg, headers, newurl):
        check_url(newurl)
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def http_fetch(url, opener=None):
    """GET one metadata URL; returns (parsed JSON, next page URL or None).

    A missing or inaccessible resource (HTTP 401 or 404) is a refusal: a
    pinned revision that has vanished cannot be confirmed. Rate limiting
    (HTTP 429, or 403 with no requests remaining) raises RateLimited; any
    other failure propagates as OSError.
    """
    req = urllib.request.Request(check_url(url), headers={
        'User-Agent': USER_AGENT, 'Accept': 'application/json'})
    opener = opener or urllib.request.build_opener(_CheckedRedirect())
    try:
        resp = opener.open(req, timeout=60)
    except urllib.error.HTTPError as e:
        if e.code in (401, 404):
            raise Refused(f'{url} answered HTTP {e.code}: the pinned resource is '
                          'missing or no longer public') from None
        remaining = e.headers.get('X-RateLimit-Remaining') if e.headers else None
        if e.code == 429 or (e.code == 403 and remaining == '0'):
            reset = e.headers.get('X-RateLimit-Reset') if e.headers else None
            when = (datetime.datetime.fromtimestamp(int(reset), datetime.timezone.utc)
                    .strftime('%Y-%m-%dT%H:%M:%SZ') if reset and reset.isdigit() else 'later')
            raise RateLimited(f'{url} is rate limited; try again after {when}') from None
        raise
    with resp:
        ctype = resp.headers.get('Content-Type', '')
        if 'json' not in ctype:
            raise Refused(f'{url} answered {ctype!r}, not JSON')
        body = resp.read(20 * 1024 * 1024 + 1)
        if len(body) > 20 * 1024 * 1024:
            raise Refused(f'{url} answered more than 20 MiB of metadata')
        return json.loads(body.decode('utf-8')), next_link(resp.headers.get('Link'))


def fetch_all(fetch, url):
    """Follow Link pagination and concatenate list pages."""
    data, nxt = fetch(url)
    if not isinstance(data, list):
        return data
    out = list(data)
    seen = {url}
    while nxt:
        if nxt in seen:
            raise Refused(f'pagination loops at {nxt}')
        seen.add(nxt)
        page, nxt = fetch(nxt)
        if not isinstance(page, list):
            raise Refused(f'page {nxt} is not a list')
        out.extend(page)
    return out


def normalize_hf_tree(entries):
    """Hub tree entries -> sorted file records (directories are skipped).

    Each record holds the path, the size, the git blob id and, for files the
    Hub stores with Git LFS, the SHA-256 it publishes for the file's content.
    """
    if not isinstance(entries, list):
        raise Refused('Hub tree is not a list')
    files = []
    for e in entries:
        if not isinstance(e, dict) or 'path' not in e or 'type' not in e:
            raise Refused(f'malformed Hub tree entry: {e!r}')
        if e['type'] == 'directory':
            continue
        if e['type'] != 'file':
            raise Refused(f'unexpected Hub tree entry type {e["type"]!r} at {e["path"]}')
        lfs = e.get('lfs')
        sha256 = None
        if lfs is not None:
            sha256 = require_sha(lfs.get('oid'), f'LFS SHA-256 of {e["path"]}', SHA64)
            if lfs.get('size') != e.get('size'):
                raise Refused(f'LFS size and file size differ for {e["path"]}')
        if not isinstance(e.get('size'), int) or e['size'] < 0:
            raise Refused(f'bad size for {e["path"]}')
        files.append({'path': e['path'], 'size': e['size'],
                      'blob_id': require_sha(e.get('oid'), f'blob id of {e["path"]}'),
                      'lfs_sha256': sha256})
    files.sort(key=lambda f: f['path'])
    paths = [f['path'] for f in files]
    if len(set(paths)) != len(paths):
        raise Refused('duplicate paths in Hub tree')
    return files


def licence_tag(model_info):
    """The licence the Hub lists for a model: its card's licence, else its tag."""
    card = model_info.get('cardData') or {}
    if card.get('license'):
        return str(card['license'])
    tags = [t for t in model_info.get('tags', []) if t.startswith('license:')]
    return tags[0].split(':', 1)[1] if len(tags) == 1 else None


def select_gh_entries(tree, tracked):
    """Pick the tracked paths from a GitHub git tree.

    A tracked path ending in "/" selects every blob below that directory.
    Submodules (tree entries of type "commit") are recorded by their commit.
    Every tracked path must exist; a truncated tree is refused.
    """
    if tree.get('truncated'):
        raise Refused('GitHub tree listing is truncated; cannot verify')
    entries = {e['path']: e for e in tree.get('tree', [])}
    out = []
    for t in tracked:
        if t.endswith('/'):
            hits = sorted(p for p, e in entries.items()
                          if p.startswith(t) and e['type'] == 'blob')
            if not hits:
                raise Refused(f'no files under {t}')
        else:
            if t not in entries:
                raise Refused(f'tracked path {t} is not in the tree')
            hits = [t]
        for p in hits:
            e = entries[p]
            if e['type'] == 'blob':
                out.append({'path': p, 'type': 'blob', 'sha1': require_sha(e['sha'], p),
                            'size': e['size']})
            elif e['type'] == 'commit':
                out.append({'path': p, 'type': 'submodule', 'sha1': require_sha(e['sha'], p)})
            else:
                raise Refused(f'tracked path {p} is a {e["type"]}, not a file or submodule')
    out.sort(key=lambda f: f['path'])
    if len({f['path'] for f in out}) != len(out):
        raise Refused('a path is tracked twice')
    return out


def diff_files(recorded, fetched, label):
    """Differences between two file lists keyed by path, as readable lines."""
    rec = {f['path']: f for f in recorded}
    got = {f['path']: f for f in fetched}
    out = []
    for p in sorted(set(rec) - set(got)):
        out.append(f'{label}: recorded file missing now: {p}')
    for p in sorted(set(got) - set(rec)):
        out.append(f'{label}: file not in the record: {p}')
    for p in sorted(set(rec) & set(got)):
        for k in sorted(set(rec[p]) | set(got[p])):
            if rec[p].get(k) != got[p].get(k):
                out.append(f'{label}: {p}: {k} recorded {rec[p].get(k)!r}, now {got[p].get(k)!r}')
    return out


def fetch_hf(entry, fetch):
    """Fetched metadata of one pinned Hub revision, plus where main points."""
    repo = entry['repository']
    rev = require_sha(entry['revision'], f'revision of {repo}')
    info = fetch_all(fetch, hf_revision_url(repo, rev))
    if info.get('sha') != rev:
        raise Refused(f'{repo}: revision {rev} resolves to {info.get("sha")!r}')
    files = normalize_hf_tree(fetch_all(fetch, hf_tree_url(repo, rev)))
    main = fetch_all(fetch, hf_main_url(repo)).get('sha')
    got = {'revision_date': info.get('lastModified'), 'licence_tag': licence_tag(info),
           'gated': info.get('gated', False), 'accessed_utc': utc_now(), 'files': files}
    return got, main


def fetch_gh(entry, fetch, with_licence):
    """Fetched metadata of one pinned GitHub commit and its tracked paths."""
    repo = entry['repository']
    commit = require_sha(entry['commit'], f'commit of {repo}')
    c = fetch_all(fetch, gh_commit_url(repo, commit))
    if c.get('sha') != commit:
        raise Refused(f'{repo}: commit {commit} resolves to {c.get("sha")!r}')
    tree = fetch_all(fetch, gh_tree_url(repo, commit))
    got = {'commit_date': c['committer']['date'], 'accessed_utc': utc_now(),
           'files': select_gh_entries(tree, entry['tracked_paths'])}
    if with_licence:
        lic = fetch_all(fetch, gh_repo_url(repo)).get('license') or {}
        got['licence_spdx'] = lic.get('spdx_id')
    return got


def check(sources, fetch):
    """Compare every pin with fresh metadata. Returns (differences, notes)."""
    diffs, notes = [], []
    for e in sources.get('huggingface', []):
        label = f'{e["repository"]}@{e["revision"][:7]}'
        got, main = fetch_hf(e, fetch)
        for k in ('licence_tag', 'gated'):
            if e.get(k) != got[k]:
                diffs.append(f'{label}: {k} recorded {e.get(k)!r}, now {got[k]!r}')
        diffs.extend(diff_files(e['files'], got['files'], label))
        if main != e['revision']:
            notes.append(f'{label}: main now points to {main} (the pin is unchanged)')
        else:
            notes.append(f'{label}: main still points to the pinned revision')
    for e in sources.get('github', []):
        label = f'{e["repository"]}@{e["commit"][:7]}'
        got = fetch_gh(e, fetch, with_licence=False)
        if e.get('commit_date') != got['commit_date']:
            diffs.append(f'{label}: commit date recorded {e.get("commit_date")!r}, '
                         f'now {got["commit_date"]!r}')
        diffs.extend(diff_files(e['files'], got['files'], label))
    return diffs, notes


def record(pins, fetch):
    """A complete record: the pins' descriptive fields plus fetched metadata."""
    out = {k: v for k, v in pins.items() if k not in ('huggingface', 'github')}
    out['written_utc'] = utc_now()
    out['huggingface'] = []
    for e in pins.get('huggingface', []):
        got, main = fetch_hf(e, fetch)
        rec = {k: v for k, v in e.items() if k not in HF_FETCHED}
        rec.update(got)
        rec['main_at_access'] = main
        out['huggingface'].append(rec)
    out['github'] = []
    for e in pins.get('github', []):
        rec = {k: v for k, v in e.items() if k not in GH_FETCHED}
        rec.update(fetch_gh(e, fetch, with_licence=True))
        out['github'].append(rec)
    return out


def main(argv, fetch=http_fetch):
    args = parse_args(argv)
    src = Path(args.get('SOURCES', DEFAULT_SOURCES))
    sources = json.loads(src.read_text(encoding='utf-8'))
    try:
        if args['MODE'] == 'record':
            out = Path(args['OUT'])
            if out.exists():
                raise SystemExit(f'{out} exists; MODE=record writes a new file only')
            rec = record(sources, fetch)
            out.write_text(json.dumps(rec, indent=1, ensure_ascii=True) + '\n', encoding='utf-8')
            print(f'recorded {len(rec["huggingface"])} Hub revisions and '
                  f'{len(rec["github"])} GitHub commits -> {out}')
            return 0
        diffs, notes = check(sources, fetch)
    except Refused as e:
        print(f'REFUSED: {e}')
        return 1
    except RateLimited as e:
        print(f'RATE LIMITED: {e}; nothing was checked')
        return 2
    except (OSError, ValueError, KeyError) as e:
        print(f'REFUSED: could not read the metadata ({type(e).__name__}: {e})')
        return 2
    for n in notes:
        print(f'note: {n}')
    if diffs:
        for d in diffs:
            print(f'DIFF {d}')
        print(f'REFUSED: {len(diffs)} difference(s) from {src}')
        return 1
    n_hf = len(sources.get('huggingface', []))
    n_gh = len(sources.get('github', []))
    print(f'OK: {n_hf} Hub revisions and {n_gh} GitHub commits match {src}')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
