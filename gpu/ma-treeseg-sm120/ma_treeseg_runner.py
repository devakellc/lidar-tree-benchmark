#!/usr/bin/env python3
"""Runs the MA-TreeSeg routine inside the matreeseg-sm120 image: one mode per
container, started by run_container.sh (no network, a non-root user, read-only
mounts except the output folder).

    import-check   the image's packages, the forced weights-only load, the code
                   copy's digests, and an import of the release's routine
                   module (no GPU; nothing from the release is called)
    card-check     the GPU: spconv's PointToVoxel and a sparse convolution,
                   NIBIO.pth loaded strictly into the network the routine
                   builds and one forward pass, and Segment Anything ViT-H on a
                   synthetic image
    install-check  the routine on the release's example plot, called with the
                   arguments the README's worked example passes through the
                   agent's tool; the recovery of its 28 labelled trees
    cell           the routine on one pilot cell (Amendment 1, A1.1)

Every mode except import-check makes a fresh copy of the release's .py and
.yaml files (no __pycache__, no .pyc), checks each against the archive
listing's SHA-256, and runs in it, so the routine writes output/ there. In
install-check and cell the recording wrapper of Amendment 1 (A1.5) records
what detect_base_points_sam3() returns unless --no-wrapper is given. The
routine's printed messages are kept, and run.json records the path its trunk
bases came from, the base points, wall time, peak GPU memory and the SHA-256
of every input and output.

Module-level code imports only the standard library, so the helpers can be
tested without torch; torch, numpy and the release are imported in the modes.
"""
import argparse
import csv
import hashlib
import importlib
import importlib.util
import io
import json
import os
import re
import shutil
import sys
import time
import traceback
from pathlib import Path

HERE = Path(__file__).resolve().parent
SAM_NAME = 'sam_vit_h_4b8939.pth'


class RunnerError(Exception):
    """A precondition of the run that does not hold."""


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for block in iter(lambda: f.read(1 << 20), b''):
            h.update(block)
    return h.hexdigest()


def load_pins(path=HERE / 'pins.json'):
    return json.loads(Path(path).read_text())


def verify_file(path, pin):
    path = Path(path)
    if not path.is_file():
        raise RunnerError(f'missing {path}')
    if 'bytes' in pin and path.stat().st_size != pin['bytes']:
        raise RunnerError(f'{path}: {path.stat().st_size} bytes, pinned {pin["bytes"]}')
    got = sha256_file(path)
    if got != pin['sha256']:
        raise RunnerError(f'{path}: SHA-256 {got}, pinned {pin["sha256"]}')
    return got


def check_environment(env=None, find_spec=importlib.util.find_spec, uid=None):
    """The container settings of Amendment 1; refuses any that do not hold."""
    env = os.environ if env is None else env
    uid = os.getuid() if uid is None else uid
    problems = []
    if env.get('TORCH_FORCE_WEIGHTS_ONLY_LOAD') != '1':
        problems.append('TORCH_FORCE_WEIGHTS_ONLY_LOAD is not 1')
    if env.get('TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD'):
        problems.append('TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD is set')
    if env.get('PYTHONDONTWRITEBYTECODE') != '1':
        problems.append('PYTHONDONTWRITEBYTECODE is not 1')
    if find_spec('sam3') is not None:
        problems.append('a sam3 module is importable')
    if uid == 0:
        problems.append('running as root')
    if problems:
        raise RunnerError('; '.join(problems))
    return {'TORCH_FORCE_WEIGHTS_ONLY_LOAD': '1', 'PYTHONDONTWRITEBYTECODE': '1',
            'sam3_importable': False, 'uid': uid}


def read_listing(listing_csv, prefix):
    """Relative path -> (bytes, SHA-256) for the code archive's members."""
    out = {}
    with open(listing_csv, newline='') as f:
        for row in csv.DictReader(f):
            p = row['path']
            if not p.startswith(prefix):
                raise RunnerError(f'listing path outside {prefix}: {p}')
            out[p[len(prefix):]] = (int(row['bytes']), row['sha256'])
    return out


