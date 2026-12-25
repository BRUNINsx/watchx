"""Edit do Deku com "Earrings", V4: Paper Doll Collage. Uso:
  python edit_v4.py <clip.mp4> <musica.mp3> <workdir> render saida.mp4 [--rapido]
  python edit_v4.py <clip.mp4> <musica.mp3> <workdir> sheet a b passo saida.jpg [--rapido]
Clipe e musica nao vao para o git."""
import sys, os, subprocess, random
import numpy as np, cv2
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../.claude/skills/edits-fandom/scripts'))
import engine as E, colagem as C
from colagem import peca, cena, boneco, raios, confete
A = [a for a in sys.argv[1:] if a != '--rapido']; RAPIDO = len(A) != len(sys.argv) - 1
SRC, MUS, WK = A[:3]; SER = WK + '/fonts/PlayfairDisplay.ttf'
B = 60 / 160.05; DROP = 109.515; T0 = 14 * B; M0 = DROP - T0; END = T0 + 54 * B      # o grave volta em 1:49,5; a intro sao as 14 meias batidas antes
E.GRADES['papel'] = (1.06, .02, .86, (14, 17, 22), (-20, -7, -3), .0, .0)              # sombras quentes e branco cor de papel
E.GRADES['noite'] = (1.06, .02, .74, (16, 12, 10), (-10, -3, 0), .0, .12)
F = lambda t, dur, x=(150, 886), **k: peca(t, dur, x, 'folha', **k)

cenas = [
  # introducao: musica e imagem sobem juntas
  cena(-14, fundo=peca(26.0, 3.3, grade='noite', vel=.9), entra='corte', cam=(1.02, 1.12)),
  cena(-8, boneco(peca(22.5, 2.5, (0, 760), 'anime', vel=.85), .47, .53, 1.14, -2, 'L', -.30), fundo='anterior', entra='boneco', cam=(1., 1.07), vaga=(.80, .30, 84, 0)),
  # o traco espera; no drop ganha cor e o sol de papel abre
  cena(-4, boneco(peca(30.2, 3.6, (190, 1036), 'anime', vel=1., tinta=.42, tinta_em=4 * B + .16), .62, .60, .96, 2, 'R', -.28), fundo='creme', entra='rasgoL', cam=(1., 1.10), atras=[raios(4 * B - .08, 'verde', cx=.55, cy=.55)], frente=[confete(4 * B)]),
  cena(4, fundo=peca(47.9, 2.4, vel=1.), entra='suaveI', cam=(1., 1.08), cx=.47),
  cena(8, boneco(peca(189.2, 1.7, (250, 900), 'anime', vel=.62), .50, .61, .94, -3, 'L', -.30), fundo='anterior', entra='boneco', cam=(1., 1.08), vaga=(.80, .30, 92, 1)),
  cena(12, boneco(F(102.0, 1.7), .37, .33, .68, -5, 'L', -.30), boneco(F(220.4, 1.7), .62, .70, .60, 4, 'L', 2 * B - .30), fundo='verde', seed=1, entra='rasgoR', cam=(1.04, 1.10)),
  cena(16, fundo=peca(205.0, 2.2), entra='suaveO', cam=(1.10, 1.), cx=.55),
  cena(20, boneco(peca(199.1, 1.8, (150, 960), 'anime', vel=.38), .50, .53, 1.28, -4, 'R', -.30), fundo='anterior', entra='boneco', cam=(1., 1.10)),
  cena(24, boneco(F(229.0, 1.9, (300, 1036)), .36, .32, .64, 4, 'D', -.32), boneco(F(268.6, 1.5, (330, 980)), .70, .50, .50, -5, 'L', B - .30), boneco(F(118.6, 1.2, (100, 860)), .38, .74, .52, -2, 'R', 2 * B - .30), fundo='tinta', seed=4, entra='rasgoU', cam=(1.02, 1.08)),
  # pausa da musica: folha limpa, so o traco; a cor volta com a batida
  cena(28, boneco(peca(143.0, 3.2, (60, 900), 'branco', vel=.8, tinta=.45, tinta_em=4 * B + .20), .50, .52, 1.12, 0, 'L', -.34, leva=.52), fundo='caderno', entra='rasgoD', cam=(1., 1.12), atras=[raios(4 * B - .08, 'kraft', n=9, cy=.52)], frente=[confete(4 * B - .02, ('kraft', 'verde', 'creme'), seed=6)], pulsos=[6 * B]),
  cena(36, boneco(peca(126.4, 2.0, (150, 960), 'folha'), .50, .50, .76, -3, 'U', -.32), fundo='azul', seed=2, entra='rasgoU', cam=(1., 1.14), pulsos=[2 * B]),
  cena(40, boneco(peca(193.2, 1.8, (290, 900), 'anime', vel=.9), .55, .52, 1.20, 3, 'L', -.27), fundo='anterior', entra='boneco', cam=(1., 1.07), vaga=(.17, .34, 92, 1)),
  cena(44, boneco(peca(293.6, 2.2, (60, 1010), 'branco', vel=.8), .50, .52, 1.12, -2, 'R', -.32), fundo='kraft', seed=3, entra='rasgoR', cam=(1.13, 1.), anda=(.03, 0)),
  cena(48, boneco(peca(301.6, 2.9, recorte='branco4', vel=.9), .28, .53, 1.06, 0, 'U', -.32, leva=.52), fundo='creme', seed=5, entra='rasgoL', cam=(1., 1.07), vaga=(.145, .40, 72, 1)),
]


