"""Teste dos estilos aprendidos (skill edits-fandom). Clips: Sintel (c) Blender Foundation, CC BY 3.0.
uso: python edit.py <filme.mkv> <pasta_de_trabalho> [sheet a b passo | render]"""
import sys, os, math, numpy as np, cv2
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE + '/../../.claude/skills/edits-fandom/scripts')
import engine as E
SRC, WK = sys.argv[1:3]; F = WK + '/fonts/'
B, T0 = .6, 4.8                       # 100 BPM, drop na batida 8
b = lambda n: T0 + n * B
CAP = F + 'BarlowCondensed-Medium.ttf'; SER = F + 'PlayfairDisplay.ttf'

def still(t, cx, w=300, h=390):
    im = E.decode(SRC, t, .05)[0]; H, W = im.shape[:2]; cw = int(H * w / h); x = int(np.clip(cx * W - cw / 2, 0, W - cw))
    im = E.grade(cv2.resize(im[:, x:x + cw], (w, h), interpolation=cv2.INTER_AREA), 'quente')
    return cv2.copyMakeBorder(im, 12, 12, 12, 12, 0, value=(240, 244, 246))

S = lambda start, t, cx, **k: dict(start=start, t=t, cx=cx, src=SRC, **k)
shots = [
  # intro: dialogo, camera quase parada
  S(0, 394.7, .52, speed=(1, 1, 1), grade='dialogo', drift=.07, cut='hard', amt=0),
  S(1.8, 139.62, .56, grade='dialogo', drift=.05, cut='mix', amt=0),
  S(3.0, 142.35, .60, grade='dialogo', drift=.13, cut='mix', amt=0),
  # drop: 1 corte por batida
  S(b(0), 559.72, .36, speed=(1.6, .7, 1.6), grade='quente', cut='flash', shake=16, split=14),
  S(b(1), 347.3, .53, speed=(1.5, .6, 1.5), grade='quente', cut='lens', drift=.08),
  S(b(2), 321.32, .52, speed=(1.9, .8, 1.9), grade='quente', cut='zoomout', shake=10),
  S(b(3), 317.92, .53, speed=(1.2, .8, 1.6), grade='quente', cut='cutout', **{'from': 'D'}),
  S(b(4), 215.7, .52, speed=(1.4, .55, 1.4), grade='quente', cut='flash', pulses=[B], drift=.10,
    cards=[still(274.0, .5), still(316.5, .30), still(276.6, .60), still(324.4, .22), still(307.7, .43)],
    card_times=[.3, .6, .75, .9, 1.05], card_pos=(.24, .37)),
  S(b(6), 273.6, .52, speed=(1.8, .7, 1.8), grade='papel', cut='whipL'),
  S(b(7), 381.75, .47, speed=(1.8, .8, 2), grade='neutro', cut='whipL', pan=.12),
  S(b(8), 396.95, .52, speed=(1.6, .6, 1.4), grade='frio', cut='burn'),
  S(b(9), 568.74, .50, speed=(1.6, .7, 1.6), grade='frio', cut='luma', split=8, lock=True),
  S(b(10), 590.75, .47, speed=(1.8, .7, 1.8), grade='frio', cut='zoomin', shake=20, split=16, flash=.5),
  S(b(11), 607.2, .52, speed=(1.8, .6, 1.4), grade='frio', cut='cutout', **{'from': 'R'}),
  S(b(12), 610.45, .45, speed=(1, .6, 1), grade='escuro', cut='zoomin', zoom=1.15),
  S(b(12.5), 612.0, .66, speed=(1, .6, 1), grade='escuro', cut='hard'),
  S(b(13), 215.4, .52, speed=(1, 1, 1), grade='quente', cut='flash', flash=.6),
  S(b(13.25), 324.2, .30, speed=(1, 1, 1), grade='quente', cut='hard'),
  S(b(13.5), 276.6, .62, speed=(1, 1, 1), grade='papel', cut='hard'),
  S(b(13.75), 610.6, .42, speed=(1, 1, 1), grade='escuro', cut='hard', zoom=1.7, cy=.42, strobe=.15),
  S(b(14), 620.1, .45, speed=(1.2, .55, 1.2), grade='escuro', cut='flash', drift=.10, pulses=[B],
    behind=[dict(txt='SCALES', font=SER, size=88, x=.165, y=.42, stretch=3.9, t=.08, glow=6)]),
  S(b(16), 632.2, .53, speed=(1.4, .6, 1.4), grade='escuro', cut='lens'),
  S(b(17), 661.2, .52, speed=(1.4, .6, 1.2), grade='frio', cut='spin'),
  S(b(18), 698.2, .72, speed=(1.2, .8, .8), grade='papel', cut='burn', shrink=.75, drift=.03),
]
END = b(20) + .6
cap = lambda words, times, end: dict(words=words, times=times, end=end, font=CAP, size=70)
caps = [cap(['estou', 'procurando', 'alguém...'], [.25, .55, .95], 1.72), cap(['uma', 'alma', 'irmã?'], [2.0, 2.22, 2.5], 2.95),
        cap(['um', 'dragão.'], [3.92, 4.2], 4.78)]

def credito(im, t):                    # sem logo nem assinatura: so o credito exigido pela licenca, discreto
    a = np.clip((t - b(18.3)) / .3, 0, 1) * np.clip((END - t) / .25, 0, 1)
    if a <= 0: return im
    m, col = E.text_img('imagens: Sintel © Blender Foundation, CC BY 3.0', CAP, 26, (150, 150, 150))
    return E.paste(im.copy(), m, col, 540, 1035, a)

E.prepare(dict(shots=shots, end=END, captions=caps, layers=[credito], cache=WK, model=WK + '/models/isnet-general.onnx'))
m = sys.argv[3]
if m == 'sheet':
    a, z, st = map(float, sys.argv[4:7]); E.sheet(np.arange(a, z, st), sys.argv[7], cols=10, w=190)
else:
    E.render(sys.argv[4], WK + '/musica.wav' if os.path.exists(WK + '/musica.wav') else None)
