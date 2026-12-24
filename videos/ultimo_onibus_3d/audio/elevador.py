"""Trilha de "O Elevador" (49,8 s), sincronizada com src/elevador.js. Sem fala. uso: python3 audio/elevador.py saida.wav [ganho]"""
import sys, numpy as np; from scipy.io import wavfile
import kit; from kit import *
DUR = 49.8; T = init(DUR); M = kit.M; N = kit.N; TUN = ir(1.6, 3.2, 180, 4200, .012); ROOM = ir(.40, 14, 200, 6000, .003); GAR = ir(2.8, 1.9, 110, 3600, .025); STA = ir(1.9, 2.6, 160, 4600, .015); HALL = ir(2.6, 2.0, 120, 3500, .02); CAB = ir(.22, 24, 250, 3800, .002)
seg = lambda a, b, fi=.02, fo=.02: np.clip((T - a) / fi, 0, 1) * np.clip((b - T) / fo, 0, 1)
hum = sum(np.sin(2 * np.pi * f * T + p) * a for f, a, p in ((120, .5, 0), (240, .35, 1), (360, .22, 2), (600, .12, .5), (1200, .05, 1.5)))
low = np.stack([lp(no(DUR), 200), lp(no(DUR), 200)], 1)
# ---------- 1 · corredor: zumbido baixo e luz falhando
fk = np.ones(N)
for a, b, v in ((1.18, 1.24, .35), (3.30, 3.36, .1), (3.42, 3.47, .5), (3.62, 3.98, .03), (4.05, 4.10, .3), (4.42, 4.47, .15), (5.2, 5.24, .4), (7.9, 7.95, .2), (9.35, 9.42, .2)): fk[(T > a) & (T < b)] = v
M['amb'] += (hum * .060 * fk * seg(0, 9.9, .25, .05))[:, None] + low * (.20 * seg(0, 9.9, .3, .1))[:, None]
for t, g in ((1.18, .14), (1.24, .10), (3.30, .20), (3.42, .16), (3.62, .30), (3.98, .26), (4.05, .20), (4.42, .20), (5.20, .14), (7.90, .12), (9.35, .12)): put('sfx', zap(), t, g, .1)
put('sfx', wet(norm(bump(140, 60, .5, 9)), ROOM, .5), 3.62, .22); put('voz', breath(.9, True), .5, .07); put('voz', breath(1.0, False), 1.5, .06); put('voz', breath(.34, True, .10), 3.72, .20); put('voz', breath(.6, False), 4.5, .10)
put('sfx', norm(bp(no(.05), 900, 5000) * dec(.05, 90) + .5 * bump(300, 160, .05, 40)), 2.11, .34, .4); put('sfx', norm(bp(no(.04), 1200, 6000) * dec(.04, 110)), 2.27, .16, .4); put('sfx', norm(bp(no(.5), 300, 1800)) * env(.5, .2, .25), 1.45, .035, .3)
mot = lambda d, f0, f1: (lambda t: norm(lp(no(d), 140) * 6 + np.tanh(2 * np.sin(2 * np.pi * np.cumsum(f0 + (f1 - f0) * t / d) / SR)) * .5 + .3 * np.sin(2 * np.pi * np.cumsum(2.02 * (f0 + (f1 - f0) * t / d)) / SR)))(tt(d))
put('sfx', mot(3.1, 58, 46) * env(3.1, 2.2, .15), 2.75, .24); put('sfx', wet(bump(110, 48, .5, 9), ROOM, .4), 5.80, .40); put('sfx', wet(ding(), ROOM, .35), 5.86, .22)
# ---------- 2 · porta e descida
put('sfx', wet(slide(1.05), ROOM, .25), 6.02, .34); put('sfx', wet(bump(150, 70, .3, 14), ROOM, .3), 7.05, .32)
for t, h in ((7.35, 0), (7.71, 1), (8.05, 1), (8.37, 1), (8.91, 1), (9.17, 1), (9.37, 1)): put('sfx', wet(step(1, 1 - .3 * h, 1 + .8 * h), ROOM if not h else CAB, .3), t, .42)
put('sfx', wet(slide(.92), ROOM, .25), 8.80, .36); put('sfx', wet(bump(120, 46, .5, 8, 3), ROOM, .35), 9.70, .62); put('sfx', norm(bp(no(.1), 400, 3000) * dec(.1, 40)), 9.70, .26)
FT = [10.10, 10.40, 10.68, 10.95, 11.22, 11.50, 11.80, 12.12, 12.50]
put('amb', np.stack([mot(2.75, 66, 47)] * 2, 1) * env(2.75, .15, .12)[:, None], 9.86, .30); put('amb', low[:int(3.1 * SR)] * env(3.1, .05, .05)[:, None], 9.9, .35)
for i, t in enumerate(FT):
    B = i == 8; put('sfx', wet(ding(1318.5 * 2 ** (-i * .55 / 12), 1.7 if B else .9, 2.6 if B else 5.0, .0015 * i), CAB if not B else HALL, .30), t, (.13 + .012 * i) if not B else .36, .2)
    if i: put('sfx', whoosh(.34, 250, 1900, .8), t - .22, .13 + .008 * i)
