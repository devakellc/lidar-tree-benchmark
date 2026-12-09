#!/usr/bin/env python
"""Restricted load of the checkpoint file that upstream's loader will read.

Upstream unpickles checkpoints in full (torch.load with weights_only=False,
canopyrs/engine/models/detector/detectron2_infer.py lines 7 to 17). The arm
therefore never passes the published files to it: extract_model.py writes the
`model` weights alone into a new file. Before upstream reads that file, this
script loads it with PyTorch's restricted loader (weights_only=True), which
refuses any global outside its own safe list, and checks that it holds only a
`model` mapping of tensors (docs/canopyrs-arm-protocol.md, amendment of
8 December 2026 on the checkpoints).

    python load_check.py <model_only.pth> <report.json>

Exit 0 when the restricted load succeeds and the file holds only `model`
tensors; 2 when the load is refused; 1 when the content is not as expected.
"""
import collections
import hashlib
import json
import sys

import torch


def sha256(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for block in iter(lambda: f.read(1 << 20), b''):
            h.update(block)
    return h.hexdigest()


def main(argv):
    src, rep = argv
    report = {'file': src, 'sha256': sha256(src), 'loader': 'torch.load(weights_only=True)'}
    try:
        obj = torch.load(src, map_location='cpu', weights_only=True)
    except Exception as e:                      # the restricted loader refused something
        report['refused'] = f'{type(e).__name__}: {e}'
        json.dump(report, open(rep, 'w'), indent=1)
        print(json.dumps(report, indent=1))
        return 2
    keys = sorted(obj) if isinstance(obj, dict) else None
    model = obj.get('model') if isinstance(obj, dict) else None
    ok = keys == ['model'] and isinstance(model, dict) and all(torch.is_tensor(v) for v in model.values())
    report.update(top_level_keys=keys, model_tensors=len(model) if isinstance(model, dict) else None,
                  dtypes=dict(collections.Counter(str(v.dtype) for v in model.values()))
                  if isinstance(model, dict) else None, ok=ok)
    json.dump(report, open(rep, 'w'), indent=1)
    print(json.dumps(report, indent=1))
    print('LOAD CHECK', 'PASS' if ok else 'FAIL')
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
