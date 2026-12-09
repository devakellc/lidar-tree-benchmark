#!/usr/bin/env python
"""Run one CanopyRS detector over the arm's crops, inside the container.

For each crop of the crop manifest (scripts/canopyrs_crops.R) that passed its
checks, runs upstream's infer.py with the preset copy of the chosen detector
into a fresh attempt folder, then writes from that folder:

- boxes/<plot>.csv: every aggregated box of the final GeoPackage as its centre
  and size, x, y, score, w_m, h_m (the DeepForest cache's columns), in the
  crop's coordinate system; a run with no box writes the header only;
- diagnostics/<plot>_detector_boxes.csv: tile and detector score of every box
  in the detector component's own GeoPackage (1_detector/…_infernotaggregated),
  for the cap diagnostic;
- diagnostics/<plot>_tiles_written.csv: the pixel offsets (col, row) of every
  tile the tilerizer wrote, for the skipped-tile check.

The tile images the tilerizer writes (uncompressed, about 1.1 GB per crop for
the multi-dataset preset) are then recorded in the attempt folder's
tiles_removed.csv (path, bytes, SHA-256) and deleted, so the run fits on the
workstation's disk (protocol amendment 7). They are derived from the crop by
the preset's resampling and nothing reads them afterwards.

Attempts (docs/canopyrs-arm-protocol.md, "Failures, re-runs and
repeatability"): every attempt gets a fresh folder and a row in attempts.csv;
a plot with a successful attempt in this pass is never run again; a failed
plot is attempted at most twice. PASS=2 is the unscored repeatability pass and
runs only the ten declared plots.

    python run_canopyrs.py MODEL=multi|selvabox CROPS=/crops CONFIGS=/configs OUT=/out \\
        [PASS=1|2] [PLOTS=a,b] [SMOKE=/crops/smoke/SOAP_smoke.tif]
"""
import csv
import datetime
import glob
import hashlib
import os
import re
import subprocess
import sys
import time
from pathlib import Path

PRESETS = {'multi': 'preset_det_multi_NQOS_dino_swinL.yaml',
           'selvabox': 'preset_det_single_S_dino_r50.yaml'}
REPEAT_PLOTS = ['SJER_050', 'SJER_053', 'SOAP_031', 'SOAP_048', 'TEAK_044', 'TEAK_046',
                'WREF_002', 'WREF_080', 'ABBY_067', 'ABBY_062']
MAX_ATTEMPTS = 2
TILE_RE = re.compile(r'_tile_[^_]+_(?:[0-9]+_)?(?:sf|gr)[0-9]+p[0-9]+_(-?[0-9]+)_(-?[0-9]+)(?:_|\.tif$)')
KEYS = {'MODEL', 'CROPS', 'CONFIGS', 'OUT', 'PASS', 'PLOTS', 'SMOKE'}


def parse_args(argv):
    args = dict(a.split('=', 1) for a in argv)
    unknown = set(args) - KEYS
    if unknown:
        raise SystemExit(f'unknown arguments: {sorted(unknown)}')
    if args.get('MODEL') not in PRESETS:
        raise SystemExit('MODEL must be multi or selvabox')
    for k in ('CONFIGS', 'OUT'):
        if k not in args:
            raise SystemExit(f'missing {k}=')
    if 'SMOKE' not in args and 'CROPS' not in args:
        raise SystemExit('missing CROPS= (or SMOKE=)')
    args['PASS'] = int(args.get('PASS', '1'))
    if args['PASS'] not in (1, 2):
        raise SystemExit('PASS must be 1 or 2')
    return args


def tile_offsets(names):
    """(col, row) pixel offsets parsed from geodataset tile file names."""
    out = []
    for n in names:
        m = TILE_RE.search(os.path.basename(n))
        if not m:
            raise ValueError(f'unexpected tile name: {n}')
        out.append((int(m.group(1)), int(m.group(2))))
    return out


def next_attempt(base):
    base.mkdir(parents=True, exist_ok=True)
    done = [int(p.name.split('_')[1]) for p in base.glob('attempt_*') if p.name.split('_')[1].isdigit()]
    k = max(done, default=0) + 1
    d = base / f'attempt_{k}'
    d.mkdir()
    return k, d


def write_csv(path, header, rows):
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(path.suffix + '.part')
    with open(tmp, 'w', newline='') as f:
        w = csv.writer(f)
        w.writerow(header)
        w.writerows(rows)
    os.replace(tmp, path)


