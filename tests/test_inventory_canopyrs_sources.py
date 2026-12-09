"""Regressions for scripts/inventory_canopyrs_sources.py.

Pure logic only: every test serves the Hub and GitHub responses from an
in-memory fake, so nothing touches the network. The last tests read the
committed docs/canopyrs-arm-sources.json and check that it is well formed and
that recording and checking agree on it.

From the repository root:

    python3 -m unittest discover -s tests -p 'test_inventory_canopyrs_sources.py'
"""
import contextlib
import copy
import email.message
import importlib.util
import io
import json
import tempfile
import unittest
import urllib.error
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location(
    'inventory', ROOT / 'scripts' / 'inventory_canopyrs_sources.py')
inv = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(inv)

REV = 'a' * 40
COMMIT = 'b' * 40
SUB = 'c' * 40
WEIGHTS_SHA = 'd' * 64


def hf_tree(weights_sha=WEIGHTS_SHA, weights_size=1000):
    return [
        {'type': 'file', 'path': 'README.md', 'size': 31, 'oid': '1' * 40},
        {'type': 'directory', 'path': 'sub', 'size': 0, 'oid': '2' * 40},
        {'type': 'file', 'path': 'model_best.pth', 'size': weights_size, 'oid': '3' * 40,
         'lfs': {'oid': weights_sha, 'size': weights_size, 'pointerSize': 134}},
    ]


def gh_tree(truncated=False):
    return {'sha': COMMIT, 'truncated': truncated, 'tree': [
        {'path': 'README.md', 'type': 'blob', 'sha': '4' * 40, 'size': 10},
        {'path': 'cfg', 'type': 'tree', 'sha': '5' * 40},
        {'path': 'cfg/a.yaml', 'type': 'blob', 'sha': '6' * 40, 'size': 20},
        {'path': 'cfg/b.yaml', 'type': 'blob', 'sha': '7' * 40, 'size': 30},
        {'path': 'detrex', 'type': 'commit', 'sha': SUB},
    ]}


def pins():
    return {
        'study': 'test',
        'huggingface': [{'role': 'detector', 'repository': 'Org/model', 'revision': REV}],
        'github': [{'role': 'code', 'repository': 'org/code', 'commit': COMMIT,
                    'tracked_paths': ['README.md', 'cfg/', 'detrex']}],
    }


class FakeApi:
    """Serves Hub and GitHub metadata responses keyed by URL."""

    def __init__(self, tree=None, main=REV, resolves=REV, gtree=None, licence='apache-2.0',
                 gated=False, missing=()):
        self.missing = set(missing)
        self.responses = {
            inv.hf_revision_url('Org/model', REV): {
                'sha': resolves, 'lastModified': '2025-05-15T20:23:32.000Z',
                'cardData': {'license': licence}, 'tags': [f'license:{licence}'],
                'gated': gated},
            inv.hf_tree_url('Org/model', REV): hf_tree() if tree is None else tree,
            inv.hf_main_url('Org/model'): {'sha': main},
            inv.gh_commit_url('org/code', COMMIT): {
                'sha': COMMIT, 'committer': {'date': '2026-09-05T19:25:12Z'}},
            inv.gh_tree_url('org/code', COMMIT): gh_tree() if gtree is None else gtree,
            inv.gh_repo_url('org/code'): {'license': {'spdx_id': 'Apache-2.0'}},
        }
        self.urls = []

    def __call__(self, url):
        self.urls.append(url)
        if url in self.missing:
            raise inv.Refused(f'{url} answered HTTP 404')
        if url not in self.responses:
            raise OSError(f'unexpected request {url}')
        return copy.deepcopy(self.responses[url]), None


def recorded():
    return inv.record(pins(), FakeApi())


class ArgumentTests(unittest.TestCase):
    def test_defaults_and_modes(self):
        self.assertEqual(inv.parse_args([])['MODE'], 'check')
        a = inv.parse_args(['MODE=record', 'OUT=x.json', 'SOURCES=y.json'])
        self.assertEqual((a['MODE'], a['OUT'], a['SOURCES']), ('record', 'x.json', 'y.json'))

    def test_refusals(self):
        for argv in (['MODE=record'], ['MODE=delete'], ['OUTTAG=x'], ['SOURCES']):
            with self.assertRaises(SystemExit, msg=argv):
                inv.parse_args(argv)

    def test_value_may_contain_equals(self):
        self.assertEqual(inv.parse_args(['SOURCES=a=b.json'])['SOURCES'], 'a=b.json')


