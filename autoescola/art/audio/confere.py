"""Mede os arquivos prontos: pico, corrente contínua e a emenda dos laços.
Sai com 1 se algum estiver ruim. Uso: python confere.py [trecho do nome]"""
import json
import subprocess
import sys

from catalogo import DADOS
from sint import *


def le(caminho, canais):
    p = subprocess.run(["ffmpeg", "-v", "error", "-i", caminho, "-ac", str(canais), "-ar", str(SR), "-f", "f32le", "pipe:1"], capture_output=True, check=True)
    return np.frombuffer(p.stdout, "<f4").reshape(-1, canais).astype(float)


def emenda(x):
    """Quina na volta do laço sobre a maior quina normal do próprio som (percentil 99,9
    da segunda diferença). Perto de 1 ninguém acha a volta; estalo passa de 2."""
    volta = np.concatenate([x[-300:], x[:300]])
    quina = np.abs(np.diff(volta, 2))[295:305].max()
    return quina / (np.percentile(np.abs(np.diff(x, 2)), 99.9) + 1e-9)


ruins = 0
total = 0
for som in json.load(open(DADOS)):
    for a in som["files"]:
        nome = a.rsplit("/", 1)[1]
        if len(sys.argv) > 1 and sys.argv[1] not in nome:
            continue
        caminho = os.path.join(SAIDA, nome)
        total += os.path.getsize(caminho)
        laco = som["tipo"] in ("motor", "laco", "fundo")
        x = le(caminho, 2 if som["tipo"] == "fundo" else 1)
        m = x[:, 0]
        esp = np.abs(np.fft.rfft(m)) ** 2
        f = np.fft.rfftfreq(len(m), 1 / SR)
        volta = max(emenda(c) for c in x.T) if laco else 0
        falha = np.abs(x).max() > .97 or abs(m.mean()) > .01 or volta > 1.6 or (not laco and np.abs(x[-1]).max() > .02)
        ruins += falha
        print(f"{nome:32s}{len(m) / SR:6.2f}s pico {np.abs(x).max():.2f} nível {nivel(x):6.1f} centro {np.sum(f * esp) / esp.sum():5.0f} Hz" + (f" emenda {volta:.2f}" if laco else "") + ("  <-- RUIM" if falha else ""))
print(f"{total / 1048576:.2f} MB, ruins: {ruins}")
sys.exit(1 if ruins else 0)