put('susto', boom(1.1, 62, 4), 12.54, .50); put('sfx', rattle(.4, 24), 12.55, .12)
for t in (11.66, 12.72): put('sfx', zap(), t, .14)
put('mus', strings(2.6, (98, 103.8, 147, 155.6), 2.2), 10.1, .16)
# ---------- 3 · espelho: silêncio no elevador
M['amb'] += (hum * .012 * seg(13, 21, .05, .05))[:, None] + low * (.10 * seg(13, 21, .1, .05))[:, None]
put('voz', wet(breath(1.0, False, .05), CAB, .3), 13.15, .22); put('voz', wet(breath(.8, True), CAB, .3), 14.0, .12); put('sfx', norm(bp(no(.4), 250, 1500)) * env(.4, .05, .3), 13.02, .06, -.4)
for t, g in ((14.55, .16), (14.72, .26), (14.94, .24), (15.0, .15)): put('sfx', zap(), t, g, .2)
put('mus', wet(strings(1.9, (92.5, 98, 139, 147), 1.4), HALL, .4), 14.90, .34); put('susto', boom(1.6, 48, 2.2), 14.95, .42); put('mus', strings(1.25, (1244, 1318, 1865), 2.0, .4, 9000), 15.05, .10); put('voz', wet(breath(.36, True, .35, 1.1), CAB, .3), 15.28, .40)
put('sfx', whoosh(.40, 350, 3000, .7), 16.22, .40); put('sfx', norm(bp(no(.3), 300, 2200)) * env(.3, .05, .2), 16.30, .10)
for i, t in enumerate(np.concatenate([np.arange(16.62, 18, .62), np.arange(18.05, 20.3, .52)])): put('mus', heart(), t, .30 + .045 * i)
for i, t in enumerate((16.75, 17.15, 17.55)): put('voz', breath(.36, i % 2 == 0, .06), t, .22)
for i, t in enumerate(np.arange(17.95, 20.3, .40)): put('voz', wet(breath(.34, i % 2 == 0, .08), CAB, .3), t, .20)
put('sfx', zap(), 17.25, .12); put('sfx', zap(), 19.52, .20); put('sfx', zap(), 20.26, .20)
put('mus', wet(strings(2.7, (98, 104, 147, 156, 208), 1.9), HALL, .35), 17.95, .42); put('mus', strings(2.1, (1397, 1480, 2093, 2217), 2.3, .4, 10000), 18.55, .13); put('voz', wet(croak(1.5, 17, .5, .7), HALL, .5), 18.75, .22, -.3)
put('susto', boom(.9, 60, 5), 20.45, .46); put('sfx', rattle(.35, 22), 20.46, .12); put('sfx', wet(ding(1174, 1.6, 2.8, .003), HALL, .35), 20.62, .30)
# ---------- 4 · garagem
gar = np.stack([lp(no(DUR), 150), lp(no(DUR), 150)], 1) * 1.1 + (hum * .010)[:, None] + bp(np.stack([no(DUR), no(DUR)], 1), 300, 700) * .05; M['amb'] += gar * (.42 * seg(21, 31.0, .25, .001))[:, None]
put('sfx', wet(slide(1.1), GAR, .35), 21.06, .36); put('sfx', wet(bump(150, 66, .3, 12), GAR, .5), 22.13, .32)
for k in range(18, 27):
    t = .1 + 1.15 * k
    if 21 < t < 30.9: put('sfx', wet(norm(bp(no(.05), 700, 3800) * dec(.05, 80)), GAR, .4), t, .11, .2); put('amb', np.sin(2 * np.pi * 100 * tt(.7)) * env(.7, .05, .2) * (1 + .4 * np.sin(2 * np.pi * 400 * tt(.7))), t, .030)
