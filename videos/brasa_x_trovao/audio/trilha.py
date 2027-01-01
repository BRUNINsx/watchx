"""Trilha e efeitos originais, sintetizados: python3 audio/trilha.py"""
import sys; sys.path.insert(0, 'audio'); import numpy as np, kit as k
from kit import *; import soundfile as sf
D = 49.0; T = init(D); r = np.random.default_rng(5)
def taiko(f=62, d=.9, g=1): return norm(bump(f * 2.1, f, d, 6, 2.6) + .35 * bp(no(d), 200, 1800) * dec(d, 45)) * g
def elec(d, g=1): t = tt(d); return zap(d, 110) * g * (.5 + .5 * np.abs(np.sin(2 * np.pi * 9 * t + 3 * np.sin(5 * t))))
def steel(d=1.3, f=620, s=1): return norm(clang(d, f, 4.5, s) + .8 * clang(d, f * 2.3, 6, s + 3) + .5 * hp(no(d), 4000) * dec(d, 40))
def sw(t, d=.24, g=.5, pan=0, lo=500, hi=5200): put('sfx', whoosh(d, lo, hi, .7), t - d * .72, g, pan)
def hit(t, g=.8, s=1, pan=0): put('sfx', wet(steel(1.4, 520 + 60 * s, s), HALL, .25), t, g, pan); put('sfx', boom(.9, 75, 5), t, g * .55)
def punch(t, g=.9): put('sfx', norm(bump(170, 50, .4, 12, 3) + .7 * bp(no(.4), 300, 3000) * dec(.4, 38)), t, g); put('sfx', squish(.2), t + .01, g * .35)
def gore(t, g=.8): put('sfx', squish(.34), t, g); put('sfx', norm(bp(no(.5), 700, 6000) * dec(.5, 11)), t, g * .35); [put('sfx', drip(), t + .25 + r.random() * .9, .12, r.uniform(-.6, .6)) for _ in range(9)]
def thunder(t, g=1): put('sfx', norm(hp(no(.35), 1500) * dec(.35, 16)), t, g * .7); put('sfx', wet(boom(3.2, 48, 1.3), HALL, .45), t, g); put('sfx', norm(lp(no(3.2), 300) * dec(3.2, 1.3)), t + .05, g * .7)
# vento
w = bp(np.stack([no(D), no(D)], 1), 180, 900); g = np.interp(T, [0, 4, 10, 36.4, 36.7, 38, 41, 47, 49], [.9, .7, .35, .3, 1.1, 1.0, .8, .8, 0]); put('amb', w / np.abs(w).max() * (g * (.7 + .3 * np.sin(2 * np.pi * .23 * T)))[:, None], 0, .34)
# cartelas
put('sfx', wet(steel(1.6, 760, 4), HALL, .3), 5.05, .45); put('sfx', norm(bp(no(1.5), 300, 2500) * np.clip(tt(1.5) * 4, 0, 1) * dec(1.5, 1.6)), 4.95, .40); put('mus', taiko(50, 1.4), 5.18, 1.0)
thunder(7.35, .7); put('sfx', elec(1.3), 7.35, .28); put('mus', taiko(50, 1.4), 7.48, 1.0)
for i in range(5): put('sfx', step(1.2), 8.85 + i * .2, .55, -.3); put('sfx', step(1.2), 9.85 + i * .192, .55, .3)
put('sfx', elec(.9), 9.8, .2)
# choque
sw(11.0, .3, .7); hit(11.04, 1.1, 1); thunder(11.06, .5); put('sfx', elec(1.7), 11.15, .22); put('sfx', norm(hp(no(1.7), 3500) * (r.random(int(1.7 * SR)) > .6) * (.6 + .4 * np.sin(2 * np.pi * 13 * tt(1.7)))), 11.15, .18); hit(12.85, .6, 3)
# trocas
for t, s in ((13.84, 2), (14.84, 4), (15.94, 6)): sw(t, .26, .6, -.2); hit(t, .8, s)
sw(14.28, .22, .6, .3, 900, 7000); sw(15.38, .34, .7, 0, 300, 3500); sw(16.42, .2, .5); punch(16.46, 1)
for i in range(6): sw(17.38 + .26 * i, .2, .6, (-1) ** i * .6, 700, 8000); hit(17.38 + .26 * i, .5, i + 1, (-1) ** i * .3)
put('sfx', wet(boom(1.5, 60, 3), HALL, .3), 18.95, .8)
# salto e raio
sw(19.6, .6, .7, 0, 200, 2600); put('mus', strings(1.0, (73.4, 110, 155.6), 2.0, .6), 19.3, .35); thunder(20.3, 1.1); put('sfx', elec(.9), 20.3, .35); sw(21.95, .7, .9, 0, 250, 6000); thunder(22.0, 1.3); put('sfx', elec(.9), 22.05, .3); put('sfx', glass(.9), 22.02, .15)
# ombro e chute
sw(23.45, .22, .9, .2, 900, 8000); gore(23.46, 1); put('sfx', elec(.5), 23.46, .3); punch(24.42, 1.2); sw(24.75, .6, .6, -.4, 200, 1800); punch(25.12, .7); put('sfx', drag(.5), 25.12, .5)
# de joelhos
for i in range(3): put('sfx', heart(), 25.75 + i * .85, .75)
for i in range(5): put('sfx', drip(), 25.6 + i * .42, .28, .2)
for i in range(2): put('voz', breath(.55, i % 2 == 0), 25.9 + i * .75, .16)
put('sfx', norm(bp(no(1.0), 250, 2600) * np.clip(tt(1.0) * 2, 0, 1) * dec(1.0, .8)), 27.3, .4)
# segura a lança
sw(28.72, .24, .8, .3, 900, 8000); punch(28.74, 1); gore(28.76, .7); put('sfx', elec(3.2), 28.78, .38); put('sfx', bump(55, 50, 3.3, .2, 2) * np.linspace(.3, 1, int(3.3 * SR)), 28.8, .25); [put('sfx', drip(), 29.1 + i * .32, .2, -.3) for i in range(7)]
put('mus', strings(3.2, (73.4, 77.8, 110, 116.5), 2.2, .5), 28.9, .42)
sw(32.5, .3, .9); hit(32.52, 1.2, 7); put('sfx', crackb(9, .4), 32.52, .9); thunder(32.54, .6); put('sfx', steel(.8, 900, 9), 33.5, .18, .4)
# ultimo avanço
put('sfx', heart(), 34.5, .8); put('sfx', heart(), 35.05, .9); [put('sfx', step(1.3), 35.5 + i * .1, .5) for i in range(4)]; sw(35.86, .34, 1, 0, 700, 9000); hit(35.87, 1.3, 2); put('sfx', wet(steel(2.6, 1250, 8), HALL, .6), 35.9, .5)
put('sfx', ding(2200, 1.2, 4), 37.55, .10); gore(38.0, 1.2); gore(38.14, .8); gore(38.5, .6); put('sfx', boom(1.3, 55, 3), 38.0, .8); punch(39.2, .5); punch(40.5, .8); put('sfx', drag(.6), 40.5, .4)
put('voz', breath(.9, False), 42.0, .22); sw(43.75, .5, .5); put('sfx', norm(bp(no(1.6), 250, 2600) * np.clip(tt(1.6) * 5, 0, 1) * dec(1.6, 1.8)), 43.7, .42); put('mus', taiko(46, 2), 45.3, 1.2); put('sfx', wet(steel(1.8, 700, 4), HALL, .4), 45.3, .3)
# música: taiko e cordas em ré, 150 bpm, só nas partes de luta
b = .4
def drive(a, e, g=1.0, prog=(36.7, 36.7, 43.65, 32.7)):
    n = int((e - a) / b); 
    for i in range(n * 2):
        t = a + i * b / 2
        if t > e - .05: break
        j = i % 16; v = {0: 1, 3: .7, 6: .85, 8: 1, 11: .7, 13: .55, 14: .75}.get(j, 0)
        if v: put('mus', taiko(58 if j in (0, 8) else 84, .6), t, .62 * v * g, .15 * (-1) ** i)
        put('mus', bp(no(.06), 5000, 12000) * dec(.06, 70), t, .10 * g, .4); f = prog[(i // 16) % 4] * 2 * (1.5 if j in (6, 14) else 1); tt_ = tt(b / 2); x = sum(np.sin(2 * np.pi * f * h * tt_) / h for h in range(1, 9)); put('mus', np.tanh(1.6 * x) * np.exp(-tt_ * 7), t, .17 * g)
        if j in (0, 6, 10): put('mus', stab(.35, [f * 4, f * 6, f * 8 * (1.06 if j == 6 else 1)]), t, .13 * g)
put('mus', pad(8.7, (36.7, 73.4, 110, 146.8), 2.5, .3), 0, .30); put('mus', strings(1.9, (146.8, 155.6, 220), 2, .7), 8.7, .28); [put('mus', taiko(70, .5), 8.8 + i * .2, .25 + .04 * i) for i in range(11)]
drive(11.04, 16.5); drive(16.95, 19.2, 1.1); drive(23.05, 24.4, .9); drive(32.52, 34.2, 1.1)
put('mus', pad(2.8, (36.7, 55, 77.8), .5, .5), 25.5, .30); put('mus', strings(1.25, (73.4, 110, 146.8, 155.6), 2, .7), 34.25, .35)
mel = [(41.5, 146.8), (42.4, 174.6), (43.3, 164.8), (44.2, 220)]; put('mus', pad(7.3, (36.7, 73.4, 110, 174.6), 1.5, 1.8, 2600), 41.5, .42)
for t, f in mel: put('mus', wet(strings(1.3, (f, f * 2), .25, 0, 3000) * np.exp(-tt(1.3) * .8)[:, None], HALL, .4), t, .22)
# silêncio depois do golpe final
duck = np.interp(T, [0, 35.95, 36.5, 37.9, 38.0, D], [1, 1, .25, .25, 1, 1]); M['mus'] *= duck[:, None]
x = M['amb'] + M['sfx'] * .80 + M['voz'] + M['mus'] * .72; x = np.tanh(x * 1.05); x = hp(x, 28); x /= np.abs(x).max() / .93; f_ = int(.5 * SR); x[-f_:] *= np.linspace(1, 0, f_)[:, None]
sf.write('build/trilha.wav', x, SR); print('pico', np.abs(x).max(), 'rms por 7 s', [round(float(np.sqrt((x[i * 7 * SR:(i + 1) * 7 * SR] ** 2).mean())), 3) for i in range(7)])
