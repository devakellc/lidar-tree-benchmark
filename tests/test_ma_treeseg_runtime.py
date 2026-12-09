"""Regressions for gpu/ma-treeseg-sm120: the MA-TreeSeg pilot's adapters, the
runner's helpers (the recording wrapper, the code copy, the environment check,
the path read from the routine's messages) and the code-reading helpers.

Everything is synthetic; nothing from the release is imported, no model runs
and nothing is unpickled. Needs numpy only. From the repository root:

    python3 -I -m unittest discover -s tests -p 'test_ma_treeseg_runtime.py'
"""
import collections
import csv
import hashlib
import importlib.util
import io
import json
import os
import pickle
import tempfile
import types
import unittest
import zipfile
from contextlib import redirect_stdout
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
GPU = ROOT / 'gpu' / 'ma-treeseg-sm120'


def _load(name):
    spec = importlib.util.spec_from_file_location(name, GPU / f'{name}.py')
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


ad = _load('ma_treeseg_adapters')
rn = _load('ma_treeseg_runner')
scan = _load('scan_checkpoint')
ps = _load('pickle_structure')
nh = _load('npz_headers')
dsc = _load('demo_slice_check')
pra = _load('post_run_analyses')


def _write_points(path, si, xyz):
    with open(path, 'w', newline='') as f:
        w = csv.writer(f)
        w.writerow(['source_index', 'X', 'Y', 'Z'])
        for s, (x, y, z) in zip(si, xyz):
            w.writerow([s, repr(float(x)), repr(float(y)), repr(float(z))])


def _cell(path, origin):
    Path(path).write_text(json.dumps({'origin_x': origin[0], 'origin_y': origin[1],
                                      'origin_z': origin[2]}))


def _utm_cloud(n=500, seed=1):
    rng = np.random.default_rng(seed)
    xyz = np.column_stack([rng.uniform(299639.2, 299729.2, n),
                           rng.uniform(4101120.02, 4101210.02, n),
                           rng.uniform(1097.77, 1159.53, n)]).round(2)
    return xyz, (299639.2, 4101120.02, 0.0)


def _routine_output(path, input_npz, labels, **extra):
    """What the routine writes: the input's coords in input order, plus labels."""
    with np.load(input_npz, allow_pickle=False) as d:
        coords, feat = d['coords'], d['feat']
    np.savez_compressed(path, coords=coords, feat=feat,
                        pred_instances=np.asarray(labels), **extra)


class InputAdapter(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())

    def test_float32_input_keeps_centimetres_at_utm_coordinates(self):
        xyz, origin = _utm_cloud()
        _write_points(self.tmp / 'p.csv', range(len(xyz)), xyz)
        _cell(self.tmp / 'c.json', origin)
        res = ad.write_input_npz(self.tmp / 'p.csv', self.tmp / 'c.json', self.tmp / 'in.npz')
        self.assertLess(res['max_float32_error_m'], 1e-4)
        with np.load(self.tmp / 'in.npz', allow_pickle=False) as d:
            self.assertEqual(d['coords'].dtype, np.float32)
            self.assertEqual(d['feat'].shape, (len(xyz), 1))
            self.assertFalse(d['feat'].any())
            np.testing.assert_array_equal(d['source_index'], np.arange(len(xyz)))
            back = d['coords'].astype(np.float64) + np.array(origin)
        self.assertLess(np.max(np.abs(back - xyz)), 0.005)

    def test_refuses_a_wrong_origin_and_repeated_points(self):
        xyz, _ = _utm_cloud()
        _write_points(self.tmp / 'p.csv', range(len(xyz)), xyz)
        _cell(self.tmp / 'c.json', (0.0, 0.0, 0.0))
        with self.assertRaisesRegex(ad.AdapterError, 'origin'):
            ad.write_input_npz(self.tmp / 'p.csv', self.tmp / 'c.json', self.tmp / 'a.npz')
        _write_points(self.tmp / 'q.csv', [0, 1, 1], xyz[:3])
        _cell(self.tmp / 'd.json', _utm_cloud()[1])
        with self.assertRaisesRegex(ad.AdapterError, 'repeats'):
            ad.write_input_npz(self.tmp / 'q.csv', self.tmp / 'd.json', self.tmp / 'b.npz')


