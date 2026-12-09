"""Regressions for gpu/run_deepforest.py: the runner reads the DeepForest pin
from docs/model-provenance.json, refuses a working directory that would change
what DeepForest loads, loads the pinned revision and refuses to predict unless
the loaded weights and configuration hash to the recorded values; a refusal
exits with the status detect_deepforest_sweep.R checks and writes nothing.

DeepForest is never imported: the loader, the cache lookup and the prediction
are stand-ins, the one test of the real loader seam puts a fake `deepforest`
module in sys.modules, and the process tests stop before the import. The
cache-lookup tests use the huggingface_hub of the interpreter running them
(1.18.0 in gpu/.venv), not the DeepForest environment's (1.20.1). Nothing
reaches the network.

From the repository root:

    gpu/.venv/bin/python -m unittest discover -s tests -p 'test_deepforest_runner.py'
"""
import contextlib
import hashlib
import importlib.util
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import types
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RUNNER = ROOT / 'gpu' / 'run_deepforest.py'
SPEC = importlib.util.spec_from_file_location('run_deepforest', RUNNER)
runner = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(runner)

REPO = 'https://huggingface.co/weecology/deepforest-tree'
REPO_ID = 'weecology/deepforest-tree'
REVISION = 'cc21436bc5d572dde8ff5f93c1e71a32f563cace'
SHA256 = 'd37a7af0b5ba2754282a80d41b4c7b66e8c7149234df5bf3f41bdaf57d329fc8'
CONFIG_SHA256 = '521e0149f0b060237c6994a69bffdff53ce5deb3beb854dad2752a3f8dd49bc4'


def record(repo=REPO, revision=REVISION, weights_file='model.safetensors', sha256=SHA256,
           config_file='config.json', config_sha256=CONFIG_SHA256, config=True):
    arm = {'model': {'repo': repo, 'revision': revision},
           'weights': {'file': weights_file, 'sha256': sha256}}
    if config:
        arm['config'] = {'file': config_file, 'sha256': config_sha256}
    return {'arms': {'deepforest': arm}}


def pin(weights_sha256=SHA256, config_sha256=CONFIG_SHA256):
    return runner.Pin(REPO, REPO_ID, REVISION, 'model.safetensors', weights_sha256,
                      'config.json', config_sha256)


