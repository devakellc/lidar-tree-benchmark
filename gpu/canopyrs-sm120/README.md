# CanopyRS detectors on the RTX 5090 (sm_120)

The container behind the CanopyRS imagery arm. The arm, its settings and its
checks are fixed in the [protocol](../../docs/canopyrs-arm-protocol.md); the
pinned upstream sources are in
[canopyrs-arm-sources.json](../../docs/canopyrs-arm-sources.json); the
[results](../../results/canopyrs-arm-results.md) give what was run and found.

## Files

| File | Role |
| --- | --- |
| [`Dockerfile`](Dockerfile) | Base image by digest; CanopyRS, detrex and detectron2 at the pinned commits, built for compute capability 12.0; geodataset from a clone at its pinned commit |
| [`run_canopyrs.py`](run_canopyrs.py) | Runs one detector's preset over the crops, one fresh attempt folder per attempt, and writes box centres and the detector-stage diagnostics |
| [`scan_checkpoint.py`](scan_checkpoint.py) | Static check of a checkpoint's zip layout and pickle opcodes against the protocol's allowlist; standard library only |
| [`extract_model.py`](extract_model.py) | Restricted unpickling of a published checkpoint: keeps the `model` weights, re-saves them alone and compares every tensor with the original storage records |
| [`load_check.py`](load_check.py) | Restricted load (`weights_only=True`) of the re-saved file before upstream reads it |
| [`import_test.py`](import_test.py) | CPU-only import test: compiled operators, both presets parsed, both models built without weights; not a detector run |
| [`check_keys.py`](check_keys.py) | CPU check that upstream's checkpointer loads every re-saved weight into both models (all keys present, every tensor equal); kept as it ran |
| [`b1_run.sh`](b1_run.sh) | Host wrapper used for every GPU container of the run: checks free memory and the card before starting, applies the caps, logs card memory and compute processes. A record of what ran, committed unchanged: it holds the job directory's absolute path (`J=` on line 6), which would have to change to run it anywhere else |

The host side is in `scripts/`: `canopyrs_checks.R` (checks that need no
model), `canopyrs_crops.R` (crops), `canopyrs_configs.R` (the configuration
copies), `detect_canopyrs_sweep.R` (scoring), `analyze_canopyrs.R`
(diagnostics and comparisons), `canopyrs_report_tables.R` (the results
page's tables) and `canopyrs_manifest.R` (run manifest).

## Known limits of the runner

`run_canopyrs.py` is kept exactly as it ran, because the run records name its
SHA-256. Two gaps are closed on the analysis side instead:

- A full pass exits with status 0 even when plots failed (only the smoke test
  returns 1 on failure). `analyze_canopyrs.R STEP=diagnostics` refuses to go
  on unless every plot has a successful pass-1 attempt in `attempts.csv`.
- When the detector component's GeoPackage is missing, the runner writes an
  empty `<plot>_detector_boxes.csv`. The diagnostics step requires that file
  to name exactly the tiles the tilerizer wrote, and at least one.

The runner also keeps `aggregator_score` and falls back to `detector_score`
without saying so when the former is absent; the diagnostics step checks that
both are present and equal to the cached scores for every final box.

## Build

```sh
cd gpu/canopyrs-sm120
DOCKER_BUILDKIT=0 docker build --memory=16g --memory-swap=16g \
  --build-arg MAX_JOBS=4 -t canopyrs-sm120:2026-12-08 .
```

The build needs network access; runs do not. The image used for the
detector runs, built on 8 December 2026, is
`sha256:245c90e8e69fbf59ced47d2a78afc1a0995eca42491678a9e5afd184959908e6`
(18.8 GB). The first phase's checks ran on the previous build,
`sha256:1d230912ca48…`, which differs only in `run_canopyrs.py` (protocol
amendment 7). Its version lock, conda list and build facts are
[`canopyrs_freeze.txt`](canopyrs_freeze.txt),
[`canopyrs_conda.txt`](canopyrs_conda.txt) and
[`canopyrs_build_facts.txt`](canopyrs_build_facts.txt). The build facts show an
empty architecture list because no GPU is visible during a build; the import
test reads the compute capability (12.0) from the compiled operators.

## Weights

The published checkpoints are never passed to `torch.load`. Each is read by
`extract_model.py`, which keeps only the `model` weights, saves them alone as
`model_only.pth`, and proves every tensor byte-identical to the original's
storage record; `load_check.py` then loads the new file with
`weights_only=True`. Upstream reads only `model_only.pth`.

```sh
J=work/canopyrs_arm            # the arm's job directory
for m in dino-resnet50-single-6p0cm-S dino-swin-l-384-multi-NQOS; do
  docker run --rm --network none --memory=16g --memory-swap=16g \
    --user "$(id -u):$(id -g)" -e HOME=/tmp \
    -v "$J/weights:/weights:ro" -v "$J/weights_resaved/$m:/out" \
    canopyrs-sm120:2026-12-08 python /opt/canopyrs-arm/extract_model.py \
      /weights/$m/model_best.pth /out/model_only.pth /out/extract_report.json
done
```

## Running

Every container gets a memory cap, no network, a non-root user, read-only
inputs and one writable output folder. If a bind mount comes up empty, copy
the inputs in with `docker cp` and check their SHA-256 inside the container
before running. The smoke test, once per detector (it freezes the protocol):

```sh
for m in multi selvabox; do
  docker run --rm --gpus all --network none --memory=16g --memory-swap=16g \
    --shm-size=8g --user "$(id -u):$(id -g)" -e HOME=/tmp \
    -v "$J/run/crops:/crops:ro" -v "$J/run/configs:/configs:ro" \
    -v "$J/weights_resaved:/weights:ro" -v "$J/run/detect:/out" \
    canopyrs-sm120:2026-12-08 python /opt/canopyrs-arm/run_canopyrs.py \
      MODEL=$m CONFIGS=/configs OUT=/out SMOKE=/crops/smoke/SOAP_smoke.tif
done
```

The full run is the same command with `CROPS=/crops` in place of `SMOKE=…`,
then again with `CROPS=/crops PASS=2` for the ten repeat plots. On the host
afterwards:

```sh
P=work/paper_runs
for m in multi selvabox; do
  Rscript scripts/detect_canopyrs_sweep.R MODEL=$m PAPER_JOB=$P OUT=$J/run
done
Rscript scripts/analyze_canopyrs.R STEP=diagnostics PAPER_JOB=$P OUT=$J/run
Rscript scripts/analyze_canopyrs.R STEP=compare PAPER_JOB=$P OUT=$J/run
Rscript scripts/canopyrs_manifest.R OUT=$J PHASE=B
```
