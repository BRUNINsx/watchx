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
EMB = ('particulas', dict(n=90, seed=2)); PO = ('particulas', dict(n=60, cor=(190, 190, 180), sobe=.10, seed=5, tam=.8, amt=.6))
NEVE = ('particulas', dict(n=110, cor=(235, 230, 225), sobe=-.55, seed=9, tam=1.1, amt=.8)); FRIO = (255, 170, 60)
def nome(size, x, y, **k): return [dict(txt='brunx', font=SER, size=size, x=x, y=y, stretch=k.pop('stretch', 3.3), t=.06, glow=6, **k)]
shots = [
  # intro: dialogo. barras de cinema que abrem no drop
  S(0, 394.7, .52, grade='dialogo', drift=.08, amt=0, float=.5, fx=[NEVE]),
  S(1.8, 139.62, .56, grade='dialogo', drift=.06, cut='mix', amt=0, float=.5, fx=[EMB]),
  S(3.0, 142.35, .60, grade='dialogo', drift=.16, cut='mix', amt=0, float=.5, fx=[EMB]),
  # drop
  S(b(0), 559.72, .36, speed=(1.6, .7, 1.6), grade='quente', cut='flash', shake=14, split=14, fx=[('rays', dict(amt=.6, thr=190)), EMB]),
  S(b(1), 347.3, .53, speed=(1.5, .6, 1.5), grade='quente', cut='lens', drift=.06, fx=[('paralaxe', dict(amt=.14)), ('contorno', dict(cor=(40, 120, 255))), EMB]),
  S(b(2), 321.32, .52, speed=(1.8, .8, 1.8), grade='quente', cut='zoomout', shake=8, fx=[('zoomblur', dict(amt=.16)), ('rays', dict(amt=.7, cy=.1, thr=200))]),
  S(b(3), 317.92, .53, speed=(1.2, .8, 1.5), grade='quente', cut='cutout', fx=[('clones', dict()), ('leak', dict(amt=.5))], **{'from': 'D'}),
  S(b(4), 215.7, .52, speed=(1.3, .6, 1.3), grade='quente', cut='flash', pulses=[B], drift=.08, fx=[('leak', dict(amt=.75)), PO],
    cards=[still(274.0, .5), still(316.5, .30), still(276.6, .60), still(324.4, .22), still(307.7, .43)],
    card_times=[.3, .6, .75, .9, 1.05], card_pos=(.24, .37)),
  S(b(6), 273.6, .52, speed=(1.7, .7, 1.7), grade='papel', cut='whipL', fx=[('manga', dict(de=.17, ate=.44)), ('negativo', dict(t0=.135)), ('leak', dict(amt=.4))]),
  S(b(7), 381.6, .40, speed=(1.7, .8, 1.8), grade='papel', cut='hard', amt=0, fx=[('tiras', dict()), ('rays', dict(amt=.5, cy=0, thr=170))]),
  S(b(8), 396.95, .52, speed=(1.6, .6, 1.4), grade='frio', cut='burn', fx=[('contorno', dict(cor=FRIO)), NEVE]),
  S(b(9), 568.74, .50, speed=(1.6, .7, 1.6), grade='frio', cut='luma', split=8, lock=True, fx=[('zoomblur', dict(amt=.1)), ('rays', dict(amt=1., cx=.7, cy=.2, thr=130))]),
  S(b(10), 590.75, .47, speed=(1.6, .7, 1.6), grade='frio', cut='zoomin', shake=18, split=16, fx=[('rays', dict(amt=1.1, thr=110)), ('glitch', dict(dur=.13)), ('negativo', dict(q=.05))]),
  S(b(11), 607.2, .52, speed=(1.6, .6, 1.4), grade='frio', cut='cutout', fx=[('clones', dict(cores=((255, 90, 20), (60, 60, 255)), dist=.30)), PO], **{'from': 'R'}),
  S(b(12), 610.45, .45, speed=(1, .6, 1), grade='escuro', cut='zoomin', zoom=1.15, fx=[('rays', dict(amt=1., cx=.2, cy=.2, thr=90)), PO]),
  S(b(12.5), 612.0, .66, speed=(1, .6, 1), grade='escuro', cut='hard', fx=[('contorno', dict(cor=(70, 60, 255))), ('glitch', dict(dur=.07))]),
  S(b(13), 215.4, .52, grade='quente', cut='flash', flash=.6, fx=[('leak', dict(amt=.6))]),
  S(b(13.25), 324.2, .30, grade='quente', cut='hard', fx=[('negativo', dict(q=.034))]),
  S(b(13.5), 276.6, .62, grade='papel', cut='hard', fx=[('manga', dict())]),
  S(b(13.75), 610.6, .42, grade='escuro', cut='hard', zoom=1.7, cy=.42, fx=[('glitch', dict(dur=.2, forca=1.4))]),
  S(b(14), 620.1, .45, speed=(1.1, .55, 1.2), grade='escuro', cut='flash', drift=.08, pulses=[B], behind=nome(98, .155, .42),
    fx=[('paralaxe', dict(amt=.10, borra=1.5)), ('contorno', dict(cor=(90, 80, 255), base=.35)), PO]),
  S(b(16), 632.2, .53, speed=(1.4, .6, 1.4), grade='escuro', cut='lens', fx=[EMB, ('zoomblur', dict(amt=.12))]),
  S(b(17), 661.2, .52, speed=(1.4, .6, 1.2), grade='frio', cut='spin', fx=[('contorno', dict(cor=FRIO)), NEVE]),
  S(b(18), 698.2, .72, speed=(1.2, .8, .8), grade='papel', cut='burn', shrink=.75, drift=.03, fx=[('leak', dict(amt=.45)), PO]),
]
END = b(20) + .6
cap = lambda words, times, end: dict(words=words, times=times, end=end, font=F + 'BarlowCondensed-SemiBoldItalic.ttf', size=66, y=.83)
caps = [cap(["i'm", 'searching', 'for', 'someone...'], [.25, .45, .85, 1.0], 1.72), cap(['a', 'kindred', 'spirit?'], [2.0, 2.15, 2.5], 2.95),
        cap(['a', 'dragon.'], [3.92, 4.12], 4.78)]

def barras(im, t):                     # cinemascope na intro; abre com o impacto
    h = int(118 * (1 if t < T0 else math.exp(-(t - T0) / .06)))
    if h > 1: im = im.copy(); im[:h] = 0; im[-h:] = 0
    return im
def grao(im, t): return E.FX['grao'](im, dict(T=t), amt=.028)
def credito(im, t):                    # so o credito exigido pela licenca, discreto
    a = np.clip((t - b(18.3)) / .3, 0, 1) * np.clip((END - t) / .25, 0, 1)
    if a <= 0: return im
    m, col = E.text_img('footage: Sintel © Blender Foundation, CC BY 3.0', CAP, 24, (150, 150, 150))
    return E.paste(im.copy(), m, col, 540, 24, a)

E.prepare(dict(shots=shots, end=END, captions=caps, layers=[grao, barras, credito], marca='brunx', marca_fonte=SER, cache=WK, model=WK + '/models/isnet-general.onnx'))
m = sys.argv[3]
if m == 'sheet':
    a, z, st = map(float, sys.argv[4:7]); E.sheet(np.arange(a, z, st), sys.argv[7], cols=10, w=190)
else:
    E.render(sys.argv[4], WK + '/musica.wav' if os.path.exists(WK + '/musica.wav') else None)
