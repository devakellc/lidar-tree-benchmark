#!/usr/bin/env python
# DeepForest runner: an RGB GeoTIFF tile -> tree-crown box centroids in the
# tile's CRS (UTM), written as x,y,score,w_m,h_m CSV. The density-INVARIANT
# optical arm: RGB detection does not degrade with LiDAR point density.
#   python run_deepforest.py <tile.tif> <out.csv> [patch_size] [patch_overlap]
#
# The model is pinned by docs/model-provenance.json, the one place the arm's
# model is recorded (arms.deepforest: the Hugging Face repository, the
# revision as a full commit hash, and the SHA-256 of the revision's
# model.safetensors and config.json). The runner reads the record before it
# imports DeepForest and refuses to start when the record is missing or
# malformed, or when the working directory holds a path named after the model
# repository (huggingface_hub would load that path and ignore the revision)
# or a config.yaml (DeepForest would read it in place of its packaged
# configuration). It loads the recorded revision, hashes the two files that
# revision resolves to in the local Hugging Face cache, and refuses to predict
# unless both hashes are the recorded ones. A refusal exits with status 3
# (EXIT_PROVENANCE, the status detect_deepforest_sweep.R checks) and writes
# nothing. After a prediction it writes <out>.model.json beside the boxes:
# the repository, revision, both hashes and the SHA-256 of the box file, which
# the sweep checks.
#
# Why the cached files are the files that were loaded: DeepForest 2.1.0 builds
# the model in its constructor from config.model.name at config.model.revision
# (deepforest.main.deepforest.__init__ -> create_model -> load_model ->
# RetinaNetHub.from_pretrained). The runner sets both in config_args, so no
# other revision (the package default is "main") is ever resolved.
# huggingface_hub then calls hf_hub_download(repo_id, <file>, revision=<commit
# hash>) for config.json and model.safetensors, which returns <cache>/
# models--<org>--<name>/snapshots/<commit hash>/<file>, reading it from the
# cache when it is there and downloading it there otherwise.
# try_to_load_from_cache() with the same repository, file name and commit hash
# returns that same path from the cache alone, with no network request, so
# hashing it needs no second download.
#
# Running needs the network or a cached torchvision backbone. Building the
# model constructs torchvision's RetinaNet with its ImageNet ResNet-50
# backbone, which torch hub downloads (download.pytorch.org) unless it is in
# the torch cache; offline without it the runner fails with status 1. That
# download cannot change predictions: every one of the 301 tensors of the
# model's state (FrozenBatchNorm backbone, FPN and heads) is in the pinned
# model.safetensors, with matching shapes, so the load overwrites all of the
# downloaded values (checked on 8 December 2026 from the file's header against
# torchvision's RetinaNet state, without loading DeepForest).
import hashlib
import json
import re
import sys
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path

EXIT_PROVENANCE = 3
PROVENANCE = Path(__file__).resolve().parents[1] / "docs" / "model-provenance.json"
HF_PREFIX = "https://huggingface.co/"
# The files huggingface_hub's PyTorchModelHubMixin reads from a revision
# (constants.CONFIG_NAME, constants.SAFETENSORS_SINGLE_FILE); a record naming
# other files could not vouch for what was loaded.
LOADED_CONFIG_FILE = "config.json"
LOADED_WEIGHTS_FILE = "model.safetensors"
# DeepForest's load_config() reads this name from the working directory first.
DEEPFOREST_LOCAL_CONFIG = "config.yaml"


class ProvenanceError(RuntimeError):
    """The recorded model cannot be read, or the loaded files are not it."""


@dataclass(frozen=True)
class Pin:
    repo: str
    repo_id: str
    revision: str
    weights_file: str
    weights_sha256: str
    config_file: str
    config_sha256: str


