"""Regressions for gpu/canopyrs-sm120/run_canopyrs.py: arguments, tile names and
the attempt rules (fresh folder per attempt, no re-run of a success, at most two
attempts, the second pass on the ten declared plots only). The detector itself
is replaced by a stand-in; nothing here imports CanopyRS or reads imagery.

From the repository root:

    python3 -m unittest discover -s tests -p 'test_canopyrs_runner.py'
"""
import contextlib
import csv
import importlib.util
import io
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location(
    'runner', ROOT / 'gpu' / 'canopyrs-sm120' / 'run_canopyrs.py')
runner = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(runner)


class ArgumentTests(unittest.TestCase):
    def test_parse(self):
        a = runner.parse_args(['MODEL=multi', 'CROPS=/c', 'CONFIGS=/k', 'OUT=/o'])
        self.assertEqual((a['MODEL'], a['PASS']), ('multi', 1))
        self.assertEqual(runner.parse_args(['MODEL=selvabox', 'SMOKE=/s.tif', 'CONFIGS=/k', 'OUT=/o',
                                            'PASS=2'])['PASS'], 2)

    def test_refusals(self):
        for argv in (['MODEL=other', 'CROPS=/c', 'CONFIGS=/k', 'OUT=/o'],
                     ['MODEL=multi', 'CONFIGS=/k', 'OUT=/o'],
                     ['MODEL=multi', 'CROPS=/c', 'OUT=/o'],
                     ['MODEL=multi', 'CROPS=/c', 'CONFIGS=/k', 'OUT=/o', 'PASS=3'],
                     ['MODEL=multi', 'CROPS=/c', 'CONFIGS=/k', 'OUT=/o', 'OTHER=1']):
            with self.assertRaises(SystemExit, msg=argv):
                runner.parse_args(argv)


class TileNameTests(unittest.TestCase):
    def test_offsets_from_each_name_pattern(self):
        names = ['SJER_050_tile_infer_gr0p045_444_888.tif',
                 'a_b_tile_noaoi_1333_gr0p06_333_0.tif',
                 '/x/y/plot_tile_infer_gr0p045_0_4440_1777_1777_12.tif',
                 'p_tile_infer_sf1p0_-1_7.tif']
        self.assertEqual(runner.tile_offsets(names), [(444, 888), (333, 0), (0, 4440), (-1, 7)])
        with self.assertRaises(ValueError):
            runner.tile_offsets(['not_a_tile.tif'])


class AttemptTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        crops = self.root / 'crops'
        crops.mkdir()
        with open(crops / 'crop_manifest.csv', 'w', newline='') as f:
            w = csv.writer(f)
            w.writerow(['site', 'plot', 'crop_ok'])
            w.writerows([['SJER', 'SJER_050', 'TRUE'], ['SJER', 'SJER_046', 'TRUE'],
                         ['TEAK', 'TEAK_043', 'FALSE'], ['ABBY', 'ABBY_067', 'TRUE']])
        self.argv = ['MODEL=multi', f'CROPS={crops}', f'CONFIGS={self.root}', f'OUT={self.root / "out"}']
        self.calls = []
        self.saved = runner.run_crop

    def tearDown(self):
        runner.run_crop = self.saved
        self.tmp.cleanup()

    def stand_in(self, fail=()):
        def run_crop(crop, preset, base, plot, outdir, log_rows, model, pass_, site):
            k, adir = runner.next_attempt(base)
            self.calls.append((plot, k))
            ok = plot not in fail
            if ok:
                runner.write_csv(outdir / 'boxes' / f'{plot}.csv', ['x', 'y', 'score', 'w_m', 'h_m'], [])
            log_rows.append([model, pass_, site, plot, k, 'ok' if ok else 'failed', 0, 0.0, str(adir), 'now'])
            return ok
        runner.run_crop = run_crop

    def run_main(self, argv):
        with contextlib.redirect_stdout(io.StringIO()):
            return runner.main(argv)

    def test_attempt_rules(self):
        self.stand_in(fail={'SJER_046'})
        self.run_main(self.argv)
        self.assertEqual(sorted(self.calls),
                         [('ABBY_067', 1), ('SJER_046', 1), ('SJER_046', 2), ('SJER_050', 1)])
        self.calls.clear()
        self.run_main(self.argv)                 # successes are never re-run; failures are done
        self.assertEqual(self.calls, [])
        with open(self.root / 'out' / 'multi' / 'attempts.csv') as f:
            rows = list(csv.DictReader(f))
        self.assertEqual(len(rows), 4)
        self.assertTrue((self.root / 'out' / 'multi' / 'pass1' / 'SJER' / 'SJER_046' / 'attempt_2').is_dir())

    def test_second_pass_runs_only_the_declared_plots(self):
        self.stand_in()
        self.run_main(self.argv + ['PASS=2'])
        self.assertEqual(sorted(p for p, _ in self.calls), ['ABBY_067', 'SJER_050'])
        self.assertTrue((self.root / 'out' / 'multi' / 'pass2' / 'boxes' / 'SJER_050.csv').exists())

    def test_tile_images_are_recorded_then_removed(self):
        adir = self.root / 'attempt_1'
        (adir / '0_tilerizer' / 'tiles' / 'infer').mkdir(parents=True)
        (adir / '0_tilerizer' / 'tiles' / 'infer' / 'a.tif').write_bytes(b'abc')
        (adir / '0_tilerizer' / 'b.tif').write_bytes(b'')
        (adir / '0_tilerizer' / 'tilerizer_config.yaml').write_text('x')
        (adir / 'final.gpkg').write_bytes(b'g')
        self.assertEqual(runner.remove_tiles(adir), 2)
        with open(adir / 'tiles_removed.csv') as f:
            rows = list(csv.DictReader(f))
        self.assertEqual([(r['path'], r['bytes']) for r in rows],
                         [('0_tilerizer/b.tif', '0'), ('0_tilerizer/tiles/infer/a.tif', '3')])
        self.assertEqual(rows[1]['sha256'],
                         'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad')
        self.assertEqual(sorted(p.name for p in adir.rglob('*.tif')), [])
        self.assertTrue((adir / '0_tilerizer' / 'tilerizer_config.yaml').exists())
        self.assertTrue((adir / 'final.gpkg').exists())

    def test_attempts_are_written_as_they_happen(self):
        seen = []

        def run_crop(crop, preset, base, plot, outdir, log_rows, model, pass_, site):
            f = self.root / 'out' / 'multi' / 'attempts.csv'
            seen.append(sum(1 for _ in open(f)) - 1 if f.exists() else 0)
            k, adir = runner.next_attempt(base)
            log_rows.append([model, pass_, site, plot, k, 'failed', 0, 0.0, str(adir), 'now'])
            return False
        runner.run_crop = run_crop
        self.run_main(self.argv)
        self.assertEqual(seen, [0, 1, 2, 3, 4, 5])

    def test_next_attempt_is_fresh(self):
        base = self.root / 'b'
        self.assertEqual(runner.next_attempt(base)[0], 1)
        self.assertEqual(runner.next_attempt(base)[0], 2)


if __name__ == '__main__':
    unittest.main()
