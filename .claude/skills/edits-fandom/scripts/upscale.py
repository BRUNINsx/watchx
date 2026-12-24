"""Amplia clipe de anime de baixa resolucao (Real-ESRGAN animevideov3, CPU). quadros BGR uint8 -> BGR uint8.
Peso: github xinntao/Real-ESRGAN, release v0.2.5.0, realesr-animevideov3.pth. Precisa de torch (versao cpu)."""
import numpy as np, cv2

def _net(peso):
    import torch, torch.nn as nn
    L = [nn.Conv2d(3, 64, 3, 1, 1), nn.PReLU(64)]
    for _ in range(16): L += [nn.Conv2d(64, 64, 3, 1, 1), nn.PReLU(64)]
    L += [nn.Conv2d(64, 48, 3, 1, 1)]; b = nn.ModuleList(L); d = torch.load(peso, map_location='cpu', weights_only=True); d = d.get('params', d)
    b.load_state_dict({k.removeprefix('body.'): v for k, v in d.items()}); return b.eval()

_n = None
def lote(a):
    global _n
    import torch
    peso, fr, h = a; torch.set_num_threads(1); r = []
    if _n is None: _n = _net(peso)
    with torch.inference_mode():
        for f in fr:
            x = torch.from_numpy(f[..., ::-1].copy()).permute(2, 0, 1)[None].float() / 255; y = x
            for l in _n: y = l(y)
            y = torch.nn.functional.pixel_shuffle(y, 4) + torch.nn.functional.interpolate(x, scale_factor=4, mode='nearest')
            o = (y[0].clamp(0, 1).permute(1, 2, 0).numpy()[..., ::-1] * 255).astype(np.uint8)
            r.append(cv2.resize(o, (int(round(f.shape[1] * h / f.shape[0])) // 2 * 2, h), interpolation=cv2.INTER_AREA))
    return r