class UrlTests(unittest.TestCase):
    def test_only_metadata_endpoints(self):
        self.assertTrue(inv.check_url('https://huggingface.co/api/models/a/b/revision/main'))
        self.assertTrue(inv.check_url('https://api.github.com/repos/a/b'))
        for bad in ('http://huggingface.co/api/models/a/b',
                    'https://huggingface.co/a/b/resolve/main/model_best.pth',
                    'https://api.github.com.example.org/repos/a/b',
                    'https://raw.githubusercontent.com/a/b/main/x.py',
                    'https://github.com/a/b/archive/main.zip'):
            with self.assertRaises(inv.Refused, msg=bad):
                inv.check_url(bad)

    def test_redirects_are_checked(self):
        with self.assertRaises(inv.Refused):
            inv._CheckedRedirect().redirect_request(
                None, None, 301, 'Moved', {}, 'https://example.org/api/models/a/b')

    def test_url_builders(self):
        self.assertEqual(inv.hf_tree_url('Org/m', REV),
                         f'https://huggingface.co/api/models/Org/m/tree/{REV}?recursive=true')
        self.assertEqual(inv.gh_tree_url('o/r', COMMIT),
                         f'https://api.github.com/repos/o/r/git/trees/{COMMIT}?recursive=1')

    def test_next_link(self):
        h = '<https://huggingface.co/api/x?cursor=2>; rel="next", <https://h/y>; rel="last"'
        self.assertEqual(inv.next_link(h), 'https://huggingface.co/api/x?cursor=2')
        self.assertIsNone(inv.next_link(None))
        self.assertIsNone(inv.next_link('<https://h/y>; rel="last"'))


class PaginationTests(unittest.TestCase):
    def test_pages_are_joined_and_loops_refused(self):
        pages = {'https://huggingface.co/api/p1': ([1], 'https://huggingface.co/api/p2'),
                 'https://huggingface.co/api/p2': ([2], None)}
        self.assertEqual(inv.fetch_all(lambda u: pages[u], 'https://huggingface.co/api/p1'),
                         [1, 2])
        loop = {'https://huggingface.co/api/p1': ([1], 'https://huggingface.co/api/p1')}
        with self.assertRaises(inv.Refused):
            inv.fetch_all(lambda u: loop[u], 'https://huggingface.co/api/p1')


class HubTreeTests(unittest.TestCase):
    def test_normalize(self):
        files = inv.normalize_hf_tree(hf_tree())
        self.assertEqual([f['path'] for f in files], ['README.md', 'model_best.pth'])
        self.assertIsNone(files[0]['lfs_sha256'])
        self.assertEqual(files[1]['lfs_sha256'], WEIGHTS_SHA)
        self.assertEqual(files[1]['size'], 1000)

    def test_malformed_entries_refused(self):
        bad_lfs = hf_tree()
        bad_lfs[2]['lfs']['size'] = 999
        short_sha = hf_tree(weights_sha='abc')
        bad_oid = hf_tree()
        bad_oid[0]['oid'] = 'not-a-sha'
        dup = hf_tree() + [hf_tree()[0]]
        for tree in (bad_lfs, short_sha, bad_oid, dup, {'not': 'a list'},
                     [{'type': 'symlink', 'path': 'x'}]):
            with self.assertRaises(inv.Refused):
                inv.normalize_hf_tree(tree)

    def test_licence_tag(self):
        self.assertEqual(inv.licence_tag({'cardData': {'license': 'apache-2.0'}}), 'apache-2.0')
        self.assertEqual(inv.licence_tag({'tags': ['license:mit', 'x']}), 'mit')
        self.assertIsNone(inv.licence_tag({'tags': ['license:mit', 'license:apache-2.0']}))


