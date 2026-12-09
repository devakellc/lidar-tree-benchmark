# MA-TreeSeg pilot runtime for the RTX 5090 (compute capability 12.0): a thin
# layer on the ForestFormer3D image, which already carries Python 3.11,
# torch 2.7.0+cu128, torchvision 0.22.0, spconv-cu128 2.4.1 with cumm-cu128
# 0.9.1 and numpy 1.26.4 (see ../forestformer3d-sm120). build.sh checks the
# base image's ID before building. The release's code, its checkpoint and the
# Segment Anything checkpoint are mounted read-only at run time, never baked in.
FROM ff3d-sm120:2026-06-09

COPY requirements.lock /tmp/matreeseg-requirements.lock
RUN pip install --no-cache-dir --no-deps --only-binary=:all: --require-hashes \
      -r /tmp/matreeseg-requirements.lock && \
    rm /tmp/matreeseg-requirements.lock && \
    python -c "import importlib.util as u; assert u.find_spec('sam3') is None, 'a sam3 module would make the trunk-base module take its HDBSCAN stub'"

# Every torch.load is the restricted weights-only load, whatever a caller
# passes; nothing writes bytecode; matplotlib and HOME point to a writable,
# throwaway place for the non-root user the runner is started as.
ENV TORCH_FORCE_WEIGHTS_ONLY_LOAD=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    MPLCONFIGDIR=/tmp/matplotlib \
    HOME=/tmp
WORKDIR /tmp
CMD ["bash"]