class OutputAdapter(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        xyz, origin = _utm_cloud(300, seed=2)
        perm = np.random.default_rng(3).permutation(len(xyz))   # rows not in source order
        self.si = perm
        _write_points(self.tmp / 'p.csv', perm, xyz)
        _cell(self.tmp / 'c.json', origin)
        ad.write_input_npz(self.tmp / 'p.csv', self.tmp / 'c.json', self.tmp / 'in.npz')
        self.inp = self.tmp / 'in.npz'

    def test_restores_source_point_order_exactly(self):
        # The protocol's check: labels follow the input's rows, and the adapter
        # hands each label back to its source point.
        truth = (self.si * 7) % 5                    # label of source point s
        _routine_output(self.tmp / 'seg.npz', self.inp, truth.astype(np.int32))
        res = ad.write_labels_csv(*ad.read_output(self.tmp / 'seg.npz', self.inp),
                                  self.tmp / 'lab.csv')
        self.assertEqual(res['n'], len(self.si))
        got = {}
        with open(self.tmp / 'lab.csv', newline='') as f:
            for row in csv.DictReader(f):
                got[int(row['source_index'])] = int(row['instance']) if row['instance'] else 0
        self.assertEqual(got, {int(s): int((s * 7) % 5) for s in self.si})

    def test_refusals(self):
        n = len(self.si)
        cases = {
            'object arrays': dict(labels=np.ones(n, np.int32), metrics=np.array({'a': 1}, dtype=object)),
            'negative labels': dict(labels=np.r_[-1, np.ones(n - 1)].astype(np.int32)),
            'not integer': dict(labels=np.ones(n, np.float32)),
        }
        for want, kw in cases.items():
            p = self.tmp / f'{want}.npz'
            labels = kw.pop('labels')
            _routine_output(p, self.inp, labels, **kw)
            with self.assertRaisesRegex(ad.AdapterError, want.split()[0]):
                ad.read_output(p, self.inp)
        with np.load(self.inp, allow_pickle=False) as d:
            c = d['coords']
        np.savez(self.tmp / 'rows.npz', coords=c[:-1], pred_instances=np.ones(n - 1, np.int32))
        with self.assertRaisesRegex(ad.AdapterError, 'rows'):
            ad.read_output(self.tmp / 'rows.npz', self.inp)
        moved = c.copy()
        moved[[0, 1]] = moved[[1, 0]]
        np.savez(self.tmp / 'xy.npz', coords=moved, pred_instances=np.ones(n, np.int32))
        with self.assertRaisesRegex(ad.AdapterError, 'x and y'):
            ad.read_output(self.tmp / 'xy.npz', self.inp)

    def test_background_written_empty_and_stand_in_marked(self):
        lab = np.zeros(len(self.si), np.int32)
        lab[:3] = 4
        _routine_output(self.tmp / 'seg.npz', self.inp, lab)
        res = ad.write_labels_csv(*ad.read_output(self.tmp / 'seg.npz', self.inp),
                                  self.tmp / 'lab.csv')
        self.assertEqual((res['n_instances'], res['n_background']), (1, len(lab) - 3))
        rec = ad.stand_in(self.inp, self.tmp / 'standin')
        self.assertTrue(rec['stand_in'])
        self.assertEqual(sorted(p.name for p in (self.tmp / 'standin').iterdir()),
                         ['base_points.csv', 'run.json', 'segmented.npz'])
        ad.read_output(self.tmp / 'standin' / 'segmented.npz', self.inp)


class CompareLabels(unittest.TestCase):
    def test_equal_relabelled_and_different(self):
        tmp = Path(tempfile.mkdtemp())
        base = np.array([0, 1, 1, 2, 2, 0], np.int32)
        np.savez(tmp / 'a.npz', pred_instances=base, metrics=np.array({'k': 1}, dtype=object))
        np.savez(tmp / 'b.npz', pred_instances=base.copy())
        np.savez(tmp / 'c.npz', pred_instances=np.array([0, 2, 2, 1, 1, 0], np.int32))
        np.savez(tmp / 'd.npz', pred_instances=np.array([0, 1, 2, 2, 2, 0], np.int32))
        r = ad.compare_labels(tmp / 'a.npz', tmp / 'b.npz')
        self.assertEqual((r['equal'], r['same_partition']), (True, True))
        r = ad.compare_labels(tmp / 'a.npz', tmp / 'c.npz')
        self.assertEqual((r['equal'], r['same_partition'], r['n_differ']), (False, True, 4))
        r = ad.compare_labels(tmp / 'a.npz', tmp / 'd.npz')
        self.assertEqual((r['equal'], r['same_partition']), (False, False))


class RecoveryRule(unittest.TestCase):
    def test_mutual_majority(self):
        ref = np.array([1] * 10 + [2] * 10 + [3] * 10 + [0] * 10)
        pred = np.array([5] * 10 +                     # tree 1 whole in instance 5
                        [6] * 5 + [7] * 5 +            # tree 2 split in half
                        [8] * 10 +                     # tree 3 in instance 8 ...
                        [8] * 9 + [0])                 # ... which holds 9 background points
        r = ad.recovered_trees(ref, pred)
        got = {t['tree']: t['recovered'] for t in r['trees']}
        self.assertEqual(got, {1: True, 2: False, 3: True})
        pred2 = pred.copy()
        pred2[-1] = 8                                  # 10 of 20 points: not more than half
        self.assertFalse({t['tree']: t['recovered']
                          for t in ad.recovered_trees(ref, pred2)['trees']}[3])
        merged = ad.recovered_trees(np.array([1, 1, 2, 2]), np.array([9, 9, 9, 9]))
        self.assertEqual(merged['n_recovered'], 0)
        self.assertEqual(ad.recovered_trees(np.array([1, 1]), np.array([0, 0]))['n_recovered'], 0)


class RecordingWrapper(unittest.TestCase):
    def test_passes_arguments_and_result_through_unchanged(self):
        seen = {}
        result = np.array([[1.0, 2.0], [3.0, 4.0]], np.float32)

        def detect(image, points, transform, device='cuda', sam_checkpoint=None,
                   text_prompt=None, min_score=0.9):
            seen['args'] = (image, points, transform)
            seen['kwargs'] = dict(device=device, sam_checkpoint=sam_checkpoint,
                                  text_prompt=text_prompt, min_score=min_score)
            return result

        mod = types.ModuleType('fake_pcs')
        mod.detect_base_points_sam3 = detect
        record = {}
        original = rn.install_recorder(mod, 'detect_base_points_sam3', record)
        self.assertIs(original, detect)
        image, points, transform = np.zeros((4, 4, 3)), np.ones((5, 2)), {'scale': 2.0}
        got = mod.detect_base_points_sam3(image, points, transform, device='cuda:0',
                                          sam_checkpoint='ck.pth', text_prompt='green dot',
                                          min_score=0.88)
        self.assertIs(got, result)                                # the very object
        for a, b in zip(seen['args'], (image, points, transform)):
            self.assertIs(a, b)                                   # arguments untouched
        self.assertEqual(seen['kwargs'], {'device': 'cuda:0', 'sam_checkpoint': 'ck.pth',
                                          'text_prompt': 'green dot', 'min_score': 0.88})
        np.testing.assert_array_equal(record['result'], result)
        self.assertIsNot(record['result'], result)                # a copy is kept
        result[0, 0] = 99.0                                       # later changes do not leak
        self.assertEqual(record['result'][0, 0], 1.0)
        self.assertEqual(record['calls'], 1)

    def test_fallback_pair_recorded_and_written(self):
        mod = types.ModuleType('fake_pcs')
        pair = (np.zeros((2, 2), np.float32), np.array([0, 0, 1]))
        mod.f = lambda *a, **k: pair
        record = {}
        rn.install_recorder(mod, 'f', record)
        self.assertIs(mod.f(), pair)
        tmp = Path(tempfile.mkdtemp())
        info = rn.write_base_points(record['result'], tmp / 'b.csv')
        self.assertEqual(info, {'returned': 'pair (fallback)', 'n_base_points': 2})
        with open(tmp / 'b.csv', newline='') as f:
            rows = list(csv.DictReader(f))
        self.assertEqual([r['id'] for r in rows], ['1', '2'])


class RunnerHelpers(unittest.TestCase):
    def test_path_from_messages(self):
        sam = ('  Loading SAM model weights: checkpoints/sam_vit_h_4b8939.pth\n'
               '    Prompt point 1/2: pixel coordinates [10 20], score 0.912 ✓\n'
               '    Prompt point 2/2: pixel coordinates [30 40], score 0.410 ✗ (below threshold 0.88)\n')
        r = rn.classify_path(sam)
        self.assertEqual((r['path'], r['n_prompts'], r['n_accepted']), ('sam', 2, 1))
        fb = sam.replace('✓', '✗') + '  SAM prompt mode did not generate valid results, falling back to HDBSCAN\n'
        r = rn.classify_path(fb)
        self.assertEqual((r['path'], r['fallback_reasons']),
                         ('hdbscan_fallback', ['no mask above min_score']))
        self.assertEqual(rn.classify_path('')['path'], 'unknown')

    def test_environment_check(self):
        ok = {'TORCH_FORCE_WEIGHTS_ONLY_LOAD': '1', 'PYTHONDONTWRITEBYTECODE': '1'}
        none = lambda name: None
        self.assertEqual(rn.check_environment(ok, none, uid=1000)['uid'], 1000)
        with self.assertRaisesRegex(rn.RunnerError, 'TORCH_FORCE_WEIGHTS_ONLY_LOAD'):
            rn.check_environment({'PYTHONDONTWRITEBYTECODE': '1'}, none, uid=1000)
        with self.assertRaisesRegex(rn.RunnerError, 'sam3'):
            rn.check_environment(ok, lambda name: object(), uid=1000)
        with self.assertRaisesRegex(rn.RunnerError, 'root'):
            rn.check_environment(ok, none, uid=0)
        with self.assertRaisesRegex(rn.RunnerError, 'NO_WEIGHTS'):
            rn.check_environment(dict(ok, TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD='1'), none, uid=1000)

    def _code(self):
        code = Path(tempfile.mkdtemp()) / 'code'
        files = {'a.py': b'x = 1\n', 'configs/t.yaml': b'k: 1\n', 'README.md': b'r\n',
                 '__pycache__/a.cpython-39.pyc': b'\x00bytecode'}
        for rel, data in files.items():
            (code / rel).parent.mkdir(parents=True, exist_ok=True)
            (code / rel).write_bytes(data)
        listing = {rel: (len(d), hashlib.sha256(d).hexdigest()) for rel, d in files.items()}
        return code, listing

    def test_code_copy(self):
        code, listing = self._code()
        dest = code.parent / 'work'
        copied = rn.make_code_copy(code, listing, dest)
        self.assertEqual(sorted(copied), ['a.py', 'configs/t.yaml'])
        self.assertFalse((dest / '__pycache__').exists())
        rn.verify_code_copy(dest, copied)
        with self.assertRaisesRegex(rn.RunnerError, 'exists'):
            rn.make_code_copy(code, listing, dest)
        (dest / 'a.py').write_text('x = 2\n')
        with self.assertRaisesRegex(rn.RunnerError, 'changed'):
            rn.verify_code_copy(dest, copied)

    def test_code_copy_refusals(self):
        code, listing = self._code()
        (code / 'extra.py').write_text('y = 1\n')
        with self.assertRaisesRegex(rn.RunnerError, 'not in the listing'):
            rn.make_code_copy(code, listing, code.parent / 'w1')
        code, listing = self._code()
        listing['a.py'] = (6, '0' * 64)
        with self.assertRaisesRegex(rn.RunnerError, 'does not match'):
            rn.make_code_copy(code, listing, code.parent / 'w2')
        code, listing = self._code()
        os.symlink('/etc/hostname', code / 'link.py')
        with self.assertRaisesRegex(rn.RunnerError, 'symbolic link'):
            rn.make_code_copy(code, listing, code.parent / 'w3')


class CodeReadingHelpers(unittest.TestCase):
    def _torch_like_zip(self, pickle_bytes):
        p = Path(tempfile.mkdtemp()) / 'ck.pth'
        with zipfile.ZipFile(p, 'w', compression=zipfile.ZIP_STORED) as z:
            z.writestr('archive/data.pkl', pickle_bytes)
            z.writestr('archive/version', '3\n')
        return p

    def test_scan_and_structure_of_a_plain_state_dict(self):
        data = pickle.dumps({'net': collections.OrderedDict([('w', 1)]), 'epoch': 3}, protocol=2)
        p = self._torch_like_zip(data)
        rep = scan.scan_checkpoint(p)
        self.assertTrue(rep['ok'], rep['refusals'])
        self.assertEqual(ps.read_structure(p)['top_level_keys'], ['net', 'epoch'])

    def test_scan_refuses_an_unsafe_global_without_running_it(self):
        data = b'\x80\x02cos\nsystem\nq\x00X\x04\x00\x00\x00trueq\x01\x85q\x02Rq\x03.'
        rep = scan.scan_checkpoint(self._torch_like_zip(data))
        self.assertFalse(rep['ok'])
        self.assertIn('archive/data.pkl: global outside the allowlist: os.system',
                      rep['refusals'])

    def test_npz_headers_flag_object_arrays(self):
        p = Path(tempfile.mkdtemp()) / 'a.npz'
        np.savez(p, coords=np.zeros((3, 3), np.float32), meta=np.array({'k': 1}, dtype=object))
        out = Path(tempfile.mkdtemp()) / 'h.json'
        with redirect_stdout(io.StringIO()):
            nh.main(str(out), [str(p)])
        h = json.loads(out.read_text())['a.npz']
        self.assertFalse(h['coords.npy']['object_dtype'])
        self.assertTrue(h['meta.npy']['object_dtype'])

    def test_demo_slice_check(self):
        rng = np.random.default_rng(4)
        ground = np.column_stack([rng.uniform(0, 20, 400), rng.uniform(0, 20, 400), np.zeros(400)])
        trunks = []
        for i, (x, y) in enumerate([(5, 5), (15, 15)], start=1):
            z = np.linspace(0.1, 20, 200)
            trunks.append(np.column_stack([np.full(200, x), np.full(200, y), z, np.full(200, i)]))
        t = np.vstack(trunks)
        coords = np.vstack([ground, t[:, :3]])
        labels = np.r_[np.zeros(400), np.ones(len(t))]
        inst = np.r_[np.zeros(400), t[:, 3]].astype(int)
        r = dsc.slice_check(coords, labels, inst)
        self.assertEqual((r['n_trees'], r['n_trees_in_slice']), (2, 2))
        self.assertAlmostEqual(r['slice_centre'], 0.1 + 0.1 * 19.9, places=6)


class PostRunAnalyses(unittest.TestCase):
    def test_slice_rule_and_image_scale(self):
        z = np.r_[np.linspace(0, 40, 401), [4.2, 4.1]]
        xyz = np.column_stack([np.linspace(0, 50, len(z)), np.zeros(len(z)), z]).astype(np.float32)
        r = pra.slice_figures(xyz)
        # slice at 10% of 40 m, 0.8 m (2% of 40 m) on each side
        self.assertEqual(r['slice_points'], int(((z >= 3.2) & (z <= 4.8)).sum()))
        self.assertFalse(r['whole_projection_used'])
        ext = r['drawn_extent_m']
        self.assertAlmostEqual(r['pixels_per_metre'], 1020 / (1.2 * ext))
        gap = np.column_stack([[0, 10, 20], [0, 0, 0], [0.0, 30.0, 40.0]]).astype(np.float32)
        r = pra.slice_figures(gap)                       # nothing within 4 +- 0.8 m
        self.assertTrue(r['whole_projection_used'])
        self.assertEqual(r['points_drawn'], 3)

    def test_tree_points_are_matched_to_input_rows_in_order(self):
        rng = np.random.default_rng(5)
        xyz = rng.uniform(0, 10, (200, 3)).astype(np.float32)
        xyz[:, 2] -= 0.4                                  # negative z: the routine shifts it
        keep = rng.random(200) < 0.6
        tree = xyz[keep].copy()
        tree[:, 2] += np.float32(abs(xyz[:, 2].min()) + 1.0)
        flags = pra.align_tree_points(xyz, tree)
        np.testing.assert_array_equal(flags.astype(bool), keep)
        with self.assertRaises(SystemExit):
            pra.align_tree_points(xyz, tree[::-1])


if __name__ == '__main__':
    unittest.main()