class GithubTreeTests(unittest.TestCase):
    def test_select(self):
        sel = inv.select_gh_entries(gh_tree(), ['detrex', 'cfg/', 'README.md'])
        self.assertEqual([f['path'] for f in sel],
                         ['README.md', 'cfg/a.yaml', 'cfg/b.yaml', 'detrex'])
        self.assertEqual(sel[-1], {'path': 'detrex', 'type': 'submodule', 'sha1': SUB})
        self.assertEqual(sel[1]['size'], 20)

    def test_refusals(self):
        for tracked, tree in ((['missing.py'], gh_tree()), (['nothing/'], gh_tree()),
                              (['cfg'], gh_tree()), (['README.md'], gh_tree(truncated=True)),
                              (['README.md', 'README.md'], gh_tree())):
            with self.assertRaises(inv.Refused, msg=tracked):
                inv.select_gh_entries(tree, tracked)


class DiffTests(unittest.TestCase):
    def test_diff_files(self):
        a = [{'path': 'x', 'size': 1, 'h': 'p'}, {'path': 'y', 'size': 2, 'h': 'q'}]
        b = [{'path': 'x', 'size': 1, 'h': 'P'}, {'path': 'z', 'size': 3, 'h': 'r'}]
        d = inv.diff_files(a, b, 'L')
        self.assertEqual(len(d), 3)
        self.assertTrue(any('missing now: y' in x for x in d))
        self.assertTrue(any('not in the record: z' in x for x in d))
        self.assertTrue(any("x: h recorded 'p', now 'P'" in x for x in d))
        self.assertEqual(inv.diff_files(a, copy.deepcopy(a), 'L'), [])


class RecordCheckTests(unittest.TestCase):
    def test_record_keeps_descriptions_and_adds_metadata(self):
        rec = recorded()
        hf, gh = rec['huggingface'][0], rec['github'][0]
        self.assertEqual(rec['study'], 'test')
        self.assertEqual(hf['role'], 'detector')
        self.assertEqual(hf['licence_tag'], 'apache-2.0')
        self.assertEqual(hf['main_at_access'], REV)
        self.assertEqual(len(hf['files']), 2)
        self.assertEqual(gh['commit_date'], '2026-09-05T19:25:12Z')
        self.assertEqual(gh['licence_spdx'], 'Apache-2.0')
        self.assertEqual(len(gh['files']), 4)

    def test_check_passes_on_unchanged_sources(self):
        diffs, notes = inv.check(recorded(), FakeApi())
        self.assertEqual(diffs, [])
        self.assertTrue(any('main still points' in n for n in notes))

    def test_moved_main_is_a_note_not_a_difference(self):
        diffs, notes = inv.check(recorded(), FakeApi(main='e' * 40))
        self.assertEqual(diffs, [])
        self.assertTrue(any('main now points to ' + 'e' * 40 in n for n in notes))

    def test_changed_weights_hash_or_files_are_differences(self):
        diffs, _ = inv.check(recorded(), FakeApi(tree=hf_tree(weights_sha='f' * 64)))
        self.assertEqual(len(diffs), 1)
        self.assertIn('lfs_sha256', diffs[0])
        extra = hf_tree() + [{'type': 'file', 'path': 'new.bin', 'size': 5, 'oid': '8' * 40}]
        diffs, _ = inv.check(recorded(), FakeApi(tree=extra))
        self.assertEqual(diffs, ['Org/model@aaaaaaa: file not in the record: new.bin'])
        diffs, _ = inv.check(recorded(), FakeApi(licence='mit'))
        self.assertEqual(len(diffs), 1)
        g = gh_tree()
        g['tree'][2]['sha'] = '9' * 40
        diffs, _ = inv.check(recorded(), FakeApi(gtree=g))
        self.assertEqual(len(diffs), 1)
        self.assertIn('cfg/a.yaml', diffs[0])

    def test_gating_flip_is_a_difference(self):
        diffs, _ = inv.check(recorded(), FakeApi(gated=True))
        self.assertEqual(diffs, ['Org/model@aaaaaaa: gated recorded False, now True'])

    def test_vanished_revision_is_refused(self):
        rec = recorded()
        for url in (inv.hf_tree_url('Org/model', REV), inv.gh_commit_url('org/code', COMMIT)):
            with self.assertRaises(inv.Refused, msg=url):
                inv.check(rec, FakeApi(missing=[url]))

    def test_unresolvable_or_unpinned_revision_refused(self):
        with self.assertRaises(inv.Refused):
            inv.check(recorded(), FakeApi(resolves='e' * 40))
        rec = recorded()
        rec['huggingface'][0]['revision'] = 'main'
        with self.assertRaises(inv.Refused):
            inv.check(rec, FakeApi())

    def test_main_exit_codes(self):
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / 'sources.json'
            src.write_text(json.dumps(recorded()))
            out = io.StringIO()
            with contextlib.redirect_stdout(out):
                self.assertEqual(inv.main([f'SOURCES={src}'], fetch=FakeApi()), 0)
                self.assertEqual(inv.main([f'SOURCES={src}'],
                                          fetch=FakeApi(tree=hf_tree(weights_size=7))), 1)
                self.assertEqual(inv.main([f'SOURCES={src}'],
                                          fetch=FakeApi(resolves='e' * 40)), 1)
            self.assertIn('OK: 1 Hub revisions', out.getvalue())
            self.assertIn('REFUSED', out.getvalue())

            def offline(url):
                raise OSError('network is not used in tests')

            def limited(url):
                raise inv.RateLimited('rate limited')
            out = io.StringIO()
            with contextlib.redirect_stdout(out):
                self.assertEqual(inv.main([f'SOURCES={src}'], fetch=offline), 2)
                self.assertEqual(inv.main([f'SOURCES={src}'], fetch=limited), 2)
                gone = FakeApi(missing=[inv.hf_revision_url('Org/model', REV)])
                self.assertEqual(inv.main([f'SOURCES={src}'], fetch=gone), 1)
            self.assertIn('RATE LIMITED', out.getvalue())
            with self.assertRaises(SystemExit):
                inv.main(['MODE=record', f'SOURCES={src}', f'OUT={src}'], fetch=FakeApi())
            new = Path(tmp) / 'new.json'
            with contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(inv.main(['MODE=record', f'SOURCES={src}', f'OUT={new}'],
                                          fetch=FakeApi()), 0)
            self.assertEqual(json.loads(new.read_text())['huggingface'][0]['files'],
                             recorded()['huggingface'][0]['files'])