class Workdir(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def write_record(self, content, path=None):
        p = path or self.dir / 'model-provenance.json'
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(content if isinstance(content, str) else json.dumps(content))
        return p

    def files(self, weights=b'recorded weights', config=b'{"num_classes": 1}'):
        """Stand-in cached files; returns a lookup and their digests."""
        paths = {'model.safetensors': self.dir / 'model.safetensors',
                 'config.json': self.dir / 'config.json'}
        paths['model.safetensors'].write_bytes(weights)
        paths['config.json'].write_bytes(config)
        lookups = []

        def lookup(repo_id, filename, revision):
            lookups.append((repo_id, filename, revision))
            return str(paths[filename])
        lookup.calls = lookups
        return lookup, hashlib.sha256(weights).hexdigest(), hashlib.sha256(config).hexdigest()


class ExitContractTests(unittest.TestCase):
    def test_refusal_status_is_the_one_the_sweep_checks(self):
        self.assertEqual(runner.EXIT_PROVENANCE, 3)
        lib = (ROOT / 'scripts' / 'deepforest_pin_lib.R').read_text()
        m = re.search(r'^DF_EXIT_PROVENANCE <- (\d+)L$', lib, re.M)
        self.assertIsNotNone(m)
        self.assertEqual(int(m.group(1)), runner.EXIT_PROVENANCE)


class ReadPinTests(Workdir):
    def test_repository_record(self):
        self.assertEqual(runner.read_pin(), pin())
        self.assertEqual(runner.PROVENANCE, ROOT / 'docs' / 'model-provenance.json')

    def test_written_record(self):
        p = runner.read_pin(self.write_record(record(repo='https://huggingface.co/a/b/')))
        self.assertEqual((p.repo_id, p.revision, p.config_sha256), ('a/b', REVISION, CONFIG_SHA256))

    def test_missing_or_malformed_record(self):
        bad = [
            None,                                              # no file
            '{"arms": ',                                       # not JSON
            {'arms': {}},                                      # no DeepForest arm
            {'arms': {'deepforest': {'model': {'repo': 'x'}}}},  # no revision, no weights
            record(config=False),                              # no config hash
            record(repo='https://example.org/weecology/deepforest-tree'),
            record(repo='https://huggingface.co/deepforest-tree'),
            record(revision='main'),                           # a branch moves
            record(revision='cc21436'),                        # an abbreviation
            record(revision=REVISION.upper()),
            record(weights_file='pytorch_model.bin'),          # not the file DeepForest loads
            record(config_file='deepforest_config.yml'),
            record(sha256=SHA256[:-1]),
            record(sha256=None),
            record(config_sha256='0' * 63),
        ]
        for content in bad:
            path = self.dir / 'absent.json' if content is None else self.write_record(content)
            with self.assertRaises(runner.ProvenanceError, msg=repr(content)):
                runner.read_pin(path)


class WorkingDirectoryTests(Workdir):
    def test_clean_directory_passes(self):
        runner.check_working_directory(pin(), self.dir)

    def test_local_repository_path_refused(self):
        (self.dir / 'weecology' / 'deepforest-tree').mkdir(parents=True)
        with self.assertRaisesRegex(runner.ProvenanceError, 'instead of revision'):
            runner.check_working_directory(pin(), self.dir)

    def test_local_config_yaml_refused(self):
        (self.dir / 'config.yaml').write_text('model:\n  name: other\n')
        with self.assertRaisesRegex(runner.ProvenanceError, 'config.yaml'):
            runner.check_working_directory(pin(), self.dir)


class LoadTests(Workdir):
    def test_happy_path_loads_the_recorded_revision(self):
        lookup, w, c = self.files()
        calls = []
        model = object()

        def make_model(repo_id, revision):
            calls.append((repo_id, revision))
            return model

        got, paths = runner.load_pinned_model(pin(w, c), make_model, lookup)
        self.assertIs(got, model)
        self.assertEqual(calls, [(REPO_ID, REVISION)])
        self.assertEqual(lookup.calls, [(REPO_ID, 'model.safetensors', REVISION),
                                        (REPO_ID, 'config.json', REVISION)])
        self.assertEqual(set(paths), {'model.safetensors', 'config.json'})

    def test_wrong_weights_hash_refused(self):
        lookup, _, c = self.files()
        with self.assertRaisesRegex(runner.ProvenanceError, 'model.safetensors .* not the recorded'):
            runner.load_pinned_model(pin(SHA256, c), lambda r, v: object(), lookup)

    def test_wrong_config_hash_refused(self):
        lookup, w, _ = self.files()
        with self.assertRaisesRegex(runner.ProvenanceError, 'config.json .* not the recorded'):
            runner.load_pinned_model(pin(w, CONFIG_SHA256), lambda r, v: object(), lookup)

    def test_revision_missing_from_cache_refused(self):
        for found in (None, str(self.dir / 'gone.safetensors')):
            with self.assertRaisesRegex(runner.ProvenanceError, 'no cached'):
                runner.load_pinned_model(pin(), lambda r, v: object(), lambda r, f, v: found)

    def test_real_loader_seam_passes_the_revision_and_checks_it(self):
        seen = []

        class FakeDeepForest:
            def __init__(self, config_args=None, keep=True):
                seen.append(config_args)
                m = config_args['model']
                rev = m['revision'] if keep else 'main'
                self.config = types.SimpleNamespace(
                    model=types.SimpleNamespace(name=m['name'], revision=rev))

        fake = types.ModuleType('deepforest')
        fake.main = types.SimpleNamespace(deepforest=FakeDeepForest)
        saved = sys.modules.get('deepforest')
        sys.modules['deepforest'] = fake
        try:
            m = runner.make_deepforest(REPO_ID, REVISION)
            self.assertEqual(m.config.model.revision, REVISION)
            self.assertEqual(seen, [{'model': {'name': REPO_ID, 'revision': REVISION}}])
            # A loader that keeps another revision (the package default is
            # "main") is refused.
            fake.main = types.SimpleNamespace(
                deepforest=lambda config_args=None: FakeDeepForest(config_args, keep=False))
            with self.assertRaisesRegex(runner.ProvenanceError, 'did not keep'):
                runner.make_deepforest(REPO_ID, REVISION)
        finally:
            if saved is None:
                del sys.modules['deepforest']
            else:
                sys.modules['deepforest'] = saved


@unittest.skipUnless(importlib.util.find_spec('huggingface_hub'), 'huggingface_hub not installed')
class CacheLookupTests(Workdir):
    # Runs try_to_load_from_cache of this interpreter's huggingface_hub
    # (1.18.0 in gpu/.venv); the DeepForest environment holds 1.20.1, whose
    # source was read for the same behaviour but is not exercised here.
    def test_snapshot_path_of_the_revision(self):
        snap = self.dir / 'models--weecology--deepforest-tree' / 'snapshots' / REVISION
        snap.mkdir(parents=True)
        (snap / 'model.safetensors').write_bytes(b'w')
        got = runner.cached_file(REPO_ID, 'model.safetensors', REVISION, cache_dir=self.dir)
        self.assertEqual(Path(got), snap / 'model.safetensors')
        self.assertIsNone(runner.cached_file(REPO_ID, 'model.safetensors', 'f' * 40,
                                             cache_dir=self.dir))
        self.assertIsNone(runner.cached_file(REPO_ID, 'config.json', REVISION, cache_dir=self.dir))


class MainTests(Workdir):
    def setUp(self):
        super().setUp()
        self.cwd = self.dir / 'cwd'
        self.cwd.mkdir()
        self.out = self.dir / 'tile.csv'

    def run_main(self, provenance, make_model, lookup):
        predicted = []

        def predict(model, tile, out, patch, overlap):    # writes as the real one does
            predicted.append((model, tile, out, patch, overlap))
            Path(out).write_text('x,y,score,w_m,h_m\n')

        err = io.StringIO()
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(err):
            status = runner.main(['tile.tif', str(self.out)], provenance=provenance,
                                 make_model=make_model, lookup=lookup, predict=predict,
                                 cwd=self.cwd)
        return status, predicted, err.getvalue()

    def assert_nothing_written(self):
        self.assertFalse(self.out.exists())
        self.assertFalse(runner.record_path(self.out).exists())

    def test_missing_record_stops_before_loading(self):
        loaded = []
        status, predicted, err = self.run_main(self.dir / 'absent.json',
                                               lambda r, v: loaded.append(v), lambda *a: None)
        self.assertEqual(status, runner.EXIT_PROVENANCE)
        self.assertEqual((loaded, predicted), ([], []))
        self.assertIn('refused', err)
        self.assert_nothing_written()

    def test_wrong_revision_record_stops_before_loading(self):
        loaded = []
        status, predicted, _ = self.run_main(self.write_record(record(revision='main')),
                                             lambda r, v: loaded.append(v), lambda *a: None)
        self.assertEqual(status, runner.EXIT_PROVENANCE)
        self.assertEqual((loaded, predicted), ([], []))
        self.assert_nothing_written()

    def test_overriding_working_directory_stops_before_loading(self):
        (self.cwd / 'config.yaml').write_text('x: 1\n')
        loaded = []
        status, predicted, err = self.run_main(self.write_record(record()),
                                               lambda r, v: loaded.append(v), lambda *a: None)
        self.assertEqual(status, runner.EXIT_PROVENANCE)
        self.assertEqual((loaded, predicted), ([], []))
        self.assertIn('config.yaml', err)
        self.assert_nothing_written()

    def test_wrong_hash_stops_before_prediction(self):
        lookup, _, c = self.files(weights=b'not the recorded weights')
        status, predicted, err = self.run_main(self.write_record(record(config_sha256=c)),
                                               lambda r, v: object(), lookup)
        self.assertEqual(status, runner.EXIT_PROVENANCE)
        self.assertEqual(predicted, [])
        self.assertIn('not the recorded', err)
        self.assert_nothing_written()

    def test_happy_path_predicts_once_and_writes_the_record(self):
        lookup, w, c = self.files()
        model = object()
        calls = []

        def make_model(repo_id, revision):
            calls.append(revision)
            return model

        status, predicted, _ = self.run_main(self.write_record(record(sha256=w, config_sha256=c)),
                                             make_model, lookup)
        self.assertEqual(status, 0)
        self.assertEqual(calls, [REVISION])
        self.assertEqual(predicted, [(model, 'tile.tif', str(self.out), 400, 0.05)])
        rec = json.loads(runner.record_path(self.out).read_text())
        self.assertEqual(runner.record_path(self.out), self.dir / 'tile.model.json')
        self.assertEqual((rec['repo'], rec['revision'], rec['weights_sha256'], rec['config_sha256']),
                         (REPO, REVISION, w, c))
        # The record hashes the box file as written, after the prediction.
        self.assertEqual(rec['boxes_sha256'],
                         hashlib.sha256(b'x,y,score,w_m,h_m\n').hexdigest())

    def test_usage(self):
        with contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(runner.main([]), 2)


class ProcessTests(Workdir):
    """The runner as a process, the way the sweep calls it."""

    def run_copy(self, provenance_content, cwd_files=()):
        (self.dir / 'gpu').mkdir()
        shutil.copy(RUNNER, self.dir / 'gpu' / 'run_deepforest.py')
        if provenance_content is not None:
            self.write_record(provenance_content, self.dir / 'docs' / 'model-provenance.json')
        cwd = self.dir / 'cwd'
        cwd.mkdir()
        for f in cwd_files:
            (cwd / f).write_text('x: 1\n')
        out = self.dir / 'boxes' / 'tile.csv'
        out.parent.mkdir()
        env = dict(os.environ, HF_HUB_OFFLINE='1', PYTHONDONTWRITEBYTECODE='1')
        p = subprocess.run([sys.executable, str(self.dir / 'gpu' / 'run_deepforest.py'),
                            str(self.dir / 'tile.tif'), str(out)],
                           cwd=cwd, env=env, capture_output=True, text=True, timeout=60)
        return p, out

    def assert_refused(self, p, out):
        self.assertEqual(p.returncode, 3, p.stderr)
        self.assertIn('refused', p.stderr)
        self.assertNotIn('Traceback', p.stderr)
        self.assertEqual(list(out.parent.iterdir()), [])

    def test_missing_record(self):
        self.assert_refused(*self.run_copy(None))

    def test_broken_record(self):
        self.assert_refused(*self.run_copy('{"arms": {"deepforest": '))

    def test_record_with_a_branch_revision(self):
        self.assert_refused(*self.run_copy(record(revision='main')))

    def test_config_yaml_in_the_working_directory(self):
        self.assert_refused(*self.run_copy(record(), cwd_files=('config.yaml',)))


if __name__ == '__main__':
    unittest.main()
