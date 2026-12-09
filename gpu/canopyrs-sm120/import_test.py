#!/usr/bin/env python
"""CPU-only import test of the CanopyRS image (not a detector run).

Imports the pipeline, checks that detectron2's and detrex's compiled operators
load and carry kernels for compute capability 12.0, parses both upstream
presets, and builds both DINO models on the CPU from their configurations.
No checkpoint is read, no weights are loaded and nothing is inferred, so this
does not count as a detector run and does not freeze the protocol
(docs/canopyrs-arm-protocol.md). Run without a GPU:

    docker run --rm --network none --memory=16g --memory-swap=16g IMAGE \
        python /opt/canopyrs-arm/import_test.py [/out/import_test.json [/crops/<crop>.tif]]
"""
import glob
import json
import os
import subprocess
import sys

PRESETS = {'multi': 'preset_det_multi_NQOS_dino_swinL.yaml',
           'selvabox': 'preset_det_single_S_dino_r50.yaml'}


def sm_list(so):
    """CUDA architectures compiled into a shared object (cuobjdump)."""
    out = subprocess.run(['cuobjdump', '--list-elf', so], capture_output=True, text=True)
    return sorted({p.split('.')[-2] for p in out.stdout.split() if p.endswith('.cubin')})


def main(argv):
    report = {'kind': 'CPU-only import test; not a detector run'}
    import torch
    report['torch'] = torch.__version__
    report['torch_cuda'] = torch.version.cuda
    report['torch_arch_list'] = torch.cuda.get_arch_list()
    report['cuda_available'] = torch.cuda.is_available()
    report['tf32'] = {'cudnn': torch.backends.cudnn.allow_tf32,
                      'matmul': torch.backends.cuda.matmul.allow_tf32}

    import detectron2
    from detectron2 import _C as d2c
    import detrex
    from detrex import _C as drc
    report['detectron2_ops'] = {'file': d2c.__file__, 'sm': sm_list(d2c.__file__),
                                'nms_rotated': hasattr(torch.ops.detectron2, 'nms_rotated')}
    report['detrex_ops'] = {'file': drc.__file__, 'sm': sm_list(drc.__file__),
                            'ms_deform_attn_forward': hasattr(drc, 'ms_deform_attn_forward')}

    from canopyrs.engine.pipeline import Pipeline  # noqa: F401  (imports every model module)
    from canopyrs.engine.config_parsers import DetectorConfig, PipelineConfig
    from canopyrs.engine.config_parsers.base import get_config_path
    from canopyrs.engine.models.detector.train_detectron2.train_detrex import get_base_detrex_model_cfg
    from detectron2.config import instantiate

    report['models'] = {}
    for name, preset in PRESETS.items():
        pc = PipelineConfig.from_yaml(get_config_path(preset))
        comps = {k: v for k, v in pc.components_configs}
        det = comps['detector']
        cfg = get_base_detrex_model_cfg(DetectorConfig(**det.model_dump()))
        cfg.model.device = 'cpu'          # import test only: no GPU, no weights
        model = instantiate(cfg.model)
        model.eval()
        report['models'][name] = {
            'preset': preset, 'tilerizer': comps['tilerizer'].model_dump(),
            'aggregator': comps['aggregator'].model_dump(),
            'architecture': det.architecture, 'checkpoint_path_in_config': det.checkpoint_path,
            'class': type(model).__name__,
            'parameters': int(sum(p.numel() for p in model.parameters())),
            'select_box_nums_for_evaluation': getattr(model, 'select_box_nums_for_evaluation', None),
            'num_queries': getattr(model, 'num_queries', None)}
        del model

    # GeoPackage round trip through geopandas (the pipeline's output format), to
    # catch an incompatibility with the installed pandas.
    import tempfile
    import geopandas as gpd
    import pandas as pd
    import rasterio
    from shapely.geometry import box
    with tempfile.TemporaryDirectory() as tmp:
        g = gpd.GeoDataFrame({'aggregator_score': [0.9, 0.4]},
                             geometry=[box(0, 0, 1, 1), box(1, 1, 3, 2)], crs='EPSG:32611')
        g.to_file(f'{tmp}/t.gpkg', driver='GPKG')
        back = gpd.read_file(f'{tmp}/t.gpkg')
        report['geopackage_round_trip'] = bool(back.geometry.equals(g.geometry)
                                               and list(back['aggregator_score']) == [0.9, 0.4])
    report['versions'] = {'pandas': pd.__version__, 'geopandas': gpd.__version__,
                          'rasterio': rasterio.__version__, 'rasterio_gdal': rasterio.__gdal_version__}
    # Optional: the pixel hash of a crop read through this container's rasterio,
    # to compare with the host's reader (environment amendment on GDAL).
    if len(argv) > 1:
        import hashlib
        with rasterio.open(argv[1]) as src:
            arr = src.read()
        report['crop_pixels'] = {'file': argv[1], 'shape': list(arr.shape), 'dtype': str(arr.dtype),
                                 'sha256': hashlib.sha256(arr.tobytes(order='C')).hexdigest()}

    report['ok'] = (all(any('120' in a for a in s)
                        for s in (report['detectron2_ops']['sm'], report['detrex_ops']['sm']))
                    and report['detrex_ops']['ms_deform_attn_forward']
                    and report['detectron2_ops']['nms_rotated']
                    and report['geopackage_round_trip'])
    text = json.dumps(report, indent=1, default=str)
    if argv:
        with open(argv[0], 'w', encoding='utf-8') as f:
            f.write(text + '\n')
    print(text)
    print('IMPORT TEST', 'PASS' if report['ok'] else 'FAIL')
    return 0 if report['ok'] else 1


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
