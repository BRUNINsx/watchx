"""RASCUNHO, nao aprovado: serviu para validar os efeitos novos; estilo e trecho ainda dependem do usuario.
Edit do Deku com "Earrings" (estilo Overdrive Flow). Uso:
  python edit.py <clip.mp4> <musica.mp3> <workdir> render saida.mp4 [--rapido]
  python edit.py <clip.mp4> <musica.mp3> <workdir> sheet a b passo saida.jpg [--rapido]
--rapido pula a ampliacao do clipe. Clipe e musica nao vao para o git."""
import sys, os, math, subprocess
import numpy as np, cv2
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../.claude/skills/edits-fandom/scripts'))
import engine as E
A = [a for a in sys.argv[1:] if a != '--rapido']; RAPIDO = len(A) != len(sys.argv) - 1
SRC, MUS, WK = A[:3]; F = WK + '/fonts/'
SER = F + 'PlayfairDisplay.ttf'
B = 60 / 160.05; M0 = 109.50 - 16 * B; T0 = 16 * B            # meia batida; a musica entra em 103,5 s e o grave volta em T0
b = lambda n: T0 + n * B
VERDE, ROXO, FOGO, AZUL = (170, 255, 90), (255, 90, 190), (50, 140, 255), (255, 200, 90)
def S(start, t, cx, **k): return dict(src=SRC, start=start, t=t, cx=cx, cropw=k.pop('cropw', 660), **k)
def still(t, cx):
    im = E.decode(SRC, t, .05, (int(1036 * cx - 215) // 2 * 2, 430), 24)[0]; im = E.grade(cv2.resize(im, (300, 406), interpolation=cv2.INTER_AREA), 'anime')
    return cv2.copyMakeBorder(im, 11, 11, 11, 11, cv2.BORDER_CONSTANT, value=(242, 246, 246))
E.GRADES['anime'] = (1.14, .02, 1.12, (8, 2, 2), (0, 0, 0), .16, .22)
E.GRADES['noite'] = (1.24, .06, 1.16, (14, 6, 2), (0, 0, 0), .26, .34)
E.GRADES['triste'] = (1.12, .05, .62, (14, 6, 0), (6, 0, -8), .12, .40)
E.GRADES['branco'] = (1.12, .02, 1.12, (6, 0, 4), (-12, -4, 0), .02, .10)
PO = ('particulas', dict(n=60, cor=(200, 200, 190), sobe=.10, seed=5, tam=.8, amt=.6)); BR = ('particulas', dict(n=90, cor=FOGO, seed=2))
VE = ('particulas', dict(n=80, cor=VERDE, sobe=.6, seed=4, tam=.9)); CI = ('particulas', dict(n=70, cor=(60, 50, 45), sobe=-.3, seed=8))
def nome(x, y, size=104, **k): return [dict(txt='brunx', font=SER, size=size, x=x, y=y, stretch=3.1, t=.05, glow=5, **k)]
shots = [
  # intro, trecho vazio da musica: perda, chama, decisao
  S(0, 151.0, .66, speed=(1.2, 1, 1.5), grade='triste', drift=.10, amt=0, float=.6, fx=[('paralaxe', dict(amt=.10)), PO]),
  S(b(-12), 158.5, .52, speed=(1.8, 1.5, 2.2), grade='noite', drift=.12, cut='blot', float=.6, fx=[BR, ('flare', dict(cor=(60, 120, 255), amt=.7))]),
  S(b(-8), 175.8, .64, speed=(2, 2.4, 2), grade='triste', drift=.12, cut='mix', lead=.3, amt=0, float=.6, fx=[('subjectlock', dict(amt=.35, base=.8)), PO]),
  S(b(-4), 18.35, .44, speed=(1.2, 1, 2), grade='noite', drift=.22, cut='blot', float=.6, pulses=[2 * B, 3 * B], fx=[BR, ('chroma', dict(base=0)), ('flare', dict(cor=(50, 130, 255)))]),
  # drop
  S(b(0), 37.0, .60, speed=(6, 2.4, 5), grade='anime', cut='flash', flash=.8, shake=20, split=16, pulses=[B], fx=[('impact', dict(dur=.10)), ('lightning', dict(cor=VERDE, n=5)), ('shockwave', dict()), VE]),
  S(b(2), 219.9, .60, speed=(5, 2.2, 5), grade='anime', cut='lens', fx=[('subjectlock', dict(radial=True, base=.5)), ('speedlines', dict(amt=.7, tau=.3)), ('chroma', dict()), ('flare', dict(cor=AZUL))]),
  S(b(4), 63.9, .56, speed=(6, 3, 6), grade='noite', cut='whipL', shake=12, pulses=[B], fx=[('rays', dict(amt=.8, thr=190, cx=.38, cy=.62)), ('shockwave', dict(em=(0, B), cx=.4, cy=.62)), ('flare', dict(cor=VERDE)), ('smear', dict())]),
  S(b(6), 46.0, .63, speed=(4, 1.5, 4), grade='noite', cut='flash', flash=.5, split=10, fx=[('aura', dict(cor=ROXO)), ('duotone', dict(dur=.2, pares=(((60, 0, 30), (255, 150, 230)), None))), ('chroma', dict())]),
  S(b(7), 112.6, .56, speed=(4, 5, 5), grade='anime', cut='zoomout', fx=[('subjectlock', dict(radial=True, base=.7)), ('speedlines', dict(amt=.9))]),
  S(b(8), 108.3, .60, speed=(4, 1.6, 4), grade='noite', cut='cutout', lead=.24, pulses=[B], behind=nome(.20, .40), fx=[('contorno', dict(cor=VERDE)), VE, ('flare', dict(cor=AZUL, amt=.8))], **{'from': 'R'}),
  S(b(10), 189.0, .60, speed=(6, 3, 6), grade='noite', cut='streak', fx=[('aura', dict(cor=(255, 190, 70), amt=.8)), ('lightning', dict(cor=(255, 230, 120), n=3)), ('zoomblur', dict(amt=.12))]),
  S(b(12), 204.2, .62, speed=(6, 4, 6), grade='noite', cut='flip', shake=8, pulses=[B], fx=[('clones', dict(cores=((120, 220, 40), (255, 90, 170)), dist=.36)), ('speedlines', dict(amt=.5))]),
  S(b(14), 212.6, .54, speed=(5, 3, 5), grade='anime', cut='spin', fx=[('rastro', dict()), ('chroma', dict())]),
  S(b(15), 84.0, .64, speed=(6, 3, 6), grade='noite', cut='hard', fx=[('impact', dict(dur=.085, cor=(210, 255, 200))), ('flare', dict(cor=VERDE)), VE]),
  # respiro: desenho no papel que ganha cor, fotos empilhando
  S(b(16), 143.0, .50, speed=(1.6, 1.4, 1.6), grade='branco', cut='streak', drift=.09, pulses=[2 * B], fx=[('ink', dict(dur=.75)), CI],
    cards=[still(16.0, .62), still(159.6, .5), still(47.5, .48), still(172.6, .55), still(206.5, .58)], card_times=[B * i for i in (1.5, 2, 2.5, 3, 3.33)], card_pos=(.80, .62)),
  # segunda subida
  S(b(20), 226.0, .60, speed=(6, 3, 6), grade='noite', cut='blot', shake=12, pulses=[B], fx=[('lightning', dict(cor=VERDE, n=5)), ('rays', dict(amt=.7, thr=200, cx=.35, cy=.7)), ('shockwave', dict(em=(B,)))]),
  S(b(22), 100.5, .62, speed=(7, 4, 7), grade='noite', cut='whipR', fx=[('rays', dict(amt=.9, thr=180, cx=.8, cy=.4)), ('flare', dict(cor=AZUL))]),
  S(b(23), 118.0, .50, speed=(6, 4, 6), grade='anime', cut='lens', split=10, fx=[('impact', dict(dur=.085)), ('chroma', dict(amt=.02))]),
  S(b(24), 255.5, .62, speed=(8, 5, 8), grade='noite', cut='luma', pulses=[B], fx=[('aura', dict(cor=VERDE, amt=.7)), ('flare', dict(cor=VERDE)), ('smear', dict(dirc='L')), VE]),
  # rajada de quarto de batida
  S(b(26), 41.2, .56, speed=(5, 4, 5), grade='anime', cut='flash', flash=.5, fx=[('chroma', dict(amt=.03))]),
  S(b(26.5), 251.0, .58, speed=(4, 3, 4), grade='noite', cut='hard', fx=[('duotone', dict(dur=.2, pares=(((20, 30, 0), (170, 255, 120)), ((50, 0, 30), (255, 170, 230)))))]),
  S(b(27), 77.6, .72, speed=(4, 3, 4), grade='noite', cut='hard', fx=[('manga', dict())]),
  S(b(27.5), 243.2, .54, speed=(5, 5, 5), grade='anime', cut='hard', fx=[('glitch', dict(dur=.2)), ('smear', dict(dur=.1))]),
  # choque final
  S(b(28), 278.3, .50, speed=(6, 5, 6), grade='noite', cut='flash', shake=26, split=22, pulses=[B], fx=[('impact', dict(dur=.13, cx=.5, cy=.4)), ('rays', dict(amt=.9, thr=190, cy=.4)), ('shockwave', dict(em=(0, B), cy=.42, amt=1.4)), ('chroma', dict(amt=.02))]),
  S(b(30), 127.0, .60, speed=(7, 4, 5), grade='branco', cut='burn', pulses=[B], fx=[('contorno', dict(cor=VERDE, tau=.2, base=.1)), CI, ('manga', dict(de=B, ate=B + .13))]),
  S(b(32), 298.0, .64, speed=(3, 1.3, 2), grade='branco', cut='mix', lead=.10, drift=.10, behind=nome(.17, .30, 92, cor=(28, 26, 30)), fx=[('paralaxe', dict(amt=.04, borra=0)), CI, ('leak', dict(amt=.35))]),
  S(b(36), 289.6, .56, speed=(2.4, 1.2, 1), grade='branco', cut='blot', shrink=4.6 * B, drift=.08, fx=[CI, ('leak', dict(amt=.4))]),
]
END = b(42)
def grao(im, t): return E.FX['grao'](im, dict(T=t), amt=.018)
if __name__ == '__main__':
    aud = WK + '/deku.wav'
    subprocess.check_call(['ffmpeg', '-v', 'error', '-y', '-ss', f'{M0:.4f}', '-t', f'{END:.4f}', '-i', MUS, '-map', '0:a', '-af',
        f'volume=-6.5dB,alimiter=limit=0.89:level=0,afade=t=in:d=0.05,afade=t=out:st={END - 1.1:.3f}:d=1.1', '-ar', '44100', aud])
    E.prepare(dict(shots=shots, end=END, cache=WK, model=WK + '/models/isnet-anime.onnx', sfps=12, layers=[grao], amplia=None if RAPIDO else WK + '/models/animevideov3.pth'))
    if A[3] == 'render': E.render(A[4], aud)
    else: E.sheet(np.arange(float(A[4]), float(A[5]), float(A[6])), A[7], 10, 190)
