"""Regressions for scripts/compare_deepforest_boxes.py, the declared rule for
comparing a DeepForest tile predicted again with the paper's stored boxes.
Synthetic box files only; standard library only.

From the repository root:

    gpu/.venv/bin/python -m unittest discover -s tests -p 'test_compare_deepforest_boxes.py'
"""
import contextlib
import csv
import importlib.util
import io
import json
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location('compare_deepforest_boxes',
                                              ROOT / 'scripts' / 'compare_deepforest_boxes.py')
cmp = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(cmp)


def box(x, y, score, w=9.2, h=9.3):
    return {'x': x, 'y': y, 'score': score, 'w_m': w, 'h_m': h}


STORED = [box(299371.65, 4101573.3, 0.92), box(299334.5, 4101441.8, 0.91, 11.3, 11.3),
          box(299300.05, 4101400.0, 0.45), box(299310.0, 4101410.0, 0.1001)]


class RuleTests(unittest.TestCase):
    def test_identical_files_agree(self):
        r = cmp.compare(STORED, [dict(b) for b in STORED])
        self.assertTrue(r['agreement'])
        self.assertEqual((r['n_new'], r['n_stored'], r['matched']), (4, 4, 4))
        self.assertEqual(r['largest_deviation'], {'centre_m': 0, 'width_m': 0, 'height_m': 0,
                                                  'score': 0})

    def test_within_tolerances_matches(self):
        new = [box(b['x'] + 0.06, b['y'] - 0.08, b['score'] + 0.009, b['w_m'] + 0.1, b['h_m'] - 0.1)
               for b in STORED]
        r = cmp.compare(new, STORED)
        self.assertTrue(r['agreement'])
        self.assertEqual(r['matched'], 4)
        self.assertAlmostEqual(r['largest_deviation']['centre_m'], 0.1, places=6)
        self.assertAlmostEqual(r['largest_deviation']['score'], 0.009, places=6)

    def test_each_tolerance_breaks_a_match(self):
        base = box(299300.05, 4101400.0, 0.45)
        for moved in (box(299300.05, 4101400.11, 0.45), box(299300.05, 4101400.0, 0.465),
                      box(299300.05, 4101400.0, 0.45, w=9.35), box(299300.05, 4101400.0, 0.45, h=9.45)):
            r = cmp.compare([moved], [base])
            self.assertEqual(r['matched'], 0, moved)
            self.assertFalse(r['agreement'])
            self.assertEqual(r['unmatched_new']['at_or_above_0.12'], 1)
            self.assertEqual(r['unmatched_stored']['at_or_above_0.12'], 1)

    def test_boxes_at_the_cut_off_may_appear_or_vanish(self):
        # The stored box at 0.1001 has no partner; a new box at 0.115 appears.
        new = [dict(b) for b in STORED[:3]] + [box(299200.0, 4101300.0, 0.115)]
        r = cmp.compare(new, STORED)
        self.assertTrue(r['agreement'])
        self.assertEqual(r['unmatched_stored'], {'below_0.12': 1, 'at_or_above_0.12': 0})
        self.assertEqual(r['unmatched_new'], {'below_0.12': 1, 'at_or_above_0.12': 0})

    def test_a_box_at_0_12_must_be_matched(self):
        r = cmp.compare(STORED + [box(299200.0, 4101300.0, 0.12)], STORED)
        self.assertFalse(r['agreement'])
        self.assertEqual(r['unmatched_new']['at_or_above_0.12'], 1)
        r = cmp.compare(STORED[:1] + STORED[2:], STORED)       # a stored 0.91 box missing
        self.assertFalse(r['agreement'])
        self.assertEqual(r['unmatched_stored']['at_or_above_0.12'], 1)

    def test_matching_is_one_to_one_and_nearest_first(self):
        stored = [box(10.0, 10.0, 0.5)]
        new = [box(10.08, 10.0, 0.5), box(10.02, 10.0, 0.5)]
        r = cmp.compare(new, stored)
        self.assertEqual(r['matched'], 1)
        self.assertAlmostEqual(r['largest_deviation']['centre_m'], 0.02, places=6)
        self.assertEqual(r['unmatched_new']['at_or_above_0.12'], 1)
        self.assertFalse(r['agreement'])

    def test_empty_sides(self):
        self.assertTrue(cmp.compare([], [])['agreement'])
        self.assertFalse(cmp.compare([], STORED)['agreement'])


class FileTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def write(self, name, boxes, fields=cmp.FIELDS):
        p = self.dir / name
        with open(p, 'w', newline='') as f:
            w = csv.DictWriter(f, fieldnames=list(fields))
            w.writeheader()
            for b in boxes:
                w.writerow({k: b[k] for k in fields})
        return p

    def run_main(self, *args):
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            return cmp.main([str(a) for a in args])

    def test_report_and_exit_status(self):
        a, b = self.write('new.csv', STORED), self.write('stored.csv', STORED)
        out = self.dir / 'report.json'
        self.assertEqual(self.run_main(a, b, out), 0)
        rep = json.loads(out.read_text())
        self.assertEqual((rep['matched'], rep['agreement']), (4, True))
        self.assertEqual(rep['files'], {'new': str(a), 'stored': str(b)})
        c = self.write('short.csv', STORED[1:])
        self.assertEqual(self.run_main(c, b), 1)
        self.assertEqual(self.run_main(a), 2)

    def test_missing_column_refused(self):
        p = self.write('bad.csv', STORED, fields=('x', 'y', 'score'))
        with self.assertRaises(ValueError):
            cmp.read_boxes(p)


if __name__ == '__main__':
    unittest.main()