def make_code_copy(code_dir, listing, dest):
    """Copies the release's .py and .yaml files into a new folder, checked.

    The code folder may hold only files the listing names; symbolic links,
    bytecode and __pycache__ folders are never copied.
    """
    code_dir, dest = Path(code_dir), Path(dest)
    if dest.exists():
        raise RunnerError(f'{dest} exists; every run takes a fresh copy')
    present = {}
    for p in code_dir.rglob('*'):
        if p.is_symlink():
            raise RunnerError(f'symbolic link in the release code: {p}')
        if p.is_file():
            present[p.relative_to(code_dir).as_posix()] = p
    extra = sorted(set(present) - set(listing))
    if extra:
        raise RunnerError(f'files not in the listing: {extra[:5]}')
    copied = {}
    for rel, (nbytes, digest) in sorted(listing.items()):
        if '__pycache__' in rel.split('/') or not rel.endswith(('.py', '.yaml')):
            continue
        src = present.get(rel)
        if src is None:
            raise RunnerError(f'listed file missing: {rel}')
        target = dest / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src, target)
        got = sha256_file(target)
        if got != digest or target.stat().st_size != nbytes:
            raise RunnerError(f'{rel}: copy does not match the listing')
        copied[rel] = got
    return copied


def verify_code_copy(dest, copied):
    dest = Path(dest)
    for rel, digest in copied.items():
        if sha256_file(dest / rel) != digest:
            raise RunnerError(f'{rel} changed in the code copy')
    stray = [p for p in dest.rglob('*') if p.suffix == '.pyc' or p.name == '__pycache__']
    if stray:
        raise RunnerError(f'bytecode in the code copy: {stray[:3]}')


def install_recorder(module, name, record):
    """Replaces module.name by a function that calls the original with the
    same arguments, keeps a copy of what it returns, and returns that very
    object. Nothing passed in or out is changed."""
    original = getattr(module, name)

    def recorder(*args, **kwargs):
        result = original(*args, **kwargs)
        record['calls'] = record.get('calls', 0) + 1
        record['result'] = _snapshot(result)
        record['kwargs'] = {k: v for k, v in kwargs.items()
                            if isinstance(v, (str, int, float, bool, type(None)))}
        return result

    recorder.__wrapped__ = original
    setattr(module, name, recorder)
    return original


def _snapshot(value):
    copy = getattr(value, 'copy', None)
    if isinstance(value, tuple):
        return tuple(_snapshot(v) for v in value)
    return copy() if callable(copy) else value


# The trunk-base module's messages, by line, that mean the HDBSCAN fallback ran.
FALLBACK_MESSAGES = [
    ('sam unavailable', 'SAM3/SAM2 not available; falling back to HDBSCAN'),        # 486
    ('checkpoint not found', 'Warning: SAM checkpoint not found'),                  # 508
    ('checkpoint file missing', 'Warning: SAM model weights file not found'),       # 516
    ('set_image failed', 'Error setting image'),                                    # 537
    ('no prompts', 'Text prompt found no targets, falling back to HDBSCAN'),        # 548
    ('no initial centres', 'No initial cluster centers found, falling back'),       # 558
    ('no mask above min_score', 'SAM prompt mode did not generate valid results'),  # 610
    ('sam3 stub', 'Running SAM3 detection (stub)'),                                 # 615
    ('sam error', 'SAM3/SAM2 error:'),                                              # 621
]
PROMPT_LINE = re.compile(r'Prompt point (\d+)/(\d+): .*score ([0-9.]+) (✓|✗)')


def classify_path(messages):
    """Which path produced the trunk bases, read from the kept messages."""
    reasons = [r for r, text in FALLBACK_MESSAGES if text in messages]
    prompts = PROMPT_LINE.findall(messages)
    accepted = sum(1 for p in prompts if p[3] == '✓')
    if reasons:
        path = 'hdbscan_fallback'
    elif 'Loading SAM model weights' in messages and accepted > 0:
        path = 'sam'
    else:
        path = 'unknown'
    return {'path': path, 'fallback_reasons': reasons, 'n_prompts': len(prompts),
            'n_accepted': accepted, 'scores': [float(p[2]) for p in prompts]}


class Tee(io.TextIOBase):
    """Writes to the console and to the kept message log."""

    def __init__(self, *streams):
        self.streams = streams

    def write(self, s):
        for st in self.streams:
            st.write(s)
            st.flush()
        return len(s)

    def flush(self):
        for st in self.streams:
            st.flush()


