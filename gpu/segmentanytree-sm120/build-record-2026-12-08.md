# SegmentAnyTree image: build record of 8 December 2026

This records the rebuild of the SegmentAnyTree image that the Hainan and
TEMPL crown-mask comparisons run. The image the NEON arm used for the paper
(`sha256:27ce258d8a5ab70bdc457523d373848d5065e7b8044d3ef7891ff9e53dee2bd2`)
is no longer on the machine. **This image is not the paper's image byte for
byte.** It is built from the same build files at the same SegmentAnyTree
commit, but packages that the build files do not pin were resolved on the day
of the build, and the base image tag was resolved again. Whether it behaves
as the paper's image did is decided by the parity check in
[`scripts/sat_parity_check.R`](../../scripts/sat_parity_check.R), not by
this record.

## Images

| Image | Tag | Image ID | Built (UTC) | Seconds | Least host memory available |
| --- | --- | --- | --- | ---: | ---: |
| MinkowskiEngine base | `me-sm120:2026-12-08` | `sha256:746117837e344b8df93f39a9dcdc3e933190d938a3759dbaa21bb1d0b1f58f7b` | 11:36:23 to 11:47:53 | 690 | 38,844 MB (55,571 MB at start) |
| SegmentAnyTree | `sat-sm120:2026-12-08` | `sha256:e6b0b5fd5a23f089019f9a6425db39a02447345390295d6085554b8d860669c1` | 11:48:07 to 12:00:38 | 751 | 44,525 MB (48,235 MB at start) |

The memory column is the host's available memory, logged every 30 s during
each build; the build itself runs inside the Docker daemon, so its own peak
is not separable from the other jobs on the machine. The fall during the
MinkowskiEngine compile, about 16.7 GB, is an upper bound on what it used.
Of the SegmentAnyTree build's 751 s, 618 s went to compiling
torch-points-kernels.

## Inputs

| Input | Value |
| --- | --- |
| Base image | `pytorch/pytorch:2.7.0-cuda12.8-cudnn9-devel@sha256:e97058f7b9b583517643477cc9a0433e54594038efd85ec4abd7836233d626f3` |
| MinkowskiEngine | `https://github.com/CiSong10/MinkowskiEngine.git`, branch `cuda12-installation`, commit `829bf19859c650776f9466dd2b14b44a91eb1fa9` (committed 2025-08-07) |
| torch-points-kernels | `https://github.com/nicolas-chaulet/torch-points-kernels.git`, default branch, commit `512033cbf3f1091420a9a9c12ed45ca7bef477c1` (committed 2021-09-21) |
| SegmentAnyTree | `https://github.com/SmartForest-no/SegmentAnyTree.git`, commit `a3561ed8447bbb7938f059ba65a3e9c97d6e2ee9` (the pin in [`gpu/SegmentAnyTree.commit`](../SegmentAnyTree.commit), committed 2025-08-22) |
| Checkpoint | `model_file/PointGroup-PAPER.pt`, fetched from the upstream `main` branch at build time; SHA-256 `0b4d74b4644e37a16f59008ad0f5c62894fc4d2d906f3abd803bbfc5b5dd803a`, equal to the value in [`docs/model-provenance.json`](../../docs/model-provenance.json) |
| Python stack | torch 2.7.0+cu128, CUDA 12.8, MinkowskiEngine 0.5.4, torch-geometric 2.3.1; the full list is [`pip-freeze-2026-12-08.txt`](pip-freeze-2026-12-08.txt) |
| CUDA architectures | `6.0 6.1 6.2 7.0 7.2 7.5 8.0 8.6 8.9 9.0 12.0`, unchanged |

The three commits and the checkpoint's hash were read inside the built image
(from the clones' `.git` directories and with `sha256sum`), in containers run
as the calling user without network or GPU. The two clones that the build
files do not pin, MinkowskiEngine and torch-points-kernels, carry commits
older than the paper's image, so they are probably the commits that image
held; no record of that image's commits or packages survives to confirm it.

## Deviations from the paper's build

- The MinkowskiEngine compile is bounded to four parallel jobs
  (`ARG MAX_JOBS=4`, `ENV MAX_JOBS=${MAX_JOBS}`), so that it cannot exhaust
  the host's memory. This changes how many files compile at once, not what
  is compiled.
- The SegmentAnyTree image is made runnable as the calling user, as the two
  comparisons run their containers: the tree under `/opt/segment-any-tree`
  is made writable for all users (the drivers rewrite `conf/eval.yaml` and
  patch three sources there, and Hydra writes its outputs there), the
  upstream path `/home/nibio/mutable-outside-world` is created as a link to
  it, and numba's and matplotlib's caches are pointed at `/tmp`. No file of
  the release's code is changed by the build.
- Packages installed without a version in the build files took the versions
  current on 8 December 2026 (among them dask 2026.11.0, pyarrow 26.0.1,
  hdbscan 0.8.44, numba 0.68.1, scikit-learn 1.9.1 and scipy 1.17.1). The
  paper's image took the versions current when it was built.

The build files are those of commit `f22d1ad` on the comparison branch.