def extract(adir, plot, outdir):
    """Boxes and diagnostics from one finished attempt folder."""
    import geopandas as gpd
    finals = sorted(glob.glob(str(adir / '*inferfinal*.gpkg')))
    if len(finals) != 1:
        raise RuntimeError(f'expected one final GeoPackage, found {len(finals)}')
    g = gpd.read_file(finals[0])
    b = g.geometry.bounds
    c = g.geometry.centroid
    score = g['aggregator_score'] if 'aggregator_score' in g else g['detector_score']
    write_csv(outdir / 'boxes' / f'{plot}.csv', ['x', 'y', 'score', 'w_m', 'h_m'],
              zip(c.x, c.y, score, b.maxx - b.minx, b.maxy - b.miny))
    raw = sorted(glob.glob(str(adir / '1_detector' / '*infernotaggregated*.gpkg')))
    rows = []
    if raw:
        d = gpd.read_file(raw[0], ignore_geometry=True)
        rows = zip(map(os.path.basename, d['tile_path']), d['detector_score'])
    write_csv(outdir / 'diagnostics' / f'{plot}_detector_boxes.csv', ['tile', 'score'], rows)
    tiles = sorted(glob.glob(str(adir / '0_tilerizer' / '**' / '*.tif'), recursive=True))
    write_csv(outdir / 'diagnostics' / f'{plot}_tiles_written.csv', ['tile', 'col', 'row'],
              [(os.path.basename(t), c_, r_) for t, (c_, r_) in zip(tiles, tile_offsets(tiles))])
    return len(g)


def sha256(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for block in iter(lambda: f.read(1 << 20), b''):
            h.update(block)
    return h.hexdigest()


def remove_tiles(adir):
    """Record every tile image under 0_tilerizer in tiles_removed.csv, then delete them."""
    tiles = sorted(glob.glob(str(adir / '0_tilerizer' / '**' / '*.tif'), recursive=True))
    write_csv(adir / 'tiles_removed.csv', ['path', 'bytes', 'sha256'],
              [(os.path.relpath(t, adir), os.path.getsize(t), sha256(t)) for t in tiles])
    for t in tiles:
        os.remove(t)
    return len(tiles)


def append_attempts(path, rows):
    """Append attempt rows to attempts.csv at once, so a stopped run keeps its record."""
    if not rows:
        return
    new = not path.exists()
    with open(path, 'a', newline='') as fh:
        w = csv.writer(fh)
        if new:
            w.writerow(['model', 'pass', 'site', 'plot', 'attempt', 'status', 'boxes', 'seconds',
                        'folder', 'finished_utc'])
        w.writerows(rows)


def run_crop(crop, preset, base, plot, outdir, log_rows, model, pass_, site):
    k, adir = next_attempt(base)
    t0 = time.time()
    with open(adir / 'log.txt', 'w') as log:
        st = subprocess.run([sys.executable, '/opt/CanopyRS/infer.py', '-c', str(preset),
                             '-i', str(crop), '-o', str(adir)], stdout=log, stderr=subprocess.STDOUT)
    status, n = ('failed', '')
    if st.returncode == 0:
        try:
            n = extract(adir, plot, outdir)
            status = 'ok'
        except Exception as e:
            with open(adir / 'log.txt', 'a') as log:
                log.write(f'\nextraction failed: {e}\n')
    secs = round(time.time() - t0, 1)
    try:
        removed = remove_tiles(adir)
    except Exception as e:
        removed = f'failed: {e}'
    log_rows.append([model, pass_, site, plot, k, status, n, secs, str(adir),
                     datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ')])
    print(f'{plot} attempt {k}: {status}, {n} boxes, {secs} s, {removed} tile images removed', flush=True)
    return status == 'ok'


def main(argv):
    a = parse_args(argv)
    model, pass_ = a['MODEL'], a['PASS']
    preset = Path(a['CONFIGS']) / PRESETS[model]
    out = Path(a['OUT']) / model / ('smoke' if 'SMOKE' in a else f'pass{pass_}')
    log_rows = []
    attempts = Path(a['OUT']) / model / 'attempts.csv'
    if 'SMOKE' in a:
        ok = run_crop(Path(a['SMOKE']), preset, out / 'attempts', 'smoke', out, log_rows, model, 0, 'SOAP')
        append_attempts(attempts, log_rows)
        crops = []
    else:
        with open(Path(a['CROPS']) / 'crop_manifest.csv') as f:
            crops = [r for r in csv.DictReader(f) if r['crop_ok'] == 'TRUE']
        if a.get('PLOTS'):
            keep = set(a['PLOTS'].split(','))
            crops = [r for r in crops if r['plot'] in keep]
        if pass_ == 2:
            crops = [r for r in crops if r['plot'] in REPEAT_PLOTS]
    for r in crops:
        plot, site = r['plot'], r['site']
        if (out / 'boxes' / f'{plot}.csv').exists():
            continue                         # a successful attempt is never re-run
        base = out / site / plot
        tried = len(list(base.glob('attempt_*'))) if base.exists() else 0
        while tried < MAX_ATTEMPTS:
            tried += 1
            n_before = len(log_rows)
            ok = run_crop(Path(a['CROPS']) / site / f'{plot}.tif', preset, base, plot, out, log_rows,
                          model, pass_, site)
            append_attempts(attempts, log_rows[n_before:])
            if ok:
                break
    failed = [r for r in log_rows if r[5] != 'ok']
    print(f'{model} pass {pass_}: {len(log_rows)} attempts, {len(failed)} failed')
    return 0 if not failed or 'SMOKE' not in a else 1


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
