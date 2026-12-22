#!/usr/bin/env python3
"""Beatrix pose cutouts (game/src/ui/character/beatrix-*.webp) from design/character/beatrix-sheet.png.

The sheet already carries an alpha channel (its grey backdrop is transparent): for each pose
crop -> region mask (isnet-anime, largest blob, slightly grown) x sheet alpha -> manual
erase/add shapes (neighbouring figure, neon ribbons, confetti) -> edge decontamination
(F = (C - (1-a)B)/a) -> waifu2x "cunet art noise1 2x" on colour and alpha -> trim -> PNG.
Then: cwebp -q 84 -alpha_q 85 -m 6 (or PIL quality=84, alpha_quality=85, method=6).

    python3 tools/character/beatrix_poses.py --out /tmp/bx \
        --isnet ~/.rembg/models/isnet-anime/isnet-anime.onnx \
        --waifu2x cunet_art_noise1_scale2x.onnx  [--poses ready,fever]

Models (CPU, onnxruntime): isnet-anime from rembg; waifu2x ONNX from
huggingface.co/deepghs/waifu2x_onnx (20250502/onnx_models/cunet/art/noise1_scale2x.onnx).
Needs numpy, scipy, pillow, onnxruntime.
"""
import argparse, json, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
import onnxruntime as ort

HERE = os.path.dirname(os.path.abspath(__file__))
SHEET = os.path.normpath(os.path.join(HERE, '..', '..', 'design', 'character', 'beatrix-sheet.png'))
ISNET_PATH = os.path.expanduser('~/.rembg/models/isnet-anime/isnet-anime.onnx')
W2X = None

# ---------------------------------------------------------------- isnet-anime (same pre/post as rembg)
_S = None
def session():
    global _S
    if _S is None:
        _S = ort.InferenceSession(ISNET_PATH, providers=['CPUExecutionProvider'])
    return _S

def isnet_mask(img):
    s = session()
    im = img.convert('RGB').resize((1024, 1024), Image.LANCZOS)
    a = np.array(im).astype(np.float64); a = a / np.max(a)
    mean = (0.485, 0.456, 0.406)
    t = np.zeros_like(a)
    for c in range(3): t[:, :, c] = (a[:, :, c] - mean[c]) / 1.0
    t = t.transpose(2, 0, 1)[None].astype(np.float32)
    out = s.run(None, {s.get_inputs()[0].name: t})[0][:, 0]
    out = (out - out.min()) / (out.max() - out.min())
    m = Image.fromarray((np.squeeze(out) * 255).astype('uint8'), 'L').resize(img.size, Image.LANCZOS)
    return m

# ---------------------------------------------------------------- pose pipeline
def up2(rgb):  # float HxWx3 0..1 -> 2H x 2W x 3
    h, w, _ = rgb.shape
    ph, pw = (-h) % 4, (-w) % 4
    x = np.pad(rgb, ((18, 18 + ph), (18, 18 + pw), (0, 0)), mode='edge')
    y = W2X.run(None, {'x': x.transpose(2, 0, 1)[None].astype(np.float32)})[0][0].transpose(1, 2, 0)
    return np.clip(y[: 2 * h, : 2 * w], 0, 1)

POSES = {
    # box in sheet px (l, t, r, b); erase: shapes in sheet px removed from the alpha
    'ready': dict(box=(20, 88, 372, 534), erase=[]),
    'fever': dict(box=(480, 70, 864, 536), erase=[
        # the centre (idle) figure's keytar head + hand cross FEVER's left boot: cut along its top edge
        ('poly', [(470, 527), (536, 509), (615, 476), (622, 476), (622, 545), (470, 545)]),
        ('ellipse', [(536, 313), (551.5, 335)]),  # neon ribbon ends left of the jacket tip
    ], add=[
        ('poly', [(546, 300), (568, 300), (568, 338), (546, 338)]),  # jacket tip (isnet trims it with the ribbon)
        # cassette + strap hanging from the shorts (isnet drops them next to the neon circle)
        ('poly', [(728, 328), (776, 328), (776, 372), (728, 372)]),
    ]),
    'miss': dict(box=(25, 640, 330, 1072), erase=[]),
    'victory': dict(box=(520, 585, 864, 1074), erase=[
        ('ellipse', [(615, 725), (625.5, 748)]),  # confetti glow beside the hair
    ]),
    'idle': dict(box=(270, 320, 585, 970), erase=[]),
}

def inpaint(rgb, known, hole, iters=200):
    w = known.astype(np.float32)
    R = rgb * w[..., None]
    for _ in range(iters):
        num = ndi.uniform_filter(R, (3, 3, 1)); den = ndi.uniform_filter(w, 3)
        fill = hole & (den > 1e-4) & (w < 0.5)
        if not fill.any():
            break
        R[fill] = num[fill] / den[fill, None]
        w = np.where(fill, 1.0, w).astype(np.float32)
    out = rgb.copy(); out[hole] = R[hole]
    return np.clip(out, 0, 1)