def read_pin(path=PROVENANCE):
    """The DeepForest pin recorded in docs/model-provenance.json."""
    path = Path(path)
    try:
        record = json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        raise ProvenanceError("no model provenance record at %s" % path) from None
    except (OSError, ValueError) as e:
        raise ProvenanceError("model provenance record %s is unreadable: %s" % (path, e)) from None
    try:
        arm = record["arms"]["deepforest"]
        repo, revision = arm["model"]["repo"], arm["model"]["revision"]
        weights_file, weights_sha256 = arm["weights"]["file"], arm["weights"]["sha256"]
        config_file, config_sha256 = arm["config"]["file"], arm["config"]["sha256"]
    except (KeyError, TypeError):
        raise ProvenanceError("%s has no arms.deepforest model repo and revision, and "
                              "weights and config file and sha256" % path) from None
    if not isinstance(repo, str) or not repo.startswith(HF_PREFIX):
        raise ProvenanceError("recorded model repo is not a Hugging Face URL: %r" % (repo,))
    repo_id = repo[len(HF_PREFIX):].rstrip("/")
    if not re.fullmatch(r"[A-Za-z0-9][\w.-]*/[\w.-]+", repo_id):
        raise ProvenanceError("recorded model repo is not <organization>/<name>: %r" % (repo,))
    if not isinstance(revision, str) or not re.fullmatch(r"[0-9a-f]{40}", revision):
        raise ProvenanceError("recorded revision is not a full commit hash: %r" % (revision,))
    for name, got, want in (("weights", weights_file, LOADED_WEIGHTS_FILE),
                            ("config", config_file, LOADED_CONFIG_FILE)):
        if got != want:
            raise ProvenanceError("recorded %s file is %r; DeepForest loads %s" % (name, got, want))
    for name, digest in (("weights", weights_sha256), ("config", config_sha256)):
        if not isinstance(digest, str) or not re.fullmatch(r"[0-9a-f]{64}", digest):
            raise ProvenanceError("recorded %s sha256 is not 64 hex digits: %r" % (name, digest))
    return Pin(repo, repo_id, revision, weights_file, weights_sha256, config_file, config_sha256)


def check_working_directory(pin, cwd=None):
    """Refuses a working directory that would change what DeepForest loads."""
    cwd = Path.cwd() if cwd is None else Path(cwd)
    if (cwd / pin.repo_id).exists():
        raise ProvenanceError("%s exists in the working directory %s; huggingface_hub would load "
                              "it instead of revision %s" % (pin.repo_id, cwd, pin.revision))
    if (cwd / DEEPFOREST_LOCAL_CONFIG).exists():
        raise ProvenanceError("%s exists in the working directory %s; DeepForest would read it "
                              "instead of its packaged configuration"
                              % (DEEPFOREST_LOCAL_CONFIG, cwd))


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def make_deepforest(repo_id, revision):
    """DeepForest with the given repository and revision as the model it loads."""
    from deepforest import main
    m = main.deepforest(config_args={"model": {"name": repo_id, "revision": revision}})
    if m.config.model.name != repo_id or m.config.model.revision != revision:
        raise ProvenanceError("DeepForest did not keep the requested model %s@%s"
                              % (repo_id, revision))
    return m


def cached_file(repo_id, filename, revision, cache_dir=None):
    """The cached file of `filename` at commit `revision`, or None; cache only.

    cache_dir None is huggingface_hub's default cache, the one DeepForest's
    load uses in the same process.
    """
    from huggingface_hub import try_to_load_from_cache
    path = try_to_load_from_cache(repo_id, filename, cache_dir=cache_dir, revision=revision)
    return path if isinstance(path, str) else None


def load_pinned_model(pin, make_model=make_deepforest, lookup=cached_file):
    """Loads the pinned revision and checks its files; returns (model, paths).

    Raises ProvenanceError, before any prediction, when the revision's weights
    or configuration are not in the local cache after the load or do not hash
    to the record.
    """
    model = make_model(pin.repo_id, pin.revision)
    paths = {}
    for filename, want in ((pin.weights_file, pin.weights_sha256),
                           (pin.config_file, pin.config_sha256)):
        path = lookup(pin.repo_id, filename, pin.revision)
        if path is None or not Path(path).is_file():
            raise ProvenanceError("no cached %s for %s@%s after loading"
                                  % (filename, pin.repo_id, pin.revision))
        digest = sha256_file(path)
        if digest != want:
            raise ProvenanceError("%s of %s@%s hashes to %s, not the recorded %s"
                                  % (filename, pin.repo_id, pin.revision, digest, want))
        paths[filename] = str(path)
    return model, paths