def marca(c):
    """brunx duas vezes: ao lado dele, por cima do papel"""
    x, y, z, escuro = c['vaga']; m, col = E.text_img('brunx', SER, z, (44, 36, 34) if escuro else (255, 255, 255), glow=0 if escuro else 5, stretch=3.1)
    def f(im, c, tl):
        a = tl - .45
        return im if a < 0 else E.paste(im, m, col, 1080 * x - 20 * a / c['dur'], 1080 * y + 26 * (1 - C.macio(a / .35)), C.macio(a / .35))
    return f


for c in random.Random(4).sample([c for c in cenas if 'vaga' in c], 2): c.setdefault('frente', []).append(marca(c))


def fecho(im, t):
    """nasce do papel e termina no papel"""
    a = max(1 - t / 1.6, (t - END + .75) / .7, 0); a = C.macio(a); return cv2.addWeighted(im, 1 - a, C.papel('creme', 2), a, 0) if a > .003 else im


def trilha(aud):
    from scipy.io import wavfile
    x = np.frombuffer(subprocess.run(['ffmpeg', '-v', 'quiet', '-ss', f'{M0:.4f}', '-t', f'{END:.4f}', '-i', MUS, '-map', '0:a', '-ac', '2', '-ar', '44100', '-f', 'f32le', '-'], capture_output=True).stdout, np.float32).reshape(-1, 2).astype(float) * .58
    t = np.arange(len(x)) / 44100; x = np.tanh(x * 1.05) * .92 * (np.clip(t / 1.8, 0, 1) * np.clip((END - .02 - t) / 1.3, 0, 1) ** 1.3)[:, None]; wavfile.write(aud, 44100, (x * 32767).astype(np.int16))


if __name__ == '__main__':
    os.makedirs(WK, exist_ok=True); aud = WK + '/deku4.wav'; trilha(aud)
    C.preparar(dict(src=SRC, cenas=cenas, t0=T0, B=B, end=END, cache=WK, model=WK + '/models/isnet-anime.onnx', camadas=[fecho], amplia=None if RAPIDO else WK + '/models/animevideov3.pth'))
    if A[3] == 'sheet': C.folha(np.arange(float(A[4]), float(A[5]), float(A[6])), A[7])
    else: C.render(A[4], aud, crf=14)
