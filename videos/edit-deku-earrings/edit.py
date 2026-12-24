"""Edit do Deku com "Earrings": estilo Confession Burst, emocional, efeito equilibrado, sem legenda. Uso:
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
CORES = ((255, 130, 40), (40, 190, 255)); LUZ = ((255, 120, 60), (255, 235, 200)); OURO = ((30, 40, 120), (130, 225, 255))
shots = [
  # confissao: trecho vazio da musica, rosto e silencio
  S(0, 150.55, .66, speed=(1.2, 1, 1.4), grade='triste', drift=.12, amt=0, float=.6, fx=[('paralaxe', dict(amt=.10)), PO]),
  S(b(-12), 22.15, .52, speed=(1.4, 1.1, 1.6), grade='triste', drift=.10, cut='mix', lead=.35, lock=True, amt=0, float=.6, fx=[PO]),
  S(b(-8), 158.4, .52, speed=(1.8, 1.8, 2.2), grade='noite', drift=.12, cut='mix', lead=.35, lock=True, amt=0, float=.6, fx=[BR, ('flare', dict(cor=(60, 120, 255), amt=.6))]),
  S(b(-4), 176.6, .60, speed=(1.5, 2.6, 2.6), grade='triste', drift=.14, cut='mix', lead=.3, lock=True, amt=0, float=.6, fx=[PO, ('smear', dict(dur=.10))],
    cards=[still(16.2, .62), still(24.2, .50), still(159.8, .5), still(172.6, .55), still(145.0, .50)], card_times=[B * i for i in (1.5, 2, 2.5, 3, 3.33)], card_pos=(.23, .46)),
  # explosao
  S(b(0), 47.5, .52, speed=(4, 1.8, 4), grade='anime', cut='flash', shake=12, split=14, pulses=[B], fx=[('clones', dict(cores=CORES, dist=.34)), VE]),
  S(b(2), 18.35, .44, speed=(2.5, 1.2, 3), grade='noite', cut='zoomout', drift=.12, fx=[('flare', dict(cor=(50, 130, 255), amt=.7)), BR]),
  S(b(4), 204.2, .62, speed=(6, 3.5, 6), grade='noite', cut='blot', pulses=[B], fx=[('subjectlock', dict(ang=30, base=.4)), ('chroma', dict())]),
  S(b(6), 46.0, .63, speed=(3, 1.5, 3), grade='noite', cut='flash', flash=.5, fx=[('duotone', dict(dur=.2, pares=(((60, 0, 30), (255, 150, 230)), None)))]),
  S(b(7), 77.4, .74, speed=(4, 3, 5), grade='noite', cut='zoomin', fx=[('smear', dict(dur=.10)), ('chroma', dict())]),
  S(b(8), 108.4, .60, speed=(3, 1.4, 3), grade='noite', cut='flash', flash=.8, pulses=[B], vaga=(.17, .40, 100), fx=[('contorno', dict(cor=VERDE))]),
  S(b(10), 274.2, .72, speed=(4, 2.4, 4), grade='anime', cut='cutout', lock=True, split=8, fx=[('duotone', dict(dur=.2, t0=B, pares=(OURO, None))), CI], **{'from': 'R'}),
  # respiro: a memoria limpa, desenho que ganha cor
  S(b(12), 143.0, .50, speed=(1.6, 1.3, 1.6), grade='branco', cut='streak', drift=.10, pulses=[2 * B], fx=[('ink', dict(dur=.8)), CI]),
  S(b(16), 219.95, .60, speed=(5, 2, 5), grade='anime', cut='flash', shake=10, fx=[('zoomblur', dict(amt=.12)), ('speedlines', dict(amt=.6, tau=.35)), ('chroma', dict())]),
  S(b(18), 41.0, .56, speed=(4, 3, 4), grade='anime', cut='lens', fx=[('lightning', dict(cor=VERDE, n=4))]),
  S(b(19), 251.0, .58, speed=(3, 2, 3), grade='noite', cut='flash', flash=.5, fx=[('duotone', dict(dur=.2, pares=(LUZ, None)))]),
  S(b(20), 63.95, .56, speed=(6, 3, 6), grade='noite', cut='whipL', shake=10, pulses=[B], fx=[('shockwave', dict(em=(B,), cx=.4, cy=.62)), ('flare', dict(cor=VERDE, amt=.7)), ('smear', dict())]),
  # lembrancas piscando
  S(b(22), 151.9, .66, grade='triste', cut='flash', flash=.6, speed=(2, 2, 2)),
  S(b(22.5), 51.6, .60, grade='noite', cut='hard', speed=(3, 3, 3), fx=[('duotone', dict(dur=.2, pares=(OURO,)))]),
  S(b(23), 160.2, .52, grade='noite', cut='hard', speed=(3, 3, 3)),
  S(b(23.5), 206.6, .62, grade='noite', cut='hard', speed=(4, 4, 4), fx=[('manga', dict())]),
  S(b(24), 278.3, .50, speed=(6, 4, 6), grade='noite', cut='flash', shake=22, split=20, pulses=[B], fx=[('impact', dict(dur=.125, cy=.4)), ('shockwave', dict(em=(0, B), cy=.42, amt=1.2)), ('chroma', dict(amt=.02))]),
  # calma
  S(b(26), 127.0, .60, speed=(6, 3, 4), grade='branco', cut='burn', pulses=[B], vaga=(.20, .24, 92), fx=[CI, ('leak', dict(amt=.3))]),
  S(b(28), 298.0, .62, speed=(2.5, 1.2, 1.8), grade='branco', cut='mix', lead=.12, drift=.10, vaga=(.155, .28, 88), fx=[('paralaxe', dict(amt=.04, borra=0)), CI]),
  S(b(32), 289.6, .56, speed=(2, 1.1, 1), grade='branco', cut='mix', lead=.3, lock=True, shrink=4.4 * B, drift=.08, fx=[CI, ('leak', dict(amt=.35))]),
]
END = b(38)
# marca: 2 takes sorteados entre os que tem espaco vazio ao lado dele
import random
for s in random.Random(23).sample([s for s in shots if 'vaga' in s], 2):
    x, y, z = s['vaga']; s['behind'] = [dict(txt='brunx', font=SER, size=z, x=x, y=y, stretch=3.1, t=.05, glow=5, atras=s['grade'] != 'branco' or s['t'] != 127.0, cor=(28, 26, 30) if s['grade'] == 'branco' else (255, 255, 255))]
def grao(im, t): return E.FX['grao'](im, dict(T=t), amt=.018)
if __name__ == '__main__':
    aud = WK + '/deku.wav'
    subprocess.check_call(['ffmpeg', '-v', 'error', '-y', '-ss', f'{M0:.4f}', '-t', f'{END:.4f}', '-i', MUS, '-map', '0:a', '-af',
        f'volume=-6.5dB,alimiter=limit=0.89:level=0,afade=t=in:d=0.05,afade=t=out:st={END - 1.1:.3f}:d=1.1', '-ar', '44100', aud])
    E.prepare(dict(shots=shots, end=END, cache=WK, model=WK + '/models/isnet-anime.onnx', sfps=12, layers=[grao], amplia=None if RAPIDO else WK + '/models/animevideov3.pth'))
    if A[3] == 'render': E.render(A[4], aud)
    else: E.sheet(np.arange(float(A[4]), float(A[5]), float(A[6])), A[7], 10, 190)