def slice_record(tree_points_npz, z_offset, z_percentage=0.1):
    """The slice the routine cut, by its rule (trunk-base module lines 144 to
    160), from the tree points it wrote; heights back in the input's frame."""
    import numpy as np
    with np.load(tree_points_npz, allow_pickle=False) as d:
        z = d['coords'][:, 2].astype(np.float64)
    if not len(z):
        return {'n_tree_points': 0}
    z_min, z_max = float(z.min()), float(z.max())
    rng = z_max - z_min
    height = z_min + rng * z_percentage
    half = max(rng * 0.02, 0.25)
    n = int(((z >= height - half) & (z <= height + half)).sum())
    return {'n_tree_points': int(len(z)), 'z_range': rng,
            'height_input_frame': height - z_offset, 'half_thickness': half,
            'n_slice_points': n, 'empty_slice_whole_projection_used': n == 0}


def write_base_points(result, path):
    """base_points.csv: id 1..K in the order the routine numbers them (line 876)."""
    import numpy as np
    kind = 'array'
    if isinstance(result, tuple):          # the HDBSCAN fallback returns a pair
        kind = 'pair (fallback)'
        result = result[0]
    pts = np.asarray(result, dtype=np.float64).reshape(-1, 2)
    with open(path, 'w', newline='') as f:
        w = csv.writer(f)
        w.writerow(['id', 'x', 'y'])
        for i, (x, y) in enumerate(pts.tolist(), start=1):
            w.writerow([i, repr(x), repr(y)])
    return {'returned': kind, 'n_base_points': int(len(pts))}


def file_digests(folder):
    folder = Path(folder)
    return {p.relative_to(folder).as_posix(): sha256_file(p)
            for p in sorted(folder.rglob('*')) if p.is_file()}


# ---------------------------------------------------------------------------
# Modes. torch, numpy and the release are imported only here.

def _torch_facts():
    import torch
    facts = {'torch': torch.__version__, 'torch_cuda': torch.version.cuda,
             'cuda_available': torch.cuda.is_available()}
    if torch.cuda.is_available():
        facts['device'] = torch.cuda.get_device_name(0)
        facts['capability'] = list(torch.cuda.get_device_capability(0))
    return facts


def _version_at_least(version, minimum):
    nums = [int(x) for x in re.findall(r'\d+', version.split('+')[0])[:2]]
    return nums >= list(minimum)


def forced_weights_only_test(scratch):
    """A pickle that names a global outside PyTorch's allowlist must be refused
    by torch.load even when the caller asks for weights_only=False."""
    import pickle
    import torch

    class Unsafe:
        def __reduce__(self):
            return (print, ('forced weights-only load was bypassed',))

    path = Path(scratch) / 'unsafe_global.pt'
    torch.save({'x': Unsafe()}, path)
    outcome = {}
    for label, kwargs in (('weights_only not passed', {}),
                          ('weights_only=False passed', {'weights_only': False})):
        try:
            torch.load(path, **kwargs)
            outcome[label] = 'LOADED'
        except pickle.UnpicklingError as e:
            lines = [ln for ln in str(e).splitlines() if 'Unsupported global' in ln]
            outcome[label] = 'refused: ' + (lines[0].strip() if lines else str(e)[:120])
    path.unlink()
    safe = Path(scratch) / 'plain_tensors.pt'
    torch.save({'w': torch.zeros(2)}, safe)
    outcome['plain tensors'] = 'loaded' if torch.load(safe)['w'].shape == (2,) else 'wrong'
    safe.unlink()
    if any(v == 'LOADED' for v in outcome.values()):
        raise RunnerError(f'forced weights-only load not honoured: {outcome}')
    return outcome


