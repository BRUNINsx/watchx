"""uso: python musica_teste.py <filme.mkv> <pasta_de_trabalho>"""
import sys, os, subprocess, numpy as np
from scipy.io import wavfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)) + '/../../.claude/skills/edits-fandom/scripts'); import musica as M
SRC, WK = sys.argv[1:3]; B, T0 = .6, 4.8
v = np.zeros(int(T0 * M.SR) + M.SR)
for t, d, at in [(135.0, 1.3, .22), (139.8, .95, 1.98), (143.2, .85, 3.85)]:          # falas (canal central do 5.1)
    y = np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-ss', str(t), '-t', str(d), '-i', SRC, '-af', 'pan=mono|c0=FC', '-ar', str(M.SR), '-f', 'f32le', '-'], capture_output=True).stdout, np.float32).copy()
    f = int(.04 * M.SR); y[:f] *= np.linspace(0, 1, f); y[-f:] *= np.linspace(1, 0, f); y *= .75 / np.abs(y).max(); i = int(at * M.SR); v[i:i + len(y)] += y
c = [(T0 + n * B, 'boom') for n in (0, 10, 14)] + [(T0 + n * B, 'w') for n in (1, 2, 3, 4, 6, 7, 8, 9, 10, 11, 12, 16, 17, 18)]
x = M.trilha(B, T0, 20, T0 + 20 * B + .6, c, (v, .95)); wavfile.write(WK + '/musica.wav', M.SR, (x.T * 32767).astype(np.int16)); print(x.shape, np.sqrt((x ** 2).mean()))
