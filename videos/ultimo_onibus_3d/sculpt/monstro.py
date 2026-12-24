"""Monstro de "O Elevador": ~2,45 m, magro, cinza-escuro, máscara pálida sem traços, braços muito longos presos aos ombros."""
from sdf import *; from hand import *
H = np.array([0, 2.29, .02]); Hf = H.astype(F)
A = np.radians(80); DR = np.array([np.cos(A), -np.sin(A), 0]); SH = np.array([.185, 1.955, -.01]); EL = SH + DR * .60; WR = EL + DR * .62 + np.array([0, 0, .02])
B = [('root', -1, (0, 0, 0)), ('hips', 0, (0, 1.19, 0)), ('spine', 1, (0, 1.40, 0)), ('chest', 2, (0, 1.68, 0)), ('neck', 3, (0, 2.00, -.02)), ('neck2', 4, (0, 2.09, -.015)), ('head', 5, (0, 2.18, -.01))]
names = [b[0] for b in B]
def addb(n, par, pos): B.append((n, names.index(par), pos)); names.append(n)
HJ = {}; HL, LONG = .235, 1.85; TH, SHN, FT, TO = np.array([.085, 1.15, 0]), np.array([.095, .64, .015]), np.array([.10, .095, -.015]), np.array([.105, .03, .10])
for side, s in (('L', 1), ('R', -1)):
    M = np.array([s, 1, 1]); addb('clav' + side, 'chest', np.array([.05, 1.965, 0]) * M); addb('arm' + side, 'clav' + side, SH * M); addb('fore' + side, 'arm' + side, EL * M); addb(side + 'hand', 'fore' + side, WR * M)
    y = -DR * M; z = np.array([-np.sin(A) * s, -np.cos(A), 0]); z /= np.linalg.norm(z); x = np.cross(y, z); RH = np.stack([x, y, z], 1).astype(F); ts = 1 if (RH @ np.array([1, 0, 0]))[2] > 0 else -1
    J = hand_rig(ts, HL, LONG); JW = {k: RH @ J[k] + WR * M for k in J}; HJ[side] = (J, JW, RH, ts)
    for f in R0:
        for i in range(3): addb(f'{side}{f}{i+1}', side + 'hand' if i == 0 else f'{side}{f}{i}', JW[f'{f}{i+1}'])
    addb('thigh' + side, 'hips', TH * M); addb('shin' + side, 'thigh' + side, SHN * M); addb('foot' + side, 'shin' + side, FT * M); addb('toe' + side, 'foot' + side, TO * M)
bi = {b: names.index(b) for b in names}
m = Model('monstro', B); GREY = np.array(hexc('4b4e56'), F); PALE = np.array(hexc('e6e3d8'), F); mir = lambda p: np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)
def one(V, b): si = np.zeros((len(V), 4), np.uint8); si[:, 0] = bi[b]; sw = np.zeros((len(V), 4), F); sw[:, 0] = 1; return si, sw
# ---------- crânio escuro + pescoço
def skull(p):
    p = p - Hf; q = mir(p); d = ellipsoid(p, (0, .035, -.030), (.086, .128, .100)); d = smin(d, ellipsoid(p, (0, -.075, .000), (.062, .080, .070)), .03)
    n = capsule(p, (0, -.36, -.045), (0, -.08, -.035), .044, .036); n = smin(n, capsule(q, (.042, -.09, -.03), (.014, -.33, -.004), .010, .010), .010); n = n - .0035 * np.cos(p[..., 1] * 150) * ss(-.02, -.05, p[..., 2])
    return smin(d, n, .022)
V, N, T = mesh(skull, Hf + v(-.11, -.35, -.15), Hf + v(.11, .19, .10), .0042); y = (V - Hf)[:, 1]; nk = ss(-.08, -.16, y); n2 = ss(-.16, -.27, y)
W = np.stack([1 - nk, nk * (1 - n2), nk * n2, 0 * nk], -1).astype(F); I = np.tile(np.array([bi['head'], bi['neck2'], bi['neck'], 0], np.uint8), (len(V), 1)); m.add('skull', V, N, T, GREY * .72, 1.0, I, W, kind='skin')
# ---------- máscara: casca lisa, sem traços
def mask(p):
    p = p - Hf; o = lambda g: smin(ellipsoid(p, (0, .022, -.012), (.0935 + g, .142 + g, .116 + g)), ellipsoid(p, (0, -.070, .012), (.070 + g, .118 + g, .092 + g)), .045)
    d = smax(o(0.), -o(-.0075), .003); return smax(d, (-.004 - .10 * np.abs(p[..., 1] + .02)) - p[..., 2], .004)
