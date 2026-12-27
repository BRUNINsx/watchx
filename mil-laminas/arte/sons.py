"""Sintetiza todos os sons e as duas músicas do jogo (nenhuma amostra de terceiros).
Uso: python3 -I arte/sons.py <pasta de saída>. Precisa de numpy; o ffmpeg converte as músicas para ogg."""
import subprocess, sys, wave, os
import numpy as np
SR = 32000
rng = np.random.default_rng(7)
out = sys.argv[1]
T = lambda d: np.arange(int(SR * d)) / SR
def env(n, a=.003, k=6.0):
    t = np.arange(n) / SR; e = np.exp(-k * t); m = max(1, int(a * SR)); e[:m] *= np.linspace(0, 1, m); f = min(n, 400); e[-f:] *= np.linspace(1, 0, f); return e
def sweep(f1, f2, d, k=6.0, a=.002, shape=np.sin):
    t = T(d); f = f1 * (f2 / f1) ** (t / d); return shape(2 * np.pi * np.cumsum(f) / SR) * env(len(t), a, k)
def noise(d, lo, hi, k=12.0, a=.002, lo2=None, hi2=None):
    n = int(SR * d); X = np.fft.rfft(rng.standard_normal(n)); f = np.fft.rfftfreq(n, 1 / SR)
    def band(l, h): return np.fft.irfft(X * np.exp(-.5 * (np.log2(np.maximum(f, 1) / np.sqrt(l * h)) / (np.log2(h / l) / 2)) ** 2), n)
    y = band(lo, hi)
    if lo2: w = np.linspace(0, 1, n); y = y * (1 - w) + band(lo2, hi2) * w
    return y / (np.abs(y).max() + 1e-9) * env(n, a, k)
def mix(*p):
    n = max(int(o * SR) + len(s) for o, s, g in p); y = np.zeros(n)
    for o, s, g in p: i = int(o * SR); y[i:i + len(s)] += s * g
    return y
def metal(f, d, k, parts=(1, 2.76, 5.4, 8.93, 11.3)): return sum(sweep(f * p, f * p * .998, d, k * (1 + i * .6)) / (i + 1) for i, p in enumerate(parts))
def pluck(f, d, bright=.5, dec=.996):  # corda: Karplus-Strong
    n = int(SR * d); p = max(2, int(SR / f)); b = rng.uniform(-1, 1, p); b = b * bright + np.convolve(b, np.ones(5) / 5, 'same') * (1 - bright); y = np.empty(n)
    for s in range(0, n, p):
        m = min(p, n - s); y[s:s + m] = b[:m]; b = dec * .5 * (b + np.roll(b, 1))
    return y * env(n, .001, 1.2)
def taiko(f, d=.7, g=1.0): return mix((0, sweep(f * 1.7, f, d, 6), 1), (0, sweep(f * 3.1, f * 2.4, .16, 22), .35), (0, noise(.05, 700, 3000, 60), .3 * g))
def room(y, wet=.22, d=.35):
    n = len(y) + int(SR * d); ir = rng.standard_normal(int(SR * d)) * np.exp(-9 * T(d)); m = 1 << int(np.ceil(np.log2(n + len(ir)))); r = np.fft.irfft(np.fft.rfft(y, m) * np.fft.rfft(ir, m), m)[:n]; z = np.zeros(n); z[:len(y)] = y; return z + r / (np.abs(r).max() + 1e-9) * wet * np.abs(y).max()
def save(name, y, peak=.85):
    y = np.tanh(y / (np.abs(y).max() + 1e-9) * 1.25); y = y / np.abs(y).max() * peak
    p = f'{out}/{name}.wav'
    with wave.open(p, 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y * 32767).astype('<i2').tobytes())
    return p
for i, f in enumerate((1, .88, 1.13)):
    save(f'golpe_{i+1}', room(mix((0, sweep(210 * f, 55, .16, 18), 1), (0, noise(.09, 500 * f, 2600, 40), .8), (.004, noise(.14, 180, 700, 26), .7)), .12, .15))
    save(f'corte_{i+1}', mix((0, noise(.22, 1800 * f, 7000, 14, .012, 900, 3200), .8), (.012, metal(1900 * f, .22, 20), .16), (0, sweep(170 * f, 60, .12, 22), .55)))
    save(f'vento_{i+1}', noise(.24, 500 * f, 1500, 10, .06, 1500 * f, 4200) * np.hanning(int(SR * .24)), .6)
    save(f'bloqueio_{i+1}', room(mix((0, metal(640 * f, .3, 14), .6), (0, noise(.05, 1500, 6000, 50), .7), (0, sweep(260, 120, .1, 25), .6)), .15, .2))
    save(f'passo_{i+1}', noise(.09, 250 * f, 1300, 34, .004), .35)
