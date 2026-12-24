"""Edit do Deku com "Earrings", V2: abertura no preto com frase, estilo Overdrive Flow, ~25 s. Uso:
  python edit_v2.py <clip.mp4> <musica.mp3> <workdir> render saida.mp4 [--rapido]
  python edit_v2.py <clip.mp4> <musica.mp3> <workdir> sheet a b passo saida.jpg [--rapido]
--rapido pula a ampliacao do clipe. Clipe e musica nao vao para o git."""
import sys, os, math, subprocess
import numpy as np, cv2
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../.claude/skills/edits-fandom/scripts'))
import engine as E
A = [a for a in sys.argv[1:] if a != '--rapido']; RAPIDO = len(A) != len(sys.argv) - 1
SRC, MUS, WK = A[:3]; F = WK + '/fonts/'
SER = F + 'PlayfairDisplay.ttf'
B = 60 / 160.05; M0 = 109.50 - 20 * B; T0 = 20 * B            # meia batida; a musica entra em 102 s e o grave volta em T0
b = lambda n: T0 + n * B
VERDE, ROXO, FOGO, AZUL = (170, 255, 90), (255, 90, 190), (50, 140, 255), (255, 200, 90)
def S(start, t, cx, **k): return dict(src=SRC, start=start, t=t, cx=cx, cropw=k.pop('cropw', 660), **k)
def still(t, cx):
    im = E.decode(SRC, t, .05, (int(1036 * cx - 215) // 2 * 2, 430), 24)[0]; im = E.grade(cv2.resize(im, (300, 406), interpolation=cv2.INTER_AREA), 'anime')
    return cv2.copyMakeBorder(im, 11, 11, 11, 11, cv2.BORDER_CONSTANT, value=(242, 246, 246))
E.GRADES['anime'] = (1.14, .02, 1.12, (8, 2, 2), (0, 0, 0), .16, .22)
E.GRADES['noite'] = (1.36, -.02, 1.08, (16, 8, 0), (2, 0, -4), .20, .44)
E.GRADES['triste'] = (1.12, .05, .62, (14, 6, 0), (6, 0, -8), .12, .40)
E.GRADES['branco'] = (1.12, .02, 1.12, (6, 0, 4), (-12, -4, 0), .02, .10)
PO = ('particulas', dict(n=60, cor=(200, 200, 190), sobe=.10, seed=5, tam=.8, amt=.6)); BR = ('particulas', dict(n=90, cor=FOGO, seed=2))
VE = ('particulas', dict(n=80, cor=VERDE, sobe=.6, seed=4, tam=.9)); CI = ('particulas', dict(n=70, cor=(60, 50, 45), sobe=-.3, seed=8))
CORES = ((255, 130, 40), (40, 190, 255)); LUZ = ((255, 120, 60), (255, 235, 200)); OURO = ((30, 40, 120), (130, 225, 255)); NOITE = ((46, 18, 4), (235, 255, 150))
h = lambda n: n * B                                          # meia batida contada do comeco
Z = {'from': 'Z'}; R_ = {'from': 'R'}
shots = [
  # abertura: preto + frase (camada `abertura`), depois o quadro abre em degraus na batida
  S(0, 158.4, .52, speed=(.5, .5, .5), grade='noite', amt=0, float=.4),
  S(h(12), 150.6, .52, speed=(1.6, 1.3, 1.6), grade='triste', drift=.16, cut='hard', amt=0, float=.6, pulses=[2 * B], fx=[('paralaxe', dict(amt=.10)), PO]),
  S(h(16), 18.35, .44, speed=(1.6, 1.4, 3), grade='noite', drift=.30, cut='blot', float=.8, pulses=[2 * B, 3 * B], fx=[BR, ('flare', dict(cor=(50, 130, 255), amt=.7)), ('chroma', dict(base=0, amt=.02))]),
  # drop
  S(b(0), 40.2, .56, speed=(6, 2.4, 6), grade='anime', cut='flash', flash=.8, shake=20, split=18, pulses=[B], fx=[('impact', dict(dur=.10)), ('lightning', dict(cor=VERDE, n=5)), ('shockwave', dict()), VE]),
  S(b(2), 112.5, .55, speed=(5, 4, 6), grade='anime', cut='cutout', lead=.2, lock=True, clareia=True, **{'from': 'D'}, fx=[('speedlines', dict(amt=.8)), ('chroma', dict())]),
  S(b(3), 268.6, .66, speed=(6, 4, 7), grade='noite', cut='dolly', fx=[('zoomblur', dict(amt=.08)), ('flare', dict(cor=AZUL))]),
  S(b(4), 220.0, .60, speed=(5, 2, 5), grade='anime', cut='vortex', shake=8, pulses=[B], fx=[('speedlines', dict(amt=.6, tau=.35)), ('chroma', dict(amt=.02)), VE]),
  S(b(6), 236.4, .60, speed=(6, 4, 6), grade='noite', cut='pushL', fx=[('aura', dict(cor=AZUL)), ('rastro', dict())]),
  S(b(7), 188.4, .60, speed=(6, 5, 7), grade='noite', cut='cutout', lead=.2, lock=True, fx=[('lightning', dict(cor=(255, 230, 120), n=4)), ('flare', dict(cor=AZUL))], **{'from': 'D'}),
  S(b(8), 108.4, .60, speed=(3.5, 1.4, 4), grade='noite', cut='pushR', pulses=[B], vaga=(.17, .40, 100), fx=[('contorno', dict(cor=VERDE)), VE]),
  S(b(10), 63.95, .56, speed=(6, 4, 7), grade='noite', cut='dolly', shake=12, fx=[('shockwave', dict(cx=.4, cy=.62)), ('flare', dict(cor=VERDE, amt=.8)), ('rays', dict(amt=.6, cx=.38, cy=.62, thr=200))]),
  S(b(11), 84.0, .64, speed=(6, 4, 7), grade='noite', cut='dolly', fx=[('impact', dict(dur=.084, cor=(210, 255, 200))), ('chroma', dict(amt=.02))]),
  # rajada 1
  S(b(12), 37.2, .60, speed=(5, 4, 5), grade='anime', cut='flash', flash=.6, split=10, fx=[('lightning', dict(cor=VERDE, n=4))]),
  S(b(12.5), 46.2, .63, speed=(4, 3, 4), grade='noite', cut='hard', fx=[('duotone', dict(dur=.1, pares=(NOITE,)))]),
  S(b(13), 205.0, .60, speed=(4, 3, 4), grade='noite', cut='hard', fx=[('manga', dict())]),
  S(b(13.5), 261.0, .62, speed=(5, 5, 5), grade='noite', cut='hard', fx=[('glitch', dict(dur=.12))]),
  S(b(14), 199.2, .56, clareia=True, speed=(5, 3, 5), grade='noite', cut='cutout', lead=.24, lock=True, shake=8, pulses=[B], fx=[('clones', dict(cores=CORES, dist=.36)), ('speedlines', dict(amt=.5))], **R_),
  S(b(16), 78.4, .70, speed=(5, 4, 6), grade='noite', cut='vortex', fx=[('zoomblur', dict(amt=.12)), ('flare', dict(cor=FOGO))]),
  S(b(17), 190.6, .60, speed=(6, 4, 6), grade='noite', cut='vortex', fx=[('aura', dict(cor=(255, 190, 70), amt=.8))]),
  # respiro
  S(b(18), 143.0, .50, speed=(1.8, 1.4, 1.8), grade='branco', cut='streak', drift=.12, pulses=[B, 2 * B, 3 * B], fx=[('ink', dict(dur=.36)), CI],
    cards=[still(16.2, .62), still(24.2, .50), still(159.8, .5), still(172.6, .55), still(206.6, .60)], card_times=[B * i for i in (1.5, 2, 2.5, 3, 3.33)], card_pos=(.82, .77)),
  # segunda subida
  S(b(22), 225.8, .64, speed=(6, 3, 6), grade='noite', cut='vortex', shake=14, split=14, pulses=[B], fx=[('impact', dict(dur=.084)), ('lightning', dict(cor=VERDE, n=3)), ('shockwave', dict(em=(0, B)))]),
  S(b(24), 100.6, .62, speed=(7, 5, 8), grade='noite', cut='dolly', fx=[('rays', dict(amt=.5, thr=200, cx=.8, cy=.4))]),
  S(b(25), 118.4, .50, speed=(6, 4, 7), grade='anime', cut='dolly', fx=[('speedlines', dict(amt=.7)), ('chroma', dict(amt=.02))]),
  S(b(26), 274.0, .75, zoom=1.35, cy=.45, speed=(5, 2, 5), grade='noite', cut='pushL', shake=10, pulses=[B], fx=[('aura', dict(cor=VERDE, amt=.7)), ('chroma', dict()), VE]),
  S(b(28), 30.6, .58, speed=(4, 3, 5), grade='anime', cut='cutout', lead=.24, lock=True, fx=[('clones', dict(cores=((120, 220, 40), (255, 90, 170)), dist=.30)), ('contorno', dict(cor=VERDE))], **Z),
  S(b(29), 251.0, .58, speed=(4, 3, 5), grade='noite', cut='vortex', fx=[('duotone', dict(dur=.14, pares=(LUZ, None))), ('chroma', dict())]),
  # rajada 2
  S(b(30), 150.6, .52, grade='noite', cut='flash', flash=.5, speed=(3, 3, 3), fx=[('duotone', dict(dur=.1, pares=(LUZ,)))]),
  S(b(30.5), 160.2, .52, grade='noite', cut='hard', speed=(3, 3, 3), fx=[BR]),
  S(b(31), 206.6, .62, grade='noite', cut='hard', speed=(4, 4, 4), fx=[('manga', dict())]),
  S(b(31.5), 272.4, .66, grade='noite', cut='hard', speed=(5, 5, 5), fx=[('glitch', dict(dur=.12, forca=1.2))]),
  S(b(32), 278.3, .50, speed=(6, 4, 6), grade='noite', cut='flash', shake=26, split=22, pulses=[B], fx=[('impact', dict(dur=.125, cy=.4)), ('rays', dict(amt=.6, thr=200, cy=.4)), ('shockwave', dict(em=(0, B), cy=.42, amt=1.3)), ('chroma', dict(amt=.02))]),
  S(b(34), 283.0, .70, speed=(6, 3, 5), grade='noite', cut='dolly', shake=8, fx=[('speedlines', dict(amt=.7, cx=.6)), ('chroma', dict(amt=.02))]),
  # calma
  S(b(35), 127.0, .60, speed=(7, 3, 4), grade='branco', cut='burn', pulses=[B], vaga=(.20, .24, 92), fx=[('contorno', dict(cor=VERDE, tau=.2, base=0)), CI, ('leak', dict(amt=.3))]),
  S(b(38), 298.0, .62, speed=(2.5, 1.2, 1.8), grade='branco', cut='mix', lead=.12, drift=.10, vaga=(.145, .28, 78), fx=[('paralaxe', dict(amt=.04, borra=0)), CI]),
  S(b(42), 289.6, .56, speed=(2, 1.1, 1), grade='branco', cut='mix', lead=.3, lock=True, shrink=2.6 * B, drift=.08, fx=[CI, ('leak', dict(amt=.35))]),
]
END = b(46)
# marca: 2 takes sorteados entre os que tem espaco vazio ao lado dele
import random
for s in random.Random(23).sample([s for s in shots if 'vaga' in s], 2):
    x, y, z = s['vaga']; s['behind'] = [dict(txt='brunx', font=SER, size=z, x=x, y=y, stretch=3.1, t=.05, glow=5, atras=s['t'] != 127.0, cor=(28, 26, 30) if s['grade'] == 'branco' else (255, 255, 255))]
FRASE = [('they', 1), ('said', 2), ('i', 4), ("couldn't", 5), ('be', 6.5), ('a', 7.5), ('hero.', 9)]
def abertura(im, t):
    """preto com a frase palavra a palavra; depois o quadro abre em degraus ate virar tela cheia no drop"""
    H, W = im.shape[:2]
    if t >= T0: return im
    if t < h(12):
        o = np.zeros_like(im); fim = float(np.clip((h(11.6) - t) / .12, 0, 1)); tam = 88
        linhas = [FRASE[:2], FRASE[2:6], FRASE[6:]]; ys = (.40, .50, .615)
        for li, y in zip(linhas, ys):
            gr = li[0][0] == 'hero.'; z = 128 if gr else tam; ims = [E.text_img(w, SER, z, (150, 255, 190) if gr else (238, 238, 238), glow=14 if gr else 3, stretch=1.25) for w, _ in li]
            pad = 24 + (14 if gr else 3) * 3; lar = [m.shape[1] - 2 * pad for m, _ in ims]; x = W / 2 - (sum((l + 24) * (1 - math.exp(-max(0, t - h(n)) / .06)) for l, (_, n) in zip(lar, li)) - 24) / 2      # a linha se recentra a cada palavra
            for (w, n), (m, col), l in zip(li, ims, lar):
                a = t - h(n)
                if a >= 0:
                    e = math.exp(-a / .07); q = 1 + (.55 if gr else .16) * e; mm = cv2.resize(m, None, fx=q, fy=q)
                    if e > .06: mm = cv2.GaussianBlur(mm, (0, 0), .1 + (16 if gr else 7) * e)
                    o = E.paste(o, mm, col, x + l / 2 + (3 * math.sin(t * 1.3) if not gr else 0), H * y + 22 * e, min(1, a / .06) * fim * (1 if gr or t < h(9) else .55))
                x += l + 24
        if h(9) <= t < h(11.6):                                # raios em volta da ultima palavra
            c = dict(t=t - h(9), T=t, s=dict(pulses=[B]), m=None, E=E); o = E.FX['lightning'](o, c, n=3, cor=VERDE, amt=.55, tau=.22, base=0)
        c = dict(t=t, T=t, s=dict(pulses=[]), m=None, E=E); return E.FX['particulas'](o, c, n=45, cor=(120, 130, 120), sobe=.08, seed=5, tam=.7, amt=.5)
    D = [(0, 0), (.44, .20), (.62, .34), (.82, .52), (1., .70)]; k = min(3, int((t - h(12)) / (2 * B))); a = (t - h(12)) - k * 2 * B; e = math.exp(-a / .06)
    w, z = (D[k + 1][i] * (1 - e) + D[k][i] * e for i in (0, 1)); mw, mh = int(W * w / 2), int(H * z / 2); o = np.zeros_like(im); fy = max(mh, int(H * .38)) if k < 2 else H // 2; fx = int(W * (.41, .45, .5, .5)[k]); fx = max(mw, min(W - mw, fx))      # a janela mostra os olhos
    o[H // 2 - mh:H // 2 + mh, W // 2 - mw:W // 2 + mw] = im[fy - mh:fy + mh, fx - mw:fx + mw]; return o

def trilha(aud):
    """musica abafada na abertura, batida de coracao, subida e um buraco seco antes do drop"""
    import musica as M
    from scipy.io import wavfile
    x = np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-ss', f'{M0:.4f}', '-t', f'{END:.4f}', '-i', MUS, '-map', '0:a', '-ac', '2', '-ar', '44100', '-f', 'f32le', '-'], capture_output=True).stdout, np.float32).reshape(-1, 2).T.astype(float) * .47
    n = x.shape[1]; t = np.arange(n) / 44100; ab = np.stack([M.flt(c, 420, o=4) for c in x]) * 1.5
    m = np.clip((t - h(12)) / (4 * B), 0, 1); y = ab * (1 - m) + x * m
    fx = M.Mix(END)
    for i in range(0, 12, 2): fx.add(M.flt(M.kick(.3), 160), h(i) + .02, .34); fx.add(M.flt(M.kick(.25), 140), h(i) + .20, .20)
    fx.add(M.boom(1.4), h(9), .20); fx.add(M.riser(4 * B), h(16), .10)
    for k in (12, 14, 16, 18): fx.add(M.flt(M.kick(.3), 220), h(k), .30)
    y = y + fx.x[:, :n]; g = np.ones(n); i, j = int((T0 - .085) * 44100), int((T0 - .006) * 44100); g[i:j] = .03; g[i - 300:i] = np.linspace(1, .03, 300); y *= g
    f = M.Mix(END); f.add(M.boom(1.2), T0, .20); f.add(M.boom(1.2), b(32), .18)
    for q in (2, 4, 6, 8, 16, 24, 26, 28): f.add(M.whoosh(.30), b(q) - .20, .035)
    y = y + f.x[:, :n]; y *= np.clip((END - t) / 1.2, 0, 1) * np.clip(t / .05, 0, 1); y = np.tanh(y * 1.02) * .93; wavfile.write(aud, 44100, (y.T * 32767).astype(np.int16))

def grao(im, t): return E.FX['grao'](im, dict(T=t), amt=.018)
if __name__ == '__main__':
    aud = WK + '/deku2.wav'
    trilha(aud)
    E.prepare(dict(shots=shots, end=END, cache=WK, model=WK + '/models/isnet-anime.onnx', sfps=12, layers=[abertura, grao], amplia=None if RAPIDO else WK + '/models/animevideov3.pth'))
    if A[3] == 'render': E.render(A[4], aud)
    else: E.sheet(np.arange(float(A[4]), float(A[5]), float(A[6])), A[7], 10, 190)
