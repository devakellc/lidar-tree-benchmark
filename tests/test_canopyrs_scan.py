"""Regressions for gpu/canopyrs-sm120/scan_checkpoint.py, the static pickle scan.

Every checkpoint here is synthetic: small zip archives holding hand-built or
pickle-module pickles. Nothing is unpickled; the scan only parses opcodes.

From the repository root:

    python3 -m unittest discover -s tests -p 'test_canopyrs_scan.py'
"""
import collections
import contextlib
import importlib.util
import io
import os.path
import pickle
import struct
import sys
import tempfile
import types
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location(
    'scan', ROOT / 'gpu' / 'canopyrs-sm120' / 'scan_checkpoint.py')
scan = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(scan)


def ustr(s):
    b = s.encode()
    return b'\x8c' + bytes([len(b)]) + b      # SHORT_BINUNICODE


def proto4(body):
    return b'\x80\x04' + body + b'.'


def torch_like(protocol=2):
    """A pickle shaped like PyTorch's zip format for one tensor: an OrderedDict
    holding _rebuild_tensor_v2 of a persistent storage id naming FloatStorage.
    Stand-in modules named torch and torch._utils exist only while pickling."""
    torch = types.ModuleType('torch')
    utils = types.ModuleType('torch._utils')

    class FloatStorage:
        pass

    def _rebuild_tensor_v2(*args):
        raise AssertionError('never called')

    FloatStorage.__module__, FloatStorage.__qualname__ = 'torch', 'FloatStorage'
    _rebuild_tensor_v2.__module__, _rebuild_tensor_v2.__qualname__ = 'torch._utils', '_rebuild_tensor_v2'
    torch.FloatStorage, torch._utils = FloatStorage, utils
    utils._rebuild_tensor_v2 = _rebuild_tensor_v2

    class Storage:
        pass

    class Tensor:
        def __reduce__(self):
            return (_rebuild_tensor_v2, (Storage(), 0, (4,), (1,), False, collections.OrderedDict()))

    class Pickler(pickle.Pickler):
        def persistent_id(self, obj):
            return ('storage', FloatStorage, '0', 'cpu', 4) if isinstance(obj, Storage) else None

    saved = {k: sys.modules.get(k) for k in ('torch', 'torch._utils')}
    sys.modules['torch'], sys.modules['torch._utils'] = torch, utils
    try:
        buf = io.BytesIO()
        Pickler(buf, protocol=protocol).dump(collections.OrderedDict(w=Tensor()))
        return buf.getvalue()
    finally:
        for k, v in saved.items():
            if v is None:
                sys.modules.pop(k, None)
            else:
                sys.modules[k] = v


class ScanPickleTests(unittest.TestCase):
    def test_allowed_names_pass_in_every_protocol(self):
        for proto in (2, 3, 4, 5):
            found, refusals = scan.scan_pickle(pickle.dumps(collections.OrderedDict(a=1), protocol=proto))
            self.assertEqual(refusals, [], proto)
            self.assertIn(('collections', 'OrderedDict'), found)

    def test_torch_like_storage_pickle_passes(self):
        for proto in (2, 4):
            found, refusals = scan.scan_pickle(torch_like(proto))
            self.assertEqual(refusals, [], proto)
            self.assertIn(('torch', 'FloatStorage'), found)
            self.assertIn(('torch._utils', '_rebuild_tensor_v2'), found)

    def test_other_globals_are_refused(self):
        _, refusals = scan.scan_pickle(pickle.dumps(os.path.join, protocol=4))
        self.assertTrue(any('posixpath.join' in r for r in refusals))
        _, refusals = scan.scan_pickle(b'\x80\x02cos\nsystem\nq\x00.')
        self.assertTrue(any('os.system' in r for r in refusals))
        _, refusals = scan.scan_pickle(b'(ibuiltins\neval\n.')          # INST
        self.assertTrue(any('builtins.eval' in r for r in refusals))

    def test_protocol2_names_are_mapped_as_the_unpickler_would(self):
        found, refusals = scan.scan_pickle(b'\x80\x02c__builtin__\nset\nq\x00.')
        self.assertIn(('builtins', 'set'), found)
        self.assertTrue(any('builtins.set' in r for r in refusals))

    def test_extension_opcodes_are_refused(self):
        for op in (b'\x82\x01', b'\x83\x01\x00', b'\x84\x01\x00\x00\x00'):
            _, refusals = scan.scan_pickle(b'\x80\x02' + op + b'.')
            self.assertTrue(any('extension opcode' in r for r in refusals), op)

    def test_stack_global_from_the_memo_resolves(self):
        body = (ustr('collections') + b'\x94' + ustr('OrderedDict') + b'\x94' + b'\x93' + b'\x94'
                + b')R' + b'h\x00h\x01\x93)R' + b'\x86')
        found, refusals = scan.scan_pickle(proto4(body))
        self.assertEqual(refusals, [])
        self.assertEqual(found[('collections', 'OrderedDict')], 2)

    def test_unresolvable_stack_global_is_refused(self):
        body = ustr('collections') + b'K\x05' + b'\x93'      # module, then an int, then STACK_GLOBAL
        _, refusals = scan.scan_pickle(proto4(body))
        self.assertTrue(any('cannot be resolved' in r for r in refusals))
        body = b'h\x07' + ustr('OrderedDict') + b'\x93'       # memo slot never filled
        _, refusals = scan.scan_pickle(proto4(body))
        self.assertTrue(any('cannot be resolved' in r for r in refusals))

    def test_frames_do_not_break_resolution(self):
        frame = b'\x95' + struct.pack('<Q', 30)
        body = frame + ustr('collections') + b'\x94' + ustr('OrderedDict') + b'\x94\x93)R'
        found, refusals = scan.scan_pickle(proto4(body))
        self.assertEqual(refusals, [])

    def test_garbage_is_refused(self):
        _, refusals = scan.scan_pickle(b'\x80\x04\xff\xfe')
        self.assertTrue(refusals)


class ScanArchiveTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def members(self, data_pkl=None, **extra):
        m = {'archive/data.pkl': torch_like() if data_pkl is None else data_pkl,
             'archive/data/0': b'\0' * 16, 'archive/version': b'3\n', 'archive/byteorder': b'little',
             'archive/.data/serialization_id': b'0123456789'}
        m.update(extra)
        return m

    def archive(self, name, members, compression=zipfile.ZIP_STORED):
        path = self.dir / name
        with zipfile.ZipFile(path, 'w', compression=compression) as z:
            for n, data in members.items():
                z.writestr(n, data)
        return path

    def test_pytorch_layout_passes(self):
        r = scan.scan_checkpoint(self.archive('ok.pth', self.members()))
        self.assertTrue(r['ok'], r)
        self.assertEqual(r['pickles'], ['archive/data.pkl'])
        self.assertEqual(r['layout'], {'.data/serialization_id': 1, 'byteorder': 1, 'data.pkl': 1,
                                       'data/<n>': 1, 'version': 1})

    def test_prepended_bytes_are_refused(self):
        ok = self.archive('ok.pth', self.members()).read_bytes()
        bad = self.dir / 'prepended.pth'
        bad.write_bytes(b'#!junk\n' + ok)
        r = scan.scan_checkpoint(bad)
        self.assertFalse(r['ok'])
        self.assertTrue(any('offset 0' in x for x in r['refusals']), r['refusals'])

    def test_appended_bytes_are_refused(self):
        bad = self.dir / 'appended.pth'
        bad.write_bytes(self.archive('ok.pth', self.members()).read_bytes() + b'tail')
        r = scan.scan_checkpoint(bad)
        self.assertFalse(r['ok'])
        self.assertTrue(any('end-of-central-directory' in x for x in r['refusals']), r['refusals'])

    def test_duplicate_names_are_refused(self):
        path = self.dir / 'dup.pth'
        with zipfile.ZipFile(path, 'w') as z:
            for n, data in self.members().items():
                z.writestr(n, data)
            with self.assertWarns(UserWarning):          # zipfile warns, and writes it
                z.writestr('archive/data.pkl', b'\x80\x02cos\nsystem\nq\x00.')
        r = scan.scan_checkpoint(path)
        self.assertFalse(r['ok'])
        self.assertTrue(any('duplicate member names' in x for x in r['refusals']), r['refusals'])
        self.assertTrue(any('os.system' in x for x in r['refusals']), r['refusals'])
        self.assertEqual(r['pickles'], ['archive/data.pkl', 'archive/data.pkl'])

    def test_other_layouts_are_refused(self):
        cases = {
            'stray member': self.members(**{'archive/extra.pkl': torch_like()}),
            'two folders': dict(self.members(), **{'other/data.pkl': torch_like()}),
            'no version': {k: v for k, v in self.members().items() if k != 'archive/version'},
            'top-level file': dict(self.members(), **{'data.pkl': torch_like()}),
            'TorchScript': self.members(**{'archive/constants.pkl': b'\x80\x02).'}),
        }
        for what, members in cases.items():
            r = scan.scan_checkpoint(self.archive(what.replace(' ', '_') + '.pth', members))
            self.assertFalse(r['ok'], what)
        r = scan.scan_checkpoint(self.archive('deflated.pth', self.members(), zipfile.ZIP_DEFLATED))
        self.assertTrue(any('compressed' in x for x in r['refusals']), r['refusals'])

    def test_global_outside_the_allowlist_is_refused(self):
        r = scan.scan_checkpoint(self.archive('bad.pth', self.members(
            data_pkl=pickle.dumps(os.path.join, protocol=4))))
        self.assertFalse(r['ok'])
        self.assertIn('posixpath.join', r['globals'])

    def test_not_a_zip_is_refused(self):
        legacy = self.dir / 'legacy.pth'
        legacy.write_bytes(pickle.dumps(collections.OrderedDict(), protocol=2))
        r = scan.scan_checkpoint(legacy)
        self.assertFalse(r['ok'])
        self.assertTrue(any('offset 0' in x for x in r['refusals']))

    def test_main_exit_codes(self):
        ok = self.archive('ok.pth', self.members())
        bad = self.archive('bad.pth', self.members(data_pkl=b'\x80\x02cos\nsystem\nq\x00.'))
        out = self.dir / 'report.json'
        with contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(scan.main([str(ok), str(out)]), 0)
            self.assertEqual(scan.main([str(bad)]), 1)
        self.assertTrue(out.exists())


if __name__ == '__main__':
    unittest.main()