save('pancada', room(mix((0, sweep(150, 34, .55, 6), 1), (0, noise(.3, 120, 900, 11), .9), (0, noise(.06, 1200, 5000, 45), .5)), .25, .5))
save('explosao', room(mix((0, sweep(110, 26, .9, 4), 1), (0, noise(.9, 80, 1400, 5, .004, 50, 300), 1), (.02, noise(.2, 1500, 6000, 18), .35)), .3, .7))
save('parry', room(mix((0, metal(1320, .9, 5), .8), (0, metal(1985, .8, 6), .4), (0, noise(.03, 3000, 9000, 80), .7)), .3, .6))
save('quebra', room(mix(*[(i * .018, metal(2200 + 700 * rng.random(), .25, 16), .4) for i in range(7)], (0, noise(.3, 1500, 8000, 12), .8), (0, sweep(200, 50, .25, 12), .8)), .2, .4))
save('dash', noise(.3, 300, 1200, 8, .03, 1200, 5200) * np.hanning(int(SR * .3)), .7)
save('carga', mix((0, sweep(160, 640, .5, .5, .1), .35), (0, noise(.5, 400, 1500, .3, .25, 1500, 6000), .5)), .55)
save('raio', room(mix((0, noise(.5, 900, 9000, 9), 1), (.03, noise(.6, 100, 700, 6), .8), (0, sweep(900, 60, .2, 14), .4)), .3, .6))
save('fogo', noise(.7, 200, 1600, 4, .08, 120, 700), .7)
save('gelo', room(mix(*[(i * .03, metal(2600 + 1500 * rng.random(), .3, 12), .3) for i in range(9)]), .3, .5), .6)
save('queda', room(mix((0, sweep(300, 45, .5, 6), .8), (.02, taiko(62, .9), 1), (0, noise(.2, 400, 2400, 14), .5)), .3, .6))
save('tique', mix((0, pluck(988, .12, .7), 1)), .45)
save('toque', mix((0, noise(.03, 900, 3500, 90), .5), (0, sweep(520, 380, .06, 40), .6)), .4)
save('ganhou', mix((0, pluck(659, .5), 1), (.07, pluck(880, .6), 1)), .6)
save('raro', room(mix(*[(i * .085, pluck(f, 1.2, .8), 1) for i, f in enumerate((440, 554, 659, 880, 1109, 1319))], (.5, metal(1760, 1.4, 3), .25)), .3, .8))
save('vitoria', room(mix((0, taiko(82), 1), (.18, taiko(82), .8), (.36, taiko(62, 1), 1.1), *[(.36 + i * .1, pluck(f, 1.4, .8), .8) for i, f in enumerate((294, 440, 587, 880))]), .3, .8))
save('derrota', room(mix((0, taiko(58, 1.2), 1), *[(.1 + i * .22, pluck(f, 1.4, .4), .8) for i, f in enumerate((349, 330, 233, 147))]), .3, .8))
save('gongo', room(mix((0, metal(118, 3.2, 1.3, (1, 1.48, 2.09, 2.7, 3.6, 4.4)), 1), (0, noise(.4, 200, 2500, 8), .25)), .3, .8))
crowd = sum(noise(2.2, 300 * f, 1300 * f, .8, .35) for f in (.7, 1, 1.3, 1.7)); save('torcida', room(crowd * np.hanning(len(crowd)) ** .5, .4, .8), .6)
# --- músicas: escala In Sen / Hirajoshi em ré ---
save('impacto', room(mix((0, sweep(95, 24, 1.3, 3), 1.2), (0, sweep(420, 50, .18, 18), .8), (0, noise(.5, 90, 2200, 8), .9), (0, metal(210, 1.2, 4, (1, 1.51, 2.3, 3.4)), .25), (.01, noise(.09, 2500, 9000, 40), .6)), .35, .9))
_n = int(SR * .95); _r = np.linspace(0, 1, _n) ** 2.2
save('tensao', mix((0, np.fft.irfft(np.fft.rfft(rng.standard_normal(_n)) * np.exp(-.5 * (np.log2(np.maximum(np.fft.rfftfreq(_n, 1 / SR), 1) / 2600) / .9) ** 2), _n) * _r * 1.6, 1), (0, np.sin(2 * np.pi * np.cumsum(110 * 5 ** np.linspace(0, 1, _n)) / SR) * _r, .5), (.9, taiko(58, 1.0), 1.1)), .8)
def loop(name, bars, spb, compose):
    n = int(bars * 4 * spb * SR); y = np.zeros((n + SR * 4, 2))
    def put(t, s, g=1.0, pan=0.0):
        i = int(t * spb * SR); y[i:i + len(s), 0] += s * g * (1 - max(0, pan)); y[i:i + len(s), 1] += s * g * (1 + min(0, pan))
    compose(put); y[:SR * 4] += y[n:n + SR * 4]; y = y[:n]; y = np.tanh(y / np.abs(y).max() * 1.6) * .8
    p = f'{out}/{name}.wav'
    with wave.open(p, 'wb') as w: w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((y * 32767).astype('<i2').tobytes())
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', p, '-c:a', 'libvorbis', '-q:a', '3', f'{out}/{name}.ogg'], check=True); os.remove(p)
H = [146.8, 164.8, 174.6, 220, 233.1, 293.7, 329.6, 349.2, 440, 466.2, 587.3, 659.3, 698.5]
def flute(f, d):
    t = T(d); v = 1 + .006 * np.sin(2 * np.pi * 5.2 * t) * np.minimum(1, t * 2); s = np.sin(2 * np.pi * np.cumsum(f * v) / SR) + .25 * np.sin(4 * np.pi * np.cumsum(f * v) / SR); e = np.minimum(1, t * 7) * np.minimum(1, (d - t) * 4); return (s + noise(d, f * 1.5, f * 5, 0, .1)[:len(s)] * .12) * e
