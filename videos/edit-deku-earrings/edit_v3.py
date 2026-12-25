"""Edit do Deku com "Earrings", V3: One-Breath Flow com Smooth Transition, introducao em fade e letra em amarelo. Uso:
  python edit_v3.py <clip.mp4> <musica.mp3> <workdir> <letra.json> render saida.mp4 [--rapido]
  python edit_v3.py <clip.mp4> <musica.mp3> <workdir> <letra.json> sheet a b passo saida.jpg [--rapido]
letra.json: lista de grupos [[palavra, segundo na musica], ...]. Clipe, musica e letra nao vao para o git."""
import sys, os, math, json, subprocess
import numpy as np, cv2
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../.claude/skills/edits-fandom/scripts'))
import engine as E
A = [a for a in sys.argv[1:] if a != '--rapido']; RAPIDO = len(A) != len(sys.argv) - 1
SRC, MUS, WK, LETRA = A[:4]; F = WK + '/fonts/'; SER = F + 'PlayfairDisplay.ttf'; PESO = WK + '/models/animevideov3.pth'
B = 60 / 160.05; VOZ = 73.137; T0 = 14 * B; M0 = VOZ - T0       # a voz entra em 1:13,1; a introducao sao as 14 meias batidas antes
END = T0 + 62 * B + 1.6                                          # a musica quase para em 1:36,4
OFF = .12                                                        # o meio da transicao cai na batida
def S(n, t, cx, **k): return dict(src=SRC, start=max(0, T0 + n * B + (OFF if n > -14 else 0)), t=t, cx=cx, cropw=660, amt=0, **{**dict(speed=(1.7, 1.15, 1.7), drift=.05, float=.55, grade='limpo'), **k})
def still(t, cx):
    im = E.decode(SRC, t, .05, (int(np.clip(1036 * cx - 240, 0, 556)) // 2 * 2, 480), 30)[:1]
    if not RAPIDO: import upscale; im = upscale.lote((PESO, im, 1080))
    return cv2.copyMakeBorder(cv2.resize(E.grade(im[0], 'limpo'), (520, 630), interpolation=cv2.INTER_AREA), 9, 9, 9, 9, cv2.BORDER_CONSTANT, value=(22, 20, 20))
E.P = dict(nitidez=.10)
E.GRADES['limpo'] = (1.10, .01, 1.06, (8, 3, 0), (0, 0, 0), .07, .22)
E.GRADES['triste'] = (1.08, .02, .72, (12, 6, 0), (4, 0, -6), .06, .34)
E.GRADES['claro'] = (1.06, .01, 1.06, (6, 0, 4), (-14, -5, 0), .0, .10)
PO = ('particulas', dict(n=34, cor=(200, 200, 190), sobe=.06, seed=5, tam=.8, amt=.45)); BR = ('particulas', dict(n=50, cor=(50, 140, 255), seed=2, amt=.8))
VE = ('particulas', dict(n=40, cor=(170, 255, 90), sobe=.25, seed=4, tam=.8, amt=.7)); CI = ('particulas', dict(n=34, cor=(90, 80, 70), sobe=-.12, seed=8, amt=.6)); LK = ('leak', dict(amt=.22))
D, I, O = {'cut': 'wipeD'}, {'cut': 'suaveI'}, {'cut': 'suaveO'}      # desliza so em 2 viradas; no resto, zoom suave e curto
shots = [
  # introducao: musica e imagem sobem juntas
  S(-14, 26.2, .53, grade='triste', speed=(1.2, .9, 1.2), drift=.10, fx=[PO]),
  S(-9, 179.6, .56, grade='triste', speed=(1, .8, 1.2), drift=.08, fx=[PO], **I),
  S(-4, 158.6, .50, speed=(1, 1, 1.2), drift=.08, fx=[BR], **I),
  # a voz entra
  S(0, 2.0, .62, drift=.11, fx=[PO], **D), S(4, 151.8, .53, **I), S(6, 23.3, .55, **O),
  S(8, 164.0, .34, fx=[PO], **O), S(12, 172.4, .48, **I), S(14, 18.85, .50, fx=[BR], **I),
  S(16, 189.4, .54, vaga=(.20, .30, 96), fx=[LK], **O), S(20, 198.8, .56, **I), S(22, 205.0, .60, **O),
  S(24, 48.0, .50, fx=[LK], **I), S(28, 41.45, .55, fx=[VE], **I), S(30, 112.4, .50, **O),
  S(32, 108.8, .60, drift=.12, vaga=(.17, .40, 100), fx=[VE], **O), S(36, 250.55, .67, speed=(1.3, 1, 1.3), **I), S(38, 102.0, .62, fx=[VE], **O),
  S(40, 176.4, .60, grade='triste', speed=(1, .9, 1.2), fx=[PO], cards=[still(t, x) for t, x in ((152.5, .55), (164.5, .28), (193, .60))], card_times=[-.02 + 2 * B * i * .5 + .12 for i in range(3)],
    card_pos=(.5, .43), cards_suaves=True, **I),
  S(44, 220.4, .52, fx=[VE], **I), S(46, 229.0, .68, fx=[VE], **O), S(48, 268.6, .64, drift=.12, **O), S(50, 118.6, .48, fx=[LK], **I),
  # calma
  S(52, 126.4, .60, grade='claro', speed=(1.6, 1, 1.2), vaga=(.20, .24, 92), fx=[CI], **D),
  S(56, 143.2, .51, grade='claro', speed=(1.4, .9, 1), drift=.07, fx=[CI], **I),
  S(59.5, 289.4, .56, grade='claro', speed=(1.3, .8, .8), drift=.09, fx=[CI], **O),
]
import random                                                    # marca: 2 takes sorteados entre os que tem espaco vazio ao lado dele
for s in random.Random(9).sample([s for s in shots if 'vaga' in s], 2):
    x, y, z = s['vaga']; s['behind'] = [dict(txt='brunx', font=SER, size=z, x=x, y=y, stretch=3.1, t=.20, glow=5, atras=False, cor=(28, 26, 30) if s['grade'] == 'claro' else (255, 255, 255))]
G = json.load(open(LETRA)); INI = [max(g[0][1] - M0, T0) for g in G]
caps = [dict(words=['[' + w if i == 0 else w for i, (w, _) in enumerate(g[:-1])] + [('[' if len(g) == 1 else '') + g[-1][0] + ']'], times=[max(t - M0, T0) for _, t in g],
             end=min(INI[k + 1] if k + 1 < len(G) else 1e9, g[-1][1] - M0 + 1.3), font='/usr/share/fonts/opentype/inter/Inter-SemiBold.otf', size=54, stretch=2.3, alto=68, folga=8, y=.885, firme=True, cor=(255, 221, 28)) for k, g in enumerate(G)]
def luz(im, t):
    """luz verde-azulada e violeta que cresce na parte da luta, e grao leve"""
    H, W = im.shape[:2]; k = .20 * float(np.clip((t - T0 - 14 * B) / (6 * B), 0, 1) * np.clip((T0 + 51 * B - t) / (3 * B), 0, 1))
    if k > .005:
        x, y = E.grid(W // 8, H // 8); a = .5 + .5 * np.sin(t * .8 + x / W * 8 * 2.4 + y / H * 8 * 1.6); c = a[..., None] * np.array((190, 150, 20), np.float32) + (1 - a[..., None]) * np.array((190, 30, 120), np.float32)
        im = E.FX['rays'].__globals__['screen'](im, cv2.resize((c * k).astype(np.uint8), (W, H)))
    n = GR[int(t * 24) % 8]; return cv2.subtract(cv2.add(im, n), cv2.flip(n, 1))
def legenda(im, t):                                              # por cima da luz: a caixa fica preta de verdade
    for c in caps: im = E.caption(im, c, t)
    return im
def fade(im, t):
    f = min(1, t / 2.2) * float(np.clip((END - t) / .55, 0, 1)); return E.mul(im, f) if f < 1 else im
_r = np.random.default_rng(3); GR = [cv2.merge([cv2.GaussianBlur(_r.normal(0, 5, (1080, 1080)).clip(0, 30).astype(np.uint8), (0, 0), .7)] * 3) for _ in range(8)]
def trilha(aud):
    from scipy.io import wavfile
    x = np.frombuffer(subprocess.run(['ffmpeg', '-v', 'quiet', '-ss', f'{M0:.4f}', '-t', f'{END:.4f}', '-i', MUS, '-map', '0:a', '-ac', '2', '-ar', '44100', '-f', 'f32le', '-'], capture_output=True).stdout, np.float32).reshape(-1, 2).astype(float) * .58
    t = np.arange(len(x)) / 44100; x = np.tanh(x * 1.05) * .92 * (np.clip(t / 2.2, 0, 1) * np.clip((29.60 - t) / .14, 0, 1))[:, None]; wavfile.write(aud, 44100, (x * 32767).astype(np.int16))

if __name__ == '__main__':
    aud = WK + '/deku3.wav'; trilha(aud)
    E.prepare(dict(shots=shots, end=END, cache=WK, model=WK + '/models/isnet-anime.onnx', sfps=30, nitidez=.10, layers=[luz, legenda, fade], amplia=None if RAPIDO else PESO))
    if A[4] == 'sheet': E.sheet(np.arange(float(A[5]), float(A[6]), float(A[7])), A[8], cols=10, w=190)
    else: E.render(A[5], aud, crf=14)