for t in (21.9, 23.62, 25.70, 27.10): put('sfx', wet(drip(), GAR, .55), t, .34, -.2)
d4 = kv([[0, 0], [1.15, 0], [1.6, .22], [2.4, .82], [3.0, 1.32], [3.6, 1.72]]); s4 = [21 + x for x in crossings(d4, 0, 3.6, .52, .30)]; d5 = kv([[0, 0], [1.55, 1.26], [1.95, 1.42], [4, 1.42]]); s5 = [24.6 + x for x in crossings(d5, 0, 1.95, .52)]; print('passos garagem', np.round(s4 + s5, 2))
for i, t in enumerate(s4 + s5): put('sfx', wet(step(1.8, .9, 1), GAR, .30), t, .40, (-1) ** i * .1)
for i, t in enumerate((22.9, 24.05, 25.0, 25.85)): put('sfx', wet(drag(.70), GAR, .62), t, .26 + .05 * i, .5 - .25 * i); put('sfx', wet(lp(step(1.2, .4, 2.2), 1300), GAR, .6), t + .68, .30 + .05 * i, .5 - .25 * i)
for i, t in enumerate((22.6, 23.3, 24.1, 24.9, 25.6)): put('voz', wet(breath(.55, i % 2 == 0, .06), GAR, .2), t, .17)
put('susto', wet(boom(1.7, 46, 2.0), GAR, .3), 26.42, .52); put('mus', wet(strings(1.55, (87.3, 92.5, 131, 138.6, 196), 1.2), GAR, .35), 26.36, .44); put('mus', strings(1.25, (1109, 1175, 1661, 1760), 2.0, .5, 9500), 26.75, .14); put('voz', wet(croak(1.1, 18, .5, .8), GAR, .6), 26.55, .34, -.4); put('voz', breath(.34, True, .5, 1.1), 26.98, .46)
put('sfx', zap(.12), 26.50, .16, -.3); put('sfx', whoosh(.40, 250, 2600), 27.66, .34)
# ---------- 5 · corrida, silêncio e susto
RV = 4.7; sr = [28 + x for x in crossings(lambda u: u * RV + 1.9, 0, 2.9, 1.12)]
for i, t in enumerate(sr): put('sfx', wet(step(1.6, 1.2, 1.3), GAR, .22), t, .80, (-1) ** i * .15)
for i, t in enumerate(np.arange(28.12, 30.95, .1925)): put('voz', breath(.17, i % 2 == 0, .16 if i % 2 else .05, 1.06), t, .36)
for i, t in enumerate(np.arange(28.0, 30.9, .26)): put('mus', boom(.42, 74 if i % 4 else 60, 10), t, (.32 if i % 4 else .48) + .012 * i)
for i, t in enumerate(np.arange(28.2, 30.9, .36)): put('sfx', wet(lp(step(1.6, .3, 2.6), 1000), GAR, .5), t, .38 + .06 * i, .45 - .1 * i)
put('mus', strings(3.0, (146.8, 155.6, 220, 233, 311), 1.5, .8, 4200), 28.0, .34); put('mus', strings(1.6, (932, 988, 1397, 1480), 2.2, .7, 9000), 29.38, .18); put('voz', wet(croak(2.4, 24, .9), GAR, .5), 28.4, .32, .4)
put('susto', wet(boom(.9, 58, 4), GAR, .3), 29.45, .46); put('sfx', zap(.2), 29.42, .22)
for t in np.cumsum([28.55, .5, .62, .55]): put('sfx', whoosh(.30, 300, 1700, .6), t - .15, .12, .5)
for m in M.values(): m *= (1 - seg(30.96, 31.999, .015, .0004))[:, None]          # 1 segundo de silêncio total
S0 = 32.0; d = 1.0; t = tt(d); cut = lambda x, c=1.0: x[:int(c * SR)] * np.clip((c - np.arange(min(len(x), int(c * SR))) / SR) / .006, 0, 1)
sc = np.stack([scream(d, 1, 1) + .8 * scream(d, 1.335, 2) + .55 * scream(d, .667, 5), scream(d, 1.012, 3) + .8 * scream(d, 1.32, 4) + .55 * scream(d, .67, 6)], 1); sc = np.tanh(1.5 * sc / np.abs(sc).max()) * (np.clip(t / .003, 0, 1) * (.80 + .20 * np.exp(-t * 3)) * np.clip((d - t) / .02, 0, 1))[:, None]; sc = sc + .55 * bp(sc, 1500, 5200); sc = np.tanh(1.6 * sc / np.abs(sc).max()) / np.tanh(1.6)
put('susto', sc, S0, 1.08); put('susto', cut(boom(1.4, 56, 2.0)), S0, .70); put('susto', cut(stab(1.2, (370, 392, 554, 587, 831, 880, 1245, 1319)), .99)[:, None].squeeze() if False else stab(.99, (370, 392, 554, 587, 831, 880, 1245, 1319)), S0, .50); put('susto', croak(.98, 34, .8, 1.5), S0, .50); put('susto', wet(clang(.8, 210, 5, 3), ROOM, .2)[:int(.98 * SR)], S0 + .10, .30)
put('susto', cut(boom(.8, 64, 4), .8), S0 + .17, .26); put('sfx', whoosh(.17, 400, 5200, .95), S0 + .01, .45)
# palma no vidro
B_ = 33.20; put('susto', glass(1.1, 60, .5), B_, .74, .1); put('susto', boom(1.0, 70, 5), B_, .80); put('sfx', squish(.26), B_ + .005, .85, .1); put('voz', breath(.42, False, 1.1, 1.2), B_ + .06, .62); put('sfx', glass(.6, 14, .7), B_ + .35, .18, .3); ring = tt(1.7); put('mus', np.sin(2 * np.pi * 3150 * ring + .4 * np.sin(2 * np.pi * 6 * ring)) * np.exp(-ring * 1.6), 33.0, .06)
put('mus', heart(), 33.42, .62); put('mus', heart(), 33.82, .66)
for t in (33.52, 33.66, 33.79, 33.90): put('sfx', wet(drip(), GAR, .3), t, .24, -.1)
put('voz', breath(.24, True, .5, 1.12), 33.66, .46); M['amb'] += gar * (.30 * seg(33.0, 35.0, .01, .02))[:, None]
sf = [34 + x for x in crossings(lambda u: u * RV + 2.6, 0, 1.0, 1.12)]
for i, t in enumerate(sf): put('sfx', wet(step(1.4, 1.2, 1.3), GAR, .22), t, .82)
for i, t in enumerate(np.arange(34.0, 35.0, .1925)): put('voz', breath(.17, i % 2 == 0, .18, 1.08), t, .38)
put('sfx', whoosh(.44, 350, 4200, .85), 34.30, .52, -.4); put('voz', wet(croak(.9, 30, .9, 1.3), GAR, .4), 34.05, .52, -.4); put('mus', strings(1.0, (233, 247, 349, 370, 988, 1047), 1.6, .7, 7000), 34.0, .36); put('sfx', wet(bump(150, 60, .4, 10, 3), GAR, .3), 34.64, .60); put('sfx', norm(bp(no(.16), 500, 4500) * dec(.16, 30)), 34.64, .34)
for i, t in enumerate(np.arange(34.0, 37.3, .26)): put('mus', boom(.42, 74 if i % 4 else 60, 10), t, (.34 if i % 4 else .50))
# ---------- 6 · escada
st = np.stack([lp(no(DUR), 170), lp(no(DUR), 170)], 1) + (hum * .020)[:, None]; M['amb'] += st * (.34 * seg(35, 42, .02, .03))[:, None]
put('sfx', wet(clang(1.4, 170, 3.2, 2), STA, .35), 35.27, .62)
for i in range(7): put('sfx', wet(step(.8, 1.2, 1.4), STA, .32), 35 + .046 + .355 * i, .72, (-1) ** i * .1)
for i, t in enumerate(np.arange(35.1, 37.2, .24)): put('voz', wet(breath(.21, i % 2 == 0, .16 if i % 2 else .05, 1.04), STA, .15), t, .34)
for t, g in ((36.22, .62), (36.86, .72)): put('susto', wet(clang(1.6, 150, 2.6, 4), STA, .4), t, g); put('sfx', wet(rattle(.6, 28), STA, .3), t + .05, .22)
put('voz', wet(croak(1.2, 22, .8, 1.1), STA, .5), 35.95, .36)
for i, t in enumerate((37.54, 38.12, 38.70)): put('susto', wet(clang(1.7, 132 + 8 * i, 2.4, 5 + i), STA, .30), t, .84 + .06 * i); put('susto', boom(.9, 58, 5), t, .60); put('sfx', rattle(.7, 31), t + .04, .30); put('sfx', whoosh(.20, 300, 2500, .9), t - .18, .20)
put('voz', wet(croak(1.75, 26, .7, 1.3), STA, .25), 37.36, .66); put('mus', strings(1.8, (116.5, 123.5, 175, 185, 247), 1.3, .7, 5000), 37.3, .36); put('sfx', crackb(8, .6), 37.85, .22, -.3); put('sfx', crackb(8, .5), 38.40, .24, .3)
PC = kv([[0, 1.9], [.9, 3.75], [1.35, 4.35], [1.85, 4.72], [2.9, 7.0]])
sc_ = [39.1 + x for x in crossings(PC, 0, 2.9, 1.0, .62)]; print('escada', np.round(sc_, 2))
for i, t in enumerate(sc_): put('sfx', wet(step(.8, 1, 1.2), STA, .34), t, .62)
sl = tt(1.25); put('sfx', norm(bp(no(1.25), 700, 3800) * (.6 + .4 * np.sin(2 * np.pi * 26 * sl)) + .16 * np.sin(2 * np.pi * np.cumsum(620 + 240 * np.sin(2 * np.pi * 1.3 * sl)) / SR)) * env(1.25, .1, .4), 39.12, .22, .3); put('sfx', squish(.3), 39.20, .36, .2)
for t in (39.72, 40.18, 40.66, 41.10): put('sfx', wet(drip(), STA, .5), t, .26, .2)
for i, t in enumerate(np.arange(39.15, 41.9, .30)): put('voz', wet(breath(.27, i % 2 == 0, .12), STA, .15), t, .32)
for t, g in ((40.85, .34), (41.50, .28)): put('sfx', wet(lp(clang(1.4, 150, 3, 4), 2200), STA, .6), t, g)
for i, t in enumerate(np.arange(39.2, 41.9, .46)): put('mus', heart(), t, .46 - .02 * i)
# ---------- 7 · amanhecer: porta, chuva que para, sirenes ao longe
r1 = np.stack([no(DUR), no(DUR)], 1); chuva = bp(r1, 900, 9000) * .5 + bp(r1, 250, 900) * .35; gt = np.zeros((N, 2))
for _ in range(900):
    i = int(rng.uniform(42, 47) * SR); f = rng.uniform(1800, 5200); gt[i:i + 500] += (np.sin(2 * np.pi * f * np.arange(500) / SR) * np.exp(-np.arange(500) / 70))[:, None] * rng.uniform(.02, .14) * np.array([rng.uniform(.3, 1), rng.uniform(.3, 1)])