def bass(f, d): return sweep(f, f * .999, d, 1.6, .01) + .3 * sweep(f * 2, f * 2, d, 3, .01)
def battle(put):
    mel = [8, 7, 5, None, 7, 5, 4, 3, 5, None, 3, 4, 5, 7, 8, None, 10, 9, 8, None, 9, 8, 7, 5, 7, 5, 4, None, 3, 4, 3, 0]
    for b in range(16):
        for s, v in ((0, 1.1), (.75, .6), (1.5, .8), (2, 1), (2.75, .6), (3.5, .75)): put(b * 4 + s, taiko(62 if s in (0, 2) else 88), .62 * v, -.2 if s % 1 else .1)
        if b % 4 == 3:
            for i in range(6): put(b * 4 + 2.5 + i * .25, taiko(110 + i * 8, .35), .35 + i * .05, (i % 2 - .5) * .7)
        for q in range(8): put(b * 4 + q * .5, noise(.05, 4500, 9500, 60), .1 if q % 2 else .05, .4)
        r = [73.4, 73.4, 87.3, 58.3][b // 2 % 4]
        for s in (0, 1.5, 2.5): put(b * 4 + s, bass(r, .7), .42)
        for q in range(8):
            if b % 8 != 7 or q < 4: put(b * 4 + q * .5, pluck([146.8, 220, 174.6, 220][q % 4] * (1 if b // 2 % 4 != 3 else .7937), .45, .8, .985), .3, -.45)
    for i in range(64):
        n = mel[i % 32]
        if n is not None and (i < 32 or i % 4 != 1): put(i, pluck(H[n], 1.0, .9), .75, .25)
        if n is not None and i >= 32: put(i + .02, flute(H[n] * 2, .9), .13, -.1)
def calm(put):
    seq = [5, 7, 8, 7, 10, 8, 7, 5, 4, 5, 7, 4, 3, 5, 4, 0]
    for b in range(12):
        put(b * 4, bass([73.4, 58.3, 87.3, 55][b % 4], 3.2), .34)
        for i, k in enumerate((0, 3, 5, 7)): put(b * 4 + i * .5, pluck(H[k] * (1 if b % 4 != 1 else .7937), 2.2, .35), .36, -.3)
        for i in range(2):
            put(b * 4 + 2 + i, pluck(H[seq[(b * 2 + i) % 16]], 2.4, .55), .6, .3)
        if b % 2 == 0: put(b * 4 + 1, flute(H[seq[(b + 3) % 16]] * 2, 3.2), .09, .1)
        if b % 4 == 0: put(b * 4, taiko(58, 1.1), .3)
loop('musica_luta', 16, 60 / 132, battle)
loop('musica_menu', 12, 60 / 76, calm)