class FakeResponse:
    def __init__(self, body, ctype='application/json; charset=utf-8', link=None):
        self.body = body
        self.headers = email.message.Message()
        self.headers['Content-Type'] = ctype
        if link:
            self.headers['Link'] = link

    def read(self, n=-1):
        return self.body if n < 0 else self.body[:n]

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False


class FakeOpener:
    """Stands in for urllib's opener: returns a response or raises HTTPError."""

    def __init__(self, response=None, status=None, headers=None):
        self.response, self.status, self.headers, self.requests = response, status, headers, []

    def open(self, req, timeout=None):
        self.requests.append(req)
        if self.status is not None:
            h = email.message.Message()
            for k, v in (self.headers or {}).items():
                h[k] = v
            raise urllib.error.HTTPError(req.full_url, self.status, 'error', h, None)
        return self.response


class FetchGuardTests(unittest.TestCase):
    URL = 'https://huggingface.co/api/models/Org/model/revision/' + REV

    def test_json_and_next_page(self):
        op = FakeOpener(FakeResponse(b'[1, 2]', link=f'<{URL_NEXT}>; rel="next"'))
        self.assertEqual(inv.http_fetch(self.URL, opener=op), ([1, 2], URL_NEXT))
        req = op.requests[0]
        self.assertEqual(req.get_header('User-agent'), inv.USER_AGENT)
        self.assertIsNone(req.get_header('Authorization'))

    def test_url_checked_before_any_request(self):
        op = FakeOpener(FakeResponse(b'{}'))
        with self.assertRaises(inv.Refused):
            inv.http_fetch('https://huggingface.co/Org/model/resolve/main/model_best.pth', opener=op)
        self.assertEqual(op.requests, [])

    def test_non_json_and_oversized_answers_refused(self):
        with self.assertRaises(inv.Refused):
            inv.http_fetch(self.URL, opener=FakeOpener(FakeResponse(b'PK..', ctype='application/zip')))
        big = b'"' + b'x' * (20 * 1024 * 1024 + 8) + b'"'
        with self.assertRaises(inv.Refused):
            inv.http_fetch(self.URL, opener=FakeOpener(FakeResponse(big)))

    def test_http_failures_are_classified(self):
        for code in (401, 404):
            with self.assertRaises(inv.Refused, msg=code):
                inv.http_fetch(self.URL, opener=FakeOpener(status=code))
        with self.assertRaises(inv.RateLimited):
            inv.http_fetch(self.URL, opener=FakeOpener(status=429))
        with self.assertRaises(inv.RateLimited) as cm:
            inv.http_fetch(self.URL, opener=FakeOpener(status=403, headers={
                'X-RateLimit-Remaining': '0', 'X-RateLimit-Reset': '1796666585'}))
        self.assertIn('2026-12-07T18:03:05Z', str(cm.exception))
        for code, headers in ((403, {'X-RateLimit-Remaining': '12'}), (500, None)):
            with self.assertRaises(urllib.error.HTTPError, msg=code):
                inv.http_fetch(self.URL, opener=FakeOpener(status=code, headers=headers))


