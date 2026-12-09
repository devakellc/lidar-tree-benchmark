"""Tests for gpu/canopyrs-sm120/extract_model.py and load_check.py.

They need PyTorch, which the host does not have; they are skipped there and
run inside the CanopyRS image (no network):

    docker run --rm --network none --memory=8g --memory-swap=8g \
      --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD:/repo:ro" -w /repo \
      canopyrs-sm120:2026-12-08 python -m unittest discover -s tests -p 'test_canopyrs_extract.py'
"""
import collections
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path

try:
    import torch
except ImportError:                     # the host: skip
    torch = None

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / 'gpu' / 'canopyrs-sm120'))

TRIGGERED = []


def side_effect(*args):
    """Would record a call if the unpickler ever resolved and ran it."""
    TRIGGERED.append(args)
    return args


class Payload:
    """Pickles as a call to side_effect: the extractor must stub it."""

    def __reduce__(self):
        return (side_effect, ('ran',))


class State:
    def __init__(self):
        self.betas = [0.9, 0.999]


@unittest.skipIf(torch is None, 'PyTorch is not installed')
class ExtractTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self.tmp.name)
        TRIGGERED.clear()
        import extract_model
        extract_model.Inert.names.clear()
        self.em = extract_model

    def tearDown(self):
        self.tmp.cleanup()

    def checkpoint(self, model, extra=True):
        base = torch.arange(24, dtype=torch.float32)
        obj = {'model': model}
        if extra:
            obj.update(trainer={'payload': Payload(), 'state': State(),
                                'counts': collections.defaultdict(int)},
                       iteration=5, shares_storage=base[4:8])
        path = self.dir / 'published.pth'
        torch.save(obj, path)
        return path

    def run_extract(self, src):
        dst, rep = self.dir / 'model_only.pth', self.dir / 'report.json'
        code = self.em.main([str(src), str(dst), str(rep)])
        return code, dst, json.loads(rep.read_text())

    def model(self):
        base = torch.arange(24, dtype=torch.float32)
        return collections.OrderedDict(
            whole=base,
            view=base[6:18].view(3, 4),             # offset into a shared storage
            strided=base.view(4, 6).t(),            # non-contiguous view
            ints=torch.tensor([3, -1, 7], dtype=torch.int64),
            half=torch.linspace(0, 1, 5).to(torch.float16))

    def test_extracts_model_only_and_stubs_the_rest(self):
        model = self.model()
        code, dst, rep = self.run_extract(self.checkpoint(model))
        self.assertEqual(code, 0)
        self.assertEqual(TRIGGERED, [])
        self.assertIn(f'{__name__}.side_effect', rep['stubbed_names'])
        self.assertIn(f'{__name__}.State', rep['stubbed_names'])
        self.assertEqual(rep['top_level_keys'], ['iteration', 'model', 'shares_storage', 'trainer'])
        self.assertEqual(rep['model_tensors'], 5)
        self.assertEqual(rep['tensors_differing'], [])
        back = torch.load(dst, map_location='cpu', weights_only=True)
        self.assertEqual(sorted(back), ['model'])
        self.assertEqual(list(back['model']), list(model))
        for k, t in model.items():
            self.assertEqual(back['model'][k].dtype, t.dtype)
            self.assertTrue(torch.equal(back['model'][k], t), k)

    def test_refuses_a_model_entry_that_is_not_tensors(self):
        path = self.checkpoint({'w': torch.ones(2), 'bad': Payload()})
        code, dst, rep = self.run_extract(path)
        self.assertEqual(code, 2)
        self.assertEqual(TRIGGERED, [])
        self.assertFalse(dst.exists())
        self.assertIn('model entry is not a mapping of tensors', rep['refused'])

    def test_refuses_a_file_without_model(self):
        path = self.dir / 'published.pth'
        torch.save({'state_dict': {'w': torch.ones(2)}}, path)
        code, dst, rep = self.run_extract(path)
        self.assertEqual(code, 2)
        self.assertIn('no top-level model entry', rep['refused'])

    def test_refuses_a_bad_layout(self):
        path = self.checkpoint(self.model())
        path.write_bytes(b'junk' + path.read_bytes())
        code, dst, rep = self.run_extract(path)
        self.assertEqual(code, 2)
        self.assertTrue(rep['refused'])
        self.assertFalse(dst.exists())

    def test_view_from_record_checks_the_element_count(self):
        ref = self.em.TensorRef(self.em.StorageRef(self.em.StorageType('FloatStorage'), 0, 'cpu', 3),
                                0, (2,), (1,))
        with self.assertRaises(ValueError):
            self.em.view_from_record(b'\x00' * 8, ref)

    def test_load_check(self):
        import load_check
        good = self.dir / 'good.pth'
        torch.save({'model': self.model()}, good)
        self.assertEqual(load_check.main([str(good), str(self.dir / 'r1.json')]), 0)
        extra = self.dir / 'extra.pth'
        torch.save({'model': self.model(), 'iteration': 5}, extra)
        self.assertEqual(load_check.main([str(extra), str(self.dir / 'r2.json')]), 1)
        unsafe = self.dir / 'unsafe.pth'
        torch.save({'model': self.model(), 'trainer': State()}, unsafe)
        self.assertEqual(load_check.main([str(unsafe), str(self.dir / 'r3.json')]), 2)
        self.assertIn('refused', json.loads((self.dir / 'r3.json').read_text()))


if __name__ == '__main__':
    unittest.main()
