# CanopyRS box detectors for the CanopyRS imagery arm, built for the RTX 5090
# (compute capability 12.0). The plan is docs/canopyrs-arm-protocol.md,
# "Container plan"; the pins are docs/canopyrs-arm-sources.json. The base is
# pulled by the digest Docker Hub listed for pytorch/pytorch:
# 2.7.1-cuda12.8-cudnn9-devel on 7 December 2026: PyTorch 2.7.1, the version
# CanopyRS pins, built with CUDA 12.8, which the card needs.
FROM pytorch/pytorch@sha256:3d614dfd422b7e43647491cbf07d6acc516c032fc49c594a94afdebd52552fb9

ARG CANOPYRS_COMMIT=86cf19ef3b5d8103e0d9d1c7cb03e9419b0abdea
ARG DETREX_COMMIT=32774bb398f9ff3d65a36795ab41133c7d50166c
ARG DETECTRON2_COMMIT=70f454304e1a38378200459dd2dbca0f0f4a5ab4
ARG GEODATASET_COMMIT=423b649d65a64c898bfeeb937996e01050e739c8
ARG MAX_JOBS=4
ENV DEBIAN_FRONTEND=noninteractive PIP_NO_CACHE_DIR=1 PIP_DISABLE_PIP_VERSION_CHECK=1 \
    TORCH_CUDA_ARCH_LIST=12.0 FORCE_CUDA=1 MAX_JOBS=${MAX_JOBS} SAM2_BUILD_CUDA=0 \
    GIT_LFS_SKIP_SMUDGE=1 WANDB_MODE=disabled HF_HUB_OFFLINE=1

RUN apt-get update && apt-get install -y --no-install-recommends \
      git build-essential ninja-build libgl1 libglib2.0-0 && rm -rf /var/lib/apt/lists/*

# No GDAL Python bindings (amendment of 8 December 2026): conda-forge's
# gdal 3.6.2, which CanopyRS's installation guide (line 32) asks for, cannot be
# installed into this base image's environment, whose conda solver needs a
# newer ICU than that libgdal allows. No module of CanopyRS, geodataset, detrex
# or detectron2 imports osgeo; rasters and GeoPackages are read through the GDAL
# bundled in the rasterio and pyogrio wheels.

# Sources at the pinned commits, checked out and verified.
RUN git clone --quiet https://github.com/hugobaudchon/CanopyRS.git /opt/CanopyRS && \
    cd /opt/CanopyRS && git checkout --quiet "$CANOPYRS_COMMIT" && \
    git submodule update --init --recursive --quiet && \
    test "$(git rev-parse HEAD)" = "$CANOPYRS_COMMIT" && \
    test "$(git -C detrex rev-parse HEAD)" = "$DETREX_COMMIT" && \
    test "$(git -C detrex/detectron2 rev-parse HEAD)" = "$DETECTRON2_COMMIT" && \
    git clone --quiet https://github.com/hugobaudchon/geodataset.git /opt/geodataset && \
    git -C /opt/geodataset checkout --quiet "$GEODATASET_COMMIT" && \
    test "$(git -C /opt/geodataset rev-parse HEAD)" = "$GEODATASET_COMMIT"

# CanopyRS's requirements (pyproject.toml lines 15 to 41), all but GDAL (see
# above) and geodataset, which is installed from the clone above instead of
# from its tag.
RUN pip install "setuptools<=70.0.0" "datasets>=3.5.0" "faster-coco-eval>=1.6.5" \
      "geopandas==1.0.1" "hf_xet>=1.0.0" "numpy>=1.24.0,<2.0.0" "pandas>=2.2.0" \
      "psutil==5.9.3" "pycocotools>=2.0.7" "pytorch-metric-learning>=2.7.0" \
      "PyYAML>=6.0.1" "rasterio==1.3.7" "segment-anything-py==1.0.1" "sam2==0.4.1" \
      "shapely==2.0.1" "tensorboard==2.17.0" "tensorboardX==2.6.2.2" "torch==2.7.1" \
      "torchvision==0.22.1" "torchmetrics==1.3.0.post0" "tqdm>=4.65.0" \
      "transformers>=4.47.1" "wandb>=0.19" && \
    pip install /opt/geodataset && \
    cd /opt/CanopyRS && pip install --no-deps -e . && \
    pip install --no-build-isolation -e ./detrex/detectron2 -e ./detrex

# Version lock and build facts, copied out beside this file after the build.
RUN pip freeze > /opt/canopyrs_freeze.txt && conda list > /opt/canopyrs_conda.txt && \
    (pip check > /opt/canopyrs_pip_check.txt 2>&1 || true) && \
    (grep -rlE "from osgeo|import gdal" --include=*.py /opt/CanopyRS /opt/geodataset \
       > /opt/canopyrs_osgeo_imports.txt || true) && \
    python -c "import sys, torch, setuptools; print('python', sys.version.split()[0]); \
print('torch', torch.__version__, 'cuda', torch.version.cuda, 'arch', torch.cuda.get_arch_list()); \
print('setuptools', setuptools.__version__)" > /opt/canopyrs_build.txt && \
    git -C /opt/CanopyRS status --porcelain >> /opt/canopyrs_build.txt && \
    git -C /opt/geodataset status --porcelain >> /opt/canopyrs_build.txt

COPY run_canopyrs.py import_test.py scan_checkpoint.py load_check.py extract_model.py /opt/canopyrs-arm/
WORKDIR /opt/canopyrs-arm
CMD ["python", "/opt/canopyrs-arm/import_test.py"]