o = np.interp(T, [42, 42.55, 43.35, 44.4, 44.7, 45.8], [.30, .32, .85, 1, 1, 0]); M['amb'] += (lp(chuva, 1500) * .16 * np.clip(1 - o, 0, 1)[:, None] * seg(42, 44.4, .02, .1)[:, None] + (chuva * .15 + gt * .5) * o[:, None] * seg(42, 47.1, .02, .01)[:, None])
put('sfx', wet(norm(bump(160, 66, .4, 10, 3) + bp(no(.4), 300, 2600) * dec(.4, 22)), HALL, .3), 42.0, .60); put('sfx', slide(.85, 300, 3000), 42.55, .24)
d7 = kv([[0, 0], [.9, 3.1], [1.5, 4.7], [2.4, 6.3]]); s7 = [42 + x for x in list(crossings(d7, 0, 1.0, 1.12, .4)) + list(crossings(d7, 1.1, 2.4, .62, .4))]; d8 = kv([[0, 0], [.55, .78], [.92, 1.12], [3, 1.14]]); s8 = [44.4 + x for x in crossings(d8, 0, .9, .56, .12)]; print('saguao', np.round(s7 + s8, 2))
for t in s7: put('sfx', wet(step(.6, 1.2, 1), HALL, .22), t, .50)
for t in s8: put('sfx', step(2.2, .9, 1), t, .50)
def sirene(d, f0=640, f1=1040, r=.62): t = tt(d); f = f0 + (f1 - f0) * (.5 - .5 * np.cos(2 * np.pi * r * t)); return norm(lp(np.tanh(1.6 * np.sin(2 * np.pi * np.cumsum(f) / SR)), 1900)) * env(d, 1.2, .4)
put('sfx', wet(sirene(4.0), HALL, .75), 43.1, .105, .6); put('sfx', wet(sirene(2.9, 690, 1120, .83), HALL, .8), 44.2, .06, .3)
for i, t in enumerate(np.arange(42.05, 44.3, .27)): put('voz', breath(.24, i % 2 == 0, .10), t, .28)
put('sfx', norm(bump(130, 55, .35, 12, 2.6) + bp(no(.35), 300, 2200) * dec(.35, 24)), 45.61, .62); put('sfx', norm(bp(no(.3), 1500, 7000) * dec(.3, 14)), 45.63, .16)
for t, i, d_, g in ((44.5, 1, .30, .34), (44.85, 0, .30, .34), (45.2, 1, .30, .36), (45.66, 0, .55, .42), (46.05, 1, .55, .30), (46.45, 0, .62, .34)): put('voz', breath(d_, bool(i), .22 if not i else .05, .96), t, g)
put('mus', pad(5.3, (110, 164.8, 220, 277.2, 329.6), 1.6, 1.0), 42.5, .42); put('mus', pad(3.4, (146.8, 220, 293.7, 370, 440), 1.2, .5, 2600), 44.7, .34)
def bird(f=3600): t = tt(.13); return np.sin(2 * np.pi * np.cumsum(f + 900 * np.sin(2 * np.pi * 9 * t)) / SR) * env(.13, .02, .06)
for t, f in ((46.0, 3500), (46.16, 3900), (46.33, 3600), (46.80, 4100), (46.94, 3800)): put('sfx', wet(bird(f), HALL, .5), t, .07, -.5)
# ---------- sinal: B pisca uma última vez e apaga
for m in M.values(): m *= (1 - seg(47.099, 60, .012, .01))[:, None]
M['amb'] += (hum * .030 * seg(47.1, 48.04, .01, .02))[:, None] + low * (.22 * seg(47.1, 48.6, .02, .3))[:, None]
for t, g in ((47.50, .28), (47.68, .26)): put('sfx', zap(.09), t, g)
put('sfx', norm(bp(no(.06), 500, 3500) * dec(.06, 60) + bump(180, 70, .06, 20)), 48.02, .62); put('susto', wet(boom(1.3, 46, 2.8), HALL, .3), 48.03, .62); put('mus', wet(strings(.7, (98, 103.8, 147), 1.6), HALL, .3), 47.35, .24)
put('sfx', wet(ding(1174, 1.0, 3.6, .004), HALL, .75), 48.72, .20)
# ---------- mix
G = dict(amb=.95, sfx=.92, voz=.80, mus=.72, susto=.84); X = hp(sum(M[k] * G[k] for k in M), 28); X *= (1 - seg(30.975, 31.9995, .001, .0004))[:, None]
g = float(sys.argv[2]) if len(sys.argv) > 2 else 1.0; X = X * g; k = .72; X = np.where(np.abs(X) > k, np.sign(X) * (k + (1 - k) * np.tanh((np.abs(X) - k) / (1 - k))), X) * .70 * np.clip((DUR - T) / .15, 0, 1)[:, None]
wavfile.write(sys.argv[1], SR, (np.clip(X, -1, 1) * 32767).astype(np.int16)); print('pico', round(20 * np.log10(np.abs(X).max()), 2))
def rms(a, b): x = X[int(a * SR):int(b * SR)]; return 20 * np.log10(np.sqrt((x ** 2).mean()) + 1e-9)
print(' '.join(f'{n}:{rms(a, b):.1f}' for n, a, b in (('corredor', 0, 5.8), ('entrada', 6, 9.8), ('descida', 9.9, 12.9), ('espelho', 13, 14.6), ('figura', 14.95, 16.2), ('imovel', 18, 21), ('garagem', 21, 26), ('vulto', 26.4, 27.8), ('corrida', 28, 30.9), ('SILENCIO', 31.01, 31.99), ('SUSTO', 32, 33), ('corte', 33.2, 34), ('fuga', 34, 35), ('escada', 35, 37.3), ('grade', 37.3, 39), ('corrimao', 39.1, 42), ('saguao', 42, 44.4), ('alivio', 44.4, 47), ('sinal', 47.1, 48.8), ('fim', 48.8, 49.7))))