URL_NEXT = 'https://huggingface.co/api/models/Org/model/tree/' + REV + '?cursor=2'


class CommittedRecordTests(unittest.TestCase):
    """The committed record is well formed and passes a check against itself."""

    @classmethod
    def setUpClass(cls):
        cls.rec = json.loads((ROOT / 'docs' / 'canopyrs-arm-sources.json').read_text())

    def test_pins_are_full_digests(self):
        for e in self.rec['huggingface']:
            self.assertRegex(e['revision'], inv.SHA40)
            weights = [f for f in e['files'] if f['path'] == e['weights_file']]
            self.assertEqual(len(weights), 1, e['repository'])
            self.assertRegex(weights[0]['lfs_sha256'], inv.SHA64)
            self.assertGreater(weights[0]['size'], 0)
        for e in self.rec['github']:
            self.assertRegex(e['commit'], inv.SHA40)
            for f in e['files']:
                self.assertRegex(f['sha1'], inv.SHA40)

    def test_detrex_submodule_is_the_pinned_fork_commit(self):
        gh = {e['repository']: e for e in self.rec['github']}
        sub = [f for f in gh['hugobaudchon/CanopyRS']['files'] if f['path'] == 'detrex']
        self.assertEqual(sub[0]['sha1'], gh['hugobaudchon/detrex']['commit'])

    def test_round_trip_against_served_record(self):
        """Serve the record back as API responses: the check must pass."""
        api = {}
        for e in self.rec['huggingface']:
            r, rev = e['repository'], e['revision']
            api[inv.hf_revision_url(r, rev)] = {
                'sha': rev, 'lastModified': e['revision_date'],
                'cardData': {'license': e['licence_tag']}, 'gated': e['gated']}
            api[inv.hf_main_url(r)] = {'sha': e['main_at_access']}
            api[inv.hf_tree_url(r, rev)] = [
                dict({'type': 'file', 'path': f['path'], 'size': f['size'], 'oid': f['blob_id']},
                     **({'lfs': {'oid': f['lfs_sha256'], 'size': f['size']}}
                        if f['lfs_sha256'] else {}))
                for f in e['files']]
        for e in self.rec['github']:
            r, c = e['repository'], e['commit']
            api[inv.gh_commit_url(r, c)] = {'sha': c, 'committer': {'date': e['commit_date']}}
            api[inv.gh_tree_url(r, c)] = {'truncated': False, 'tree': [
                {'path': f['path'], 'type': 'commit', 'sha': f['sha1']}
                if f['type'] == 'submodule' else
                {'path': f['path'], 'type': 'blob', 'sha': f['sha1'], 'size': f['size']}
                for f in e['files']]}
        diffs, _ = inv.check(self.rec, lambda u: (copy.deepcopy(api[u]), None))
        self.assertEqual(diffs, [])


if __name__ == '__main__':
    unittest.main()