def mode_import_check(a, pins, out):
    rec = {'mode': 'import-check', 'environment': check_environment()}
    import torch
    rec['torch'] = _torch_facts()
    if not _version_at_least(torch.__version__, (2, 6)):
        raise RunnerError(f'torch {torch.__version__} is older than 2.6')
    versions = {}
    for name in ('numpy', 'scipy', 'sklearn', 'cv2', 'PIL', 'matplotlib', 'yaml',
                 'spconv', 'cumm', 'timm', 'tensorboardX', 'munch', 'hdbscan',
                 'segment_anything', 'torchvision', 'google.protobuf'):
        mod = importlib.import_module(name)
        versions[name] = getattr(mod, '__version__', 'no __version__')
    from importlib.metadata import version
    for dist in ('timm', 'tensorboardX', 'protobuf', 'munch', 'hdbscan', 'segment-anything'):
        versions[f'{dist} (installed)'] = version(dist)
    importlib.import_module('spconv.pytorch')
    importlib.import_module('spconv.pytorch.utils').PointToVoxel
    importlib.import_module('timm.scheduler').CosineLRScheduler
    importlib.import_module('segment_anything').sam_model_registry
    rec['versions'] = versions
    rec['sam3_import'] = 'fails' if importlib.util.find_spec('sam3') is None else 'IMPORTABLE'
    scratch = out / 'scratch'
    scratch.mkdir()
    rec['forced_weights_only'] = forced_weights_only_test(scratch)
    scratch.rmdir()
    copied = _code_copy(a, pins, out, rec)
    # Import the routine's module (its top level only defines functions and
    # imports packages); nothing from the release is called.
    work = out / 'work'
    os.chdir(work)
    sys.path.insert(0, str(work))
    pcs = importlib.import_module('point_cloud_segmentation')
    rec['release_import'] = {
        'DETECT_BASE_POINTS_AVAILABLE': getattr(pcs, 'DETECT_BASE_POINTS_AVAILABLE', None),
        'CSF_AVAILABLE': getattr(pcs, 'CSF_AVAILABLE', None),
        'O3D_AVAILABLE': getattr(pcs, 'O3D_AVAILABLE', None)}
    verify_code_copy(work, copied)
    rec['bytecode_written'] = False
    return rec


def _code_copy(a, pins, out, rec):
    listing = Path(a.listing)
    verify_file(listing, pins['listing'])
    entries = read_listing(listing, pins['code_prefix'])
    copied = make_code_copy(a.code, entries, out / 'work')
    rec['code_copy'] = {'files': len(copied), 'listing_sha256': pins['listing']['sha256'],
                        'digests': copied}
    return copied


def _sam_checkpoint(a, pins, work):
    verify_file(a.sam, pins['sam'])
    (work / 'checkpoints').mkdir()
    link = work / 'checkpoints' / SAM_NAME
    link.symlink_to(Path(a.sam).resolve())
    return link


def mode_card_check(a, pins, out):
    rec = {'mode': 'card-check', 'environment': check_environment()}
    import numpy as np
    import torch
    rec['torch'] = _torch_facts()
    if not torch.cuda.is_available():
        raise RunnerError('no CUDA device in the container')
    dev = torch.device('cuda:0')
    # 1. spconv alone, so that a failure here is the runtime's.
    import spconv.pytorch as spconv
    from spconv.pytorch.utils import PointToVoxel
    torch.manual_seed(0)
    pts = torch.rand(5000, 4, device=dev)
    pts[:, :3] *= 9.9
    gen = PointToVoxel(vsize_xyz=[0.15] * 3, coors_range_xyz=[0, 0, 0, 10, 10, 10],
                       num_point_features=4, max_num_voxels=5000,
                       max_num_points_per_voxel=3, device=dev)
    vf, vc, _, v2p = gen.generate_voxel_with_id(pts)
    idx = torch.cat([torch.zeros(len(vc), 1, dtype=torch.int32, device=dev), vc.int()], 1)
    x = spconv.SparseConvTensor(vf.sum(1), idx, [67, 67, 67], 1)
    y = spconv.SubMConv3d(4, 8, 3, padding=1, bias=False).to(dev)(x)
    rec['spconv'] = {'voxels': int(len(vc)), 'unmapped_points': int((v2p == -1).sum()),
                     'subm_out': list(y.features.shape)}
    # 2. NIBIO.pth into the network the routine builds (point_cloud_segmentation.py
    #    lines 588 to 612), strictly, then one forward pass on a synthetic cloud.
    copied = _code_copy(a, pins, out, rec)
    work = out / 'work'
    os.chdir(work)
    sys.path.insert(0, str(work))
    verify_file(a.model, pins['model'])
    from MAPtreeseg.model import TreeLearnMultiAnchor
    from MAPtreeseg.util.parser import get_config
    m = get_config('configs/training/train_multi_anchor.yaml').model
    net = TreeLearnMultiAnchor(
        channels=m.get('channels', 32), num_blocks=m.get('num_blocks', 7),
        kernel_size=m.get('kernel_size', 3), dim_coord=m.get('dim_coord', 3),
        dim_feat=m.get('dim_feat', 1), num_anchors=m.get('num_anchors', 3),
        use_feats=m.get('use_feats', False), use_coords=m.get('use_coords', False),
        spatial_shape=m.get('spatial_shape', None),
        max_num_points_per_voxel=m.get('max_num_points_per_voxel', 3),
        voxel_size=m.get('voxel_size', 0.15)).to(dev)
    ckpt = torch.load(a.model, map_location=dev, weights_only=True)
    missing, unexpected = net.load_state_dict(ckpt['net'], strict=True)
    net.eval()
    coords = torch.rand(50000, 3, device=dev) * torch.tensor([30.0, 30.0, 30.0], device=dev)
    batch = {'coords': coords, 'input_feats': torch.zeros(50000, 1, device=dev),
             'batch_ids': torch.zeros(50000, dtype=torch.long, device=dev),
             'centers': coords.mean(0).expand(50000, 3), 'batch_size': 1}
    torch.cuda.reset_peak_memory_stats()
    with torch.no_grad():
        o = net(batch, return_loss=False)
    rec['network'] = {'checkpoint_epoch': int(ckpt.get('epoch', -1)),
                      'missing_keys': list(missing), 'unexpected_keys': list(unexpected),
                      'offset_final': list(o['offset_final'].shape),
                      'finite': bool(torch.isfinite(o['offset_final']).all()),
                      'peak_gpu_allocated_bytes': torch.cuda.max_memory_allocated()}
    del net, ckpt, o
    torch.cuda.empty_cache()
    # 3. Segment Anything through the trunk-base module's own availability check.
    link = _sam_checkpoint(a, pins, work)
    dbp = importlib.import_module('detect_base_points_from_cross_sections')
    rec['sam_available'] = {'check': bool(dbp._check_sam_availability()),
                            'USE_SAM2': bool(dbp.USE_SAM2)}
    from segment_anything import SamPredictor, sam_model_registry
    torch.cuda.reset_peak_memory_stats()
    t0 = time.perf_counter()
    sam = sam_model_registry['vit_h'](checkpoint=str(link)).to(dev)
    pred = SamPredictor(sam)
    img = np.full((1024, 1024, 3), 255, dtype=np.uint8)
    img[500:524, 500:524] = (0, 200, 0)
    pred.set_image(img)
    masks, scores, _ = pred.predict(point_coords=np.array([[512, 512]]),
                                    point_labels=np.array([1]), multimask_output=True)
    rec['sam'] = {'seconds': time.perf_counter() - t0, 'masks': list(masks.shape),
                  'best_score': float(scores.max()),
                  'peak_gpu_allocated_bytes': torch.cuda.max_memory_allocated(),
                  'peak_gpu_reserved_bytes': torch.cuda.max_memory_reserved()}
    verify_code_copy(work, copied)
    return rec