def process(name, cfg, debug=True):
    im = Image.open(SHEET).convert('RGBA')
    l, t, r, b = cfg['box']
    crop = im.crop((l, t, r, b))
    rgb = np.asarray(crop.convert('RGB')).astype(np.float32) / 255
    a = np.asarray(crop.getchannel('A')).astype(np.float32) / 255
    # neon effect lines drawn over the body: inpaint them (colour + alpha) from the surroundings
    for (x0, y0, x1, y1) in cfg.get('deneon', []):
        zone = np.zeros(a.shape, bool)
        zone[int(y0 - t):int(y1 - t), int(x0 - l):int(x1 - l)] = True
        mx, mn = rgb.max(axis=2), rgb.min(axis=2)
        sat = (mx - mn) / np.maximum(mx, 1e-3)
        a = a.copy()
        a[zone & (a < 0.85)] = 0  # glow halo over the background
        neon = zone & (a >= 0.85) & (((sat > 0.3) & (mx > 0.33)) | (mx > 0.8))
        neon = ndi.binary_dilation(neon, iterations=1) & zone & (a >= 0.85)
        known = ~neon & (a >= 0.85)
        rgb = inpaint(rgb, known, neon)
    # region: isnet blob (largest), dilated a little so hair tips / thin cables keep the sheet's own alpha
    m = np.asarray(isnet_mask(crop.convert('RGB'))).astype(np.float32) / 255
    blob = m > 0.35
    lab, n = ndi.label(blob)
    if n > 1:
        sizes = ndi.sum(blob, lab, range(1, n + 1))
        keep = 1 + int(np.argmax(sizes))
        blob = lab == keep
    region = ndi.binary_dilation(blob, iterations=cfg.get('grow', 4))
    region = ndi.binary_fill_holes(region)
    for shape in cfg.get('add', []):  # force-keep areas (sheet alpha still decides the edge)
        img = Image.new('L', crop.size, 0); d = ImageDraw.Draw(img)
        kind, pts = shape[0], [(x - l, y - t) for x, y in shape[1]]
        (d.polygon if kind == 'poly' else d.ellipse)(pts if kind == 'poly' else [pts[0], pts[1]], fill=255)
        region |= np.asarray(img) > 0
    reg = ndi.gaussian_filter(region.astype(np.float32), 0.8)
    alpha = a * np.clip(reg * 1.15, 0, 1)
    for shape in cfg.get('erase', []):
        img = Image.new('L', crop.size, 0); d = ImageDraw.Draw(img)
        kind, pts = shape[0], [(x - l, y - t) for x, y in shape[1]]
        (d.polygon if kind == 'poly' else d.ellipse)(pts if kind == 'poly' else [pts[0], pts[1]], fill=255)
        er = ndi.gaussian_filter((np.asarray(img) > 0).astype(np.float32), 0.7)
        alpha = alpha * (1 - er)
    # keep only the main connected body of the final alpha (drops leftover specks)
    solid = alpha > 0.08
    lab, n = ndi.label(solid)
    if n > 1:
        sizes = ndi.sum(solid, lab, range(1, n + 1))
        big = 1 + int(np.argmax(sizes))
        keep = lab == big
        for i, s in enumerate(sizes, start=1):  # small parts close to the body (cable ends, hair tips)
            if i != big and s >= cfg.get('minpart', 40):
                comp = lab == i
                if (ndi.binary_dilation(keep, iterations=3) & comp).any():
                    keep |= comp
        alpha = alpha * ndi.binary_dilation(keep, iterations=1)
    # decontaminate edges from the grey background: F = (C - (1-a) B) / a
    bgmask = a < 0.02
    B = rgb.copy()
    if bgmask.any():
        idx = ndi.distance_transform_edt(~bgmask, return_distances=False, return_indices=True)
        B = rgb[idx[0], idx[1]]
        B = ndi.gaussian_filter(B, (6, 6, 0))
    aa = np.clip(a, 1e-3, 1)[..., None]
    F = np.where(a[..., None] < 0.995, (rgb - (1 - aa) * B) / aa, rgb)
    F = np.clip(F, 0, 1)
    # colour under fully transparent pixels: extend the nearest opaque colour (clean upscale at the edge)
    solid = alpha > 0.5
    if solid.any():
        idx = ndi.distance_transform_edt(~solid, return_distances=False, return_indices=True)
        F = np.where((alpha > 0.5)[..., None], F, F[idx[0], idx[1]])
    F2 = up2(F)
    A2 = up2(np.repeat(alpha[..., None], 3, axis=2)).mean(axis=2)
    A2 = np.clip((A2 - 0.02) / 0.96, 0, 1)
    # trim
    ys, xs = np.where(A2 > 0.02)
    pad = 6
    y0, y1 = max(0, ys.min() - pad), min(A2.shape[0], ys.max() + pad + 1)
    x0, x1 = max(0, xs.min() - pad), min(A2.shape[1], xs.max() + pad + 1)
    out = np.dstack([F2, A2])[y0:y1, x0:x1]
    img = Image.fromarray((out * 255 + 0.5).astype(np.uint8), 'RGBA')
    info = dict(w=img.width, h=img.height, sheet_box=[l + x0 / 2, t + y0 / 2, l + x1 / 2, t + y1 / 2])
    return img, info

if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('--sheet', default=SHEET)
    ap.add_argument('--out', required=True)
    ap.add_argument('--isnet', default=ISNET_PATH)
    ap.add_argument('--waifu2x', required=True)
    ap.add_argument('--poses', default='ready,fever,miss,victory')
    o = ap.parse_args()
    SHEET, ISNET_PATH = o.sheet, os.path.expanduser(o.isnet)
    W2X = ort.InferenceSession(o.waifu2x, providers=['CPUExecutionProvider'])
    os.makedirs(o.out, exist_ok=True)
    meta = {}
    for n in o.poses.split(','):
        img, info = process(n, POSES[n])
        img.save(f'{o.out}/{n}.png')
        meta[n] = info
        print(n, info)
    json.dump(meta, open(f'{o.out}/meta.json', 'w'), indent=1)
