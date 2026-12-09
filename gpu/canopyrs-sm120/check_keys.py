"""CPU-only: does upstream's loader put every re-saved weight into the model?
Builds each preset's model on the CPU as the import test does, loads the
weights file named in the configuration copy with upstream's checkpointer, and
compares the model's state with the file's tensors. No imagery, no GPU."""
import json, logging, sys
import torch
logging.basicConfig(level=logging.INFO, stream=sys.stdout)
from canopyrs.engine.pipeline import Pipeline  # noqa: F401
from canopyrs.engine.config_parsers import DetectorConfig, PipelineConfig
from canopyrs.engine.models.detector.train_detectron2.train_detrex import get_base_detrex_model_cfg
from detectron2.config import instantiate
from detrex.checkpoint import DetectionCheckpointer
out = {}
for name, preset in (('multi', '/configs/preset_det_multi_NQOS_dino_swinL.yaml'),
                     ('selvabox', '/configs/preset_det_single_S_dino_r50.yaml')):
    pc = PipelineConfig.from_yaml(preset)
    det = dict(pc.components_configs)['detector']
    cfg = get_base_detrex_model_cfg(DetectorConfig(**det.model_dump()))
    cfg.model.device = 'cpu'
    model = instantiate(cfg.model).eval()
    path = cfg.train.init_checkpoint
    DetectionCheckpointer(model).load(path)
    ck = torch.load(path, map_location='cpu', weights_only=True)['model']
    st = model.state_dict()
    unequal = [k for k in ck if k in st and (st[k].shape != ck[k].shape or not torch.equal(st[k].cpu(), ck[k]))]
    out[name] = {'weights': path, 'checkpoint_keys': len(ck), 'model_keys': len(st),
                 'in_checkpoint_not_model': sorted(set(ck) - set(st))[:20],
                 'in_model_not_checkpoint': sorted(set(st) - set(ck))[:20],
                 'n_in_model_not_checkpoint': len(set(st) - set(ck)),
                 'loaded_unequal': unequal[:20], 'n_loaded_unequal': len(unequal)}
    print(name, json.dumps(out[name]), flush=True)
json.dump(out, open('/out/keycheck.json', 'w'), indent=1)