def record_path(out):
    """<out>.model.json beside the box file (x.csv -> x.model.json)."""
    return Path(out).with_suffix(".model.json")


def write_record(out, pin, paths):
    """The model record of a box file, written after the boxes, with their hash."""
    rec = {"repo": pin.repo, "revision": pin.revision,
           "weights_file": pin.weights_file, "weights_sha256": pin.weights_sha256,
           "config_file": pin.config_file, "config_sha256": pin.config_sha256,
           "loaded_from": paths, "boxes": Path(out).name, "boxes_sha256": sha256_file(out),
           "written_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")}
    path = record_path(out)
    path.write_text(json.dumps(rec, indent=2) + "\n", encoding="utf-8")
    return path


def predict_boxes(model, tile, out, patch, overlap):
    import numpy as np
    import pandas as pd
    import rasterio
    from rasterio.transform import xy

    boxes = model.predict_tile(path=tile, patch_size=patch, patch_overlap=overlap)
    if boxes is None or len(boxes) == 0:
        pd.DataFrame(columns=["x", "y", "score", "w_m", "h_m"]).to_csv(out, index=False)
        print("deepforest: 0 boxes -> %s" % out)
        return

    with rasterio.open(tile) as src:
        T = src.transform; res = abs(T.a)                   # m / pixel

    # DeepForest predict_tile returns boxes in PIXEL space (geometry or xmin..ymax),
    # NOT georeferenced -- so always map pixel box centroids through the raster
    # transform to the tile CRS. xmin/xmax are columns (x-pixel), ymin/ymax rows.
    g = getattr(boxes, "geometry", None)
    if g is not None and g.notna().any():
        bn = boxes.geometry.bounds
        pminx, pminy, pmaxx, pmaxy = bn.minx.values, bn.miny.values, bn.maxx.values, bn.maxy.values
    else:
        pminx, pminy = boxes.xmin.values, boxes.ymin.values
        pmaxx, pmaxy = boxes.xmax.values, boxes.ymax.values
    col = (pminx + pmaxx) / 2.0; row = (pminy + pmaxy) / 2.0
    xs, ys = xy(T, row, col)                                 # pixel -> CRS x,y
    xs, ys = np.asarray(xs, float), np.asarray(ys, float)
    w_m = (pmaxx - pminx) * res; h_m = (pmaxy - pminy) * res

    score = boxes.score.values if "score" in boxes else np.ones(len(xs))
    pd.DataFrame({"x": xs, "y": ys, "score": score, "w_m": w_m, "h_m": h_m}).to_csv(out, index=False)
    print("deepforest: %d crown boxes -> %s" % (len(xs), out))


def main(argv=None, provenance=PROVENANCE, make_model=make_deepforest, lookup=cached_file,
         predict=predict_boxes, cwd=None):
    argv = sys.argv[1:] if argv is None else argv
    if len(argv) < 2:
        print("usage: run_deepforest.py <tile.tif> <out.csv> [patch_size] [patch_overlap]",
              file=sys.stderr)
        return 2
    tile, out = argv[0], argv[1]
    patch = int(argv[2]) if len(argv) > 2 else 400
    overlap = float(argv[3]) if len(argv) > 3 else 0.05
    try:
        pin = read_pin(provenance)
        check_working_directory(pin, cwd)
        model, paths = load_pinned_model(pin, make_model, lookup)
    except ProvenanceError as e:
        print("deepforest: refused: %s" % e, file=sys.stderr)
        return EXIT_PROVENANCE
    print("deepforest: %s@%s, weights sha256 %s, config sha256 %s"
          % (pin.repo_id, pin.revision, pin.weights_sha256, pin.config_sha256))
    predict(model, tile, out, patch, overlap)
    print("deepforest: model record -> %s" % write_record(out, pin, paths))
    return 0


if __name__ == "__main__":
    sys.exit(main())
