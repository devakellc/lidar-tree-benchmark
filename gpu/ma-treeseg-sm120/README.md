# MA-TreeSeg pilot runtime for the RTX 5090

The container and the adapters that run MA-TreeSeg's segmentation routine
for the [MA-TreeSeg pilot](../../docs/ma-treeseg-pilot-protocol.md), as its
Amendment 1 fixes. Nothing here changes the release's code: the release is
mounted read-only, copied into a fresh folder for every run, checked against
its archive listing and called as its own command line calls it. The
[results page](../../results/ma-treeseg-pilot-results.md) records what was
read, fetched, built and run.

## Files

| File | What it does |
| --- | --- |
| `Dockerfile`, `requirements.lock`, `.dockerignore` | A thin layer on the ForestFormer3D image `ff3d-sm120:2026-06-09`: six PyPI wheels pinned by version and SHA-256, installed without dependencies, and the environment of Amendment 1 (`TORCH_FORCE_WEIGHTS_ONLY_LOAD=1`, `PYTHONDONTWRITEBYTECODE=1`) |
| `build.sh` | Builds `matreeseg-sm120:2026-12-08` after checking the base image's ID and the free memory; writes `matreeseg_build_facts.txt`, `matreeseg_freeze.txt` (the version lock) and `matreeseg_pip_check.txt` |
| `pins.json` | SHA-256 of the release files the runner uses, of the Segment Anything checkpoint and of the image |
| `run_container.sh` | Starts one runner mode with no network, the caller's non-root user, 16 GB of memory and no swap beyond it, a read-only root file system, no capabilities, and read-only mounts except the output folder; the GPU modes need `ALLOW_GPU=1` |
| `ma_treeseg_runner.py` | In the container: `import-check`, `card-check`, `install-check` and `cell` (see its header) |
| `ma_treeseg_adapters.py` | On the host: the input adapter (`to-npz`), the output adapter with its refusals (`from-npz`), the installation check's recovery rule, and a dry run's stand-in |
| `scan_checkpoint.py` | The static pickle scan written for the CanopyRS arm's runtime, copied unchanged |
| `pickle_structure.py`, `npz_headers.py`, `npz_stats.py`, `demo_slice_check.py` | The code-reading helpers the results page rests on: a checkpoint's keys and tensor shapes without unpickling, `.npz` headers without loading, a cloud's extents and ground, and where the routine's slice falls on the example plot |
| `post_run_analyses.py` | For `scripts/ma_treeseg_post_run.R`, after the run and outside the protocol: the network's tree calls per source point and the slice Segment Anything was shown, per cell and for the release's example |

Regressions: `python3 -I -m unittest discover -s tests -p 'test_ma_treeseg_runtime.py'`
for this folder and `tests/testthat/test-ma-treeseg-pilot.R` for the host side
([`scripts/ma_treeseg_pilot.R`](../../scripts/ma_treeseg_pilot.R)).

## Build and the checks without a GPU

```sh
bash gpu/ma-treeseg-sm120/build.sh
bash gpu/ma-treeseg-sm120/run_container.sh import-check \
  OUT="$CLAUDE_JOB_DIR/ma_treeseg_pilot/run/checks/import-check-$(date -u +%Y%m%dT%H%M%SZ)"
```

The import check, with no GPU, confirms the environment settings, that
`sam3` does not import, torch 2.6 or later, the six added packages, that
`torch.load` refuses a global outside PyTorch's allowlist even when
`weights_only=False` is passed, the code copy's digests, and that the
routine's module imports; nothing from the release is called. The release is
expected under `$CLAUDE_JOB_DIR/ma_treeseg_pilot/inventory-20261208T052024Z`
and the Segment Anything checkpoint under
`$CLAUDE_JOB_DIR/ma_treeseg_pilot/weights/sam/fetch-20261208T055354Z`
(`RELEASE=` and `SAM=` override them).

## The GPU phase, in order

Each step needs the card free of other jobs and a new output folder; `J` is
`$CLAUDE_JOB_DIR/ma_treeseg_pilot/run`. The pilot's inputs are read from the
paper's job directory and its sealed clips, never written.

```sh
J="$CLAUDE_JOB_DIR/ma_treeseg_pilot/run"
# 1. The card: spconv, NIBIO.pth in the network, Segment Anything.
bash gpu/ma-treeseg-sm120/run_container.sh card-check OUT="$J/checks/card-check" ALLOW_GPU=1
# 2. The installation check on the release's example, with and without the wrapper.
bash gpu/ma-treeseg-sm120/run_container.sh install-check OUT="$J/checks/install-check" ALLOW_GPU=1
bash gpu/ma-treeseg-sm120/run_container.sh install-check OUT="$J/checks/install-check-nowrapper" \
  ALLOW_GPU=1 WRAPPER=0
python3 -I gpu/ma-treeseg-sm120/ma_treeseg_adapters.py compare-labels \
  "$J/checks/install-check/work/output/plot_23_annotated_segmented.npz" \
  "$J/checks/install-check-nowrapper/work/output/plot_23_annotated_segmented.npz"
# 3. The eight cells' inputs, then the eight cells, then the scores.
Rscript scripts/ma_treeseg_pilot.R STAGE=prepare SRC="$CLAUDE_JOB_DIR/paper_runs" OUT="$J"
for c in "$J"/cells/*/; do
  bash gpu/ma-treeseg-sm120/run_container.sh cell CELL="$c" ALLOW_GPU=1
done
Rscript scripts/ma_treeseg_pilot.R STAGE=score SRC="$CLAUDE_JOB_DIR/paper_runs" OUT="$J"
```

If the GPU runtime refuses to start a container with a read-only root file
system, add `HARDEN=0` to every command: it drops only the three settings
added beyond Amendment 1's list (the read-only root, the dropped
capabilities, no privilege escalation).

If the two installation-check runs label the example differently, a third
run without the wrapper (`OUT="$J/checks/install-check-nowrapper-2"`) shows
whether the routine itself varies between runs. If the routine stops with an
error or returns no instance on its own example, stop there (Amendment 1,
A1.8).