V, N, T = mesh(mask, Hf + v(-.115, -.215, -.05), Hf + v(.115, .185, .125), .0030); p = V - Hf; k = np.clip(ss(.05, -.03, p[:, 2]) * .45 + ss(-.02, -.22, p[:, 1]) * .10, 0, .85)[:, None]
si, sw = one(V, 'head'); m.add('mask', V, N, T, np.tile(PALE, (len(V), 1)) * (1 - k) + np.array(hexc('4a4650'), F) * k, 3.0, si, sw, kind='mask')
# ---------- corpo: costelas, ombros largos e membros finos
def arms(q):
    d = capsule(q, SH, EL, .037, .025); d = smin(d, length(q - EL.astype(F)) - .031, .02); d = smin(d, capsule(q, EL, WR, .027, .019), .02)
    return smin(d, capsule(q, (.05, 1.955, 0), SH, .034, .040), .035)
def legs(q):
    d = capsule(q, TH, SHN, .056, .034); d = smin(d, length(q - SHN.astype(F)) - .040, .025); d = smin(d, capsule(q, SHN + np.array([0, 0, -.012]), FT, .036, .021), .02)
    d = smin(d, capsule(q, (.10, .045, -.035), (.108, .024, .10), .028, .019), .02); return smin(d, capsule(q, (.108, .022, .08), (.112, .016, .165), .017, .010), .02)
def body(p):
    q = mir(p); y = p[..., 1]; d = ellipsoid(p, (0, 1.78, -.010), (.160, .235, .100)); d = smin(d, ellipsoid(p, (0, 1.42, -.004), (.090, .22, .064)), .06); d = smin(d, ellipsoid(q, (.050, 1.19, -.004), (.078, .095, .074)), .05)
    d = smin(d, arms(q), .03); d = smin(d, legs(q), .035); d = smin(d, capsule(p, (0, 1.90, -.022), (0, 2.03, -.022), .050, .042), .03); d = smin(d, capsule(q, (.030, 1.965, .032), (.150, 1.975, .018), .010, .009), .014)
    d = d - .0036 * np.sin(y * 150 + q[..., 0] * 14) * ss(1.60, 1.70, y) * ss(1.94, 1.86, y) * (q[..., 0] < .15) ; return d - .005 * np.cos(y * 88) * ss(-.03, -.07, p[..., 2]) * np.exp(-(q[..., 0] / .020) ** 2) * ss(1.2, 1.3, y)
V, N, T = mesh(body, (-.46, -.01, -.14), (.46, 2.06, .20), .0072); segs = {'hips': ((-.04, 1.18, 0), (.04, 1.24, 0)), 'spine': ((0, 1.38, 0), (0, 1.58, 0)), 'chest': ((-.03, 1.70, 0), (.03, 1.92, 0)), 'neck': ((0, 2.01, -.02), (0, 2.08, -.02))}
for S, s in (('L', 1), ('R', -1)):
    M = np.array([s, 1, 1]); segs['clav' + S] = ((.06 * s, 1.95, 0), (.14 * s, 1.955, 0)); segs['arm' + S] = ((SH + DR * .02) * M, EL * M); segs['fore' + S] = (EL * M, WR * M); segs['thigh' + S] = ((TH + np.array([0, -.05, 0])) * M, SHN * M); segs['shin' + S] = (SHN * M, FT * M); segs['foot' + S] = ((FT + np.array([0, -.04, 0])) * M, TO * M); segs['toe' + S] = ((TO + np.array([0, 0, .015])) * M, (TO + np.array([0, -.01, .06])) * M)
si, sw = skin(V, names, segs, .02, {'chest': -.03, 'spine': -.03}); g = (.80 + .20 * ss(.2, 1.9, V[:, 1]))[:, None]; m.add('body', V, N, T, GREY * g, 1.0, si, sw, kind='skin')
for S, s in (('L', 1), ('R', -1)):
    M = np.array([s, 1, 1]); J, JW, RH, ts = HJ[S]; W_ = (WR * M).astype(F); f = lambda p: hand_sdf((p - W_) @ RH, J, ts, HL, .70, .28, .018); c = W_ + RH @ v(0, -.16, 0)
    V, N, T = mesh(f, c - .24, c + .24, .0044); L_ = (V - W_) @ RH; k = ss(-.17, -.32, L_[:, 1])[:, None] * .6; col = np.tile(GREY, (len(V), 1)) * (1 - k) + np.array(hexc('1d1c22'), F) * k
    segs = {k_: (RH @ np.asarray(a) + W_, RH @ np.asarray(b) + W_) for k_, (a, b) in hand_segs(J, S).items()}; segs['fore' + S] = (W_ + RH @ v(0, .12, 0), W_ + RH @ v(0, .015, 0)); si, sw = skin(V, names, segs, .006, {S + 'hand': -.012})
    m.add('hand' + S, V, N, T, col, 1.0, si, sw, kind='hand', handR=[float(z) for z in RH.reshape(-1)], handO=[float(z) for z in W_], side=ts)
m.save('assets')