def _run_routine(a, pins, out, rec, call):
    """Copies the code, installs the wrapper, calls the routine, keeps messages."""
    import torch
    copied = _code_copy(a, pins, out, rec)
    work = out / 'work'
    _sam_checkpoint(a, pins, work)
    rec['model_sha256'] = verify_file(a.model, pins['model'])
    rec['sam_sha256'] = pins['sam']['sha256']
    rec['torch'] = _torch_facts()
    if not torch.cuda.is_available():
        raise RunnerError('no CUDA device in the container')
    os.chdir(work)
    sys.path.insert(0, str(work))
    pcs = importlib.import_module('point_cloud_segmentation')
    record = {}
    rec['wrapper'] = not a.no_wrapper
    if not a.no_wrapper:
        install_recorder(pcs, 'detect_base_points_sam3', record)
    log = open(out / 'messages.log', 'w', encoding='utf-8')
    old = sys.stdout, sys.stderr
    sys.stdout, sys.stderr = Tee(old[0], log), Tee(old[1], log)
    torch.cuda.reset_peak_memory_stats()
    t0 = time.perf_counter()
    try:
        result = call(pcs)
        rec['status'], rec['error'] = 'ok', None
    except Exception as e:                     # the routine's own failure is a result
        result = None
        rec['status'] = 'error'
        rec['error'] = f'{type(e).__name__}: {e}'
        traceback.print_exc()
    finally:
        rec['wall_seconds'] = time.perf_counter() - t0
        rec['peak_gpu_allocated_bytes'] = torch.cuda.max_memory_allocated()
        rec['peak_gpu_reserved_bytes'] = torch.cuda.max_memory_reserved()
        sys.stdout, sys.stderr = old
        log.close()
    messages = (out / 'messages.log').read_text(encoding='utf-8')
    rec.update(classify_path(messages))
    if record.get('calls'):
        rec['base_points'] = write_base_points(record['result'], out / 'base_points.csv')
        rec['base_points']['calls'] = record['calls']
        rec['base_points']['kwargs'] = record['kwargs']
    verify_code_copy(work, copied)
    return result


def _z_offset(npz_path):
    import numpy as np
    with np.load(npz_path, allow_pickle=False) as d:
        zmin = float(d['coords'][:, 2].min())
    return abs(zmin) + 1.0 if zmin < 0 else 0.0


def mode_cell(a, pins, out):
    rec = {'mode': 'cell', 'stand_in': False, 'environment': check_environment()}
    rec['input_sha256'] = sha256_file(a.input)
    seg = out / 'segmented.npz'

    def call(pcs):                             # Amendment 1, A1.1
        return pcs.segment_point_cloud(npz_path=str(a.input), model_path=str(a.model),
                                       device='cuda:0', output_npz=str(seg),
                                       save_statistics=False)
    _run_routine(a, pins, out, rec, call)
    tp = out / 'work' / 'output' / 'tree_points_only.npz'
    if tp.exists():
        rec['slice'] = slice_record(tp, _z_offset(a.input))
    return rec


def mode_install_check(a, pins, out):
    rec = {'mode': 'install-check', 'stand_in': False, 'environment': check_environment()}
    rec['demo_sha256'] = verify_file(a.demo, pins['demo'])

    def call(pcs):     # what tree_agent_tools.py lines 147 to 162 pass for the README's example
        return pcs.segment_point_cloud(
            npz_path=str(a.demo), model_path=str(a.model), device='cuda:0',
            output_npz=None, save_statistics=True, dataset_name=None,
            sam_min_score=None, sam_text_prompt=None,
            sam_cross_section_z_percentage=None, sam_cross_section_height=None,
            cloth_filter_mode='auto', search_radius=None, min_cluster_size=None,
            use_local_density=None)
    _run_routine(a, pins, out, rec, call)
    seg = out / 'work' / 'output' / (Path(a.demo).stem + '_segmented.npz')
    if rec['status'] == 'ok' and seg.exists():
        import numpy as np
        sys.path.insert(0, str(HERE))
        from ma_treeseg_adapters import recovered_trees
        with np.load(seg, allow_pickle=False) as d:      # plain members only
            pred = d['pred_instances']
        with np.load(a.demo, allow_pickle=False) as d:
            ref = d['instance_labels']
        rec['recovery'] = recovered_trees(ref, pred)
        rec['pred_instances_sha256'] = hashlib.sha256(
            np.ascontiguousarray(pred).tobytes()).hexdigest()
        rec['slice'] = slice_record(out / 'work' / 'output' / 'tree_points_only.npz',
                                    _z_offset(a.demo))
    return rec


MODES = {'import-check': mode_import_check, 'card-check': mode_card_check,
         'install-check': mode_install_check, 'cell': mode_cell}


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument('mode', choices=sorted(MODES))
    p.add_argument('--code', required=True)
    p.add_argument('--listing', required=True)
    p.add_argument('--out', required=True)
    p.add_argument('--model')
    p.add_argument('--sam')
    p.add_argument('--demo')
    p.add_argument('--input')
    p.add_argument('--no-wrapper', action='store_true')
    a = p.parse_args(argv)
    out = Path(a.out)
    if not out.is_dir() or any(out.iterdir()):
        raise SystemExit(f'{out} must be an existing, empty folder')
    pins = load_pins()
    rec = {'mode': a.mode, 'started_utc': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime()),
           'runner_sha256': sha256_file(__file__),
           'adapters_sha256': sha256_file(HERE / 'ma_treeseg_adapters.py'),
           'pins_sha256': sha256_file(HERE / 'pins.json')}
    code = 0
    try:
        rec.update(MODES[a.mode](a, pins, out))
        if rec.get('status') == 'error':
            code = 3
    except RunnerError as e:
        rec['status'], rec['error'], code = 'refused', str(e), 2
    rec.setdefault('status', 'ok')
    rec['finished_utc'] = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())
    rec['outputs'] = {k: v for k, v in file_digests(out).items()
                      if not k.startswith('work/') or k.startswith('work/output/')}
    (out / 'run.json').write_text(json.dumps(rec, indent=1, default=str) + '\n')
    print(json.dumps({k: rec.get(k) for k in ('mode', 'status', 'error', 'path')}))
    return code


if __name__ == '__main__':
    sys.exit(main())
