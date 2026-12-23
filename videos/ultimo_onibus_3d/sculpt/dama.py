"""Criatura: ~2,5 m, braços longos, rosto esticado, mandíbula com osso próprio."""
from sdf import *; from hand import *
H = np.array([0, 2.20, .02]); Hf = H.astype(F)
A = np.radians(76); DR = np.array([np.cos(A), -np.sin(A), 0]); SH = np.array([.165, 1.87, -.01]); EL = SH + DR * .50; WR = EL + DR * .52 + np.array([0, 0, .015])
B = [('root', -1, (0, 0, 0)), ('hips', 0, (0, 1.12, 0)), ('spine', 1, (0, 1.35, 0)), ('chest', 2, (0, 1.62, 0)), ('neck', 3, (0, 1.93, -.02)), ('neck2', 4, (0, 2.02, -.015)), ('head', 5, (0, 2.10, -.01)), ('jaw', 6, tuple(H + np.array([0, -.055, -.02]))), ('eyeL', 6, tuple(H + np.array([.034, .020, .062]))), ('eyeR', 6, tuple(H + np.array([-.034, .020, .062])))]
names = [b[0] for b in B]
def addb(n, par, pos): B.append((n, names.index(par), pos)); names.append(n)
HJ = {}; HL, LONG = .235, 1.75
for side, s in (('L', 1), ('R', -1)):
    M = np.array([s, 1, 1]); addb('clav' + side, 'chest', np.array([.05, 1.88, 0]) * M); addb('arm' + side, 'clav' + side, SH * M); addb('fore' + side, 'arm' + side, EL * M); addb(side + 'hand', 'fore' + side, WR * M)
    y = -DR * M; z = np.array([-np.sin(A) * s, -np.cos(A), 0]); z /= np.linalg.norm(z); x = np.cross(y, z); RH = np.stack([x, y, z], 1).astype(F); ts = 1 if (RH @ np.array([1, 0, 0]))[2] > 0 else -1
    J = hand_rig(ts, HL, LONG); JW = {k: RH @ J[k] + WR * M for k in J}; HJ[side] = (J, JW, RH, ts)
    for f in R0:
        for i in range(3): addb(f'{side}{f}{i+1}', side + 'hand' if i == 0 else f'{side}{f}{i}', JW[f'{f}{i+1}'])
    addb('thigh' + side, 'hips', np.array([.08, 1.08, 0]) * M); addb('shin' + side, 'thigh' + side, np.array([.09, .58, .01]) * M); addb('foot' + side, 'shin' + side, np.array([.095, .08, -.01]) * M); addb('toe' + side, 'foot' + side, np.array([.10, .03, .09]) * M)
m = Model('dama', B); PALE = np.array(hexc('c9cdc4'), F); mir = lambda p: np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)
# ---------- cabeça (coordenadas locais ao centro H)
def ymouth(x): return -.100 + 7.5 * x * x
def mouth(q): 
    w = np.stack([q[..., 0], q[..., 1] - ymouth(q[..., 0]), q[..., 2]], -1); return ellipsoid(w, (0, 0, .050), (.066, .0125, .075))
def head(p):
    p = p - Hf; q = mir(p)
    d = ellipsoid(p, (0, .062, -.018), (.090, .112, .108)); d = smin(d, ellipsoid(p, (0, -.035, .018), (.070, .150, .072)), .035)
    d = smin(d, capsule(q, (.052, -.085, -.005), (.0, -.188, .062), .026, .0165), .030)
    d = smin(d, capsule(q, (.012, .052, .088), (.056, .046, .066), .010, .011), .014); d = smin(d, ellipsoid(q, (.055, -.018, .058), (.022, .015, .024)), .016)
    d = smax(d, -ellipsoid(q, (.082, -.078, .056), (.034, .050, .042)), .026)
    d = smin(d, capsule(p, (0, .032, .086), (0, -.030, .102), .0065, .0095), .013); d = smax(d, -capsule(q, (.0055, -.040, .114), (.006, -.034, .092), .0032), .003)
    d = smax(d, -ellipsoid(q, (.034, .020, .092), (.0255, .0235, .040)), .010)
    d = smin(d, smax(np.abs(ellipsoid(np.stack([p[..., 0], p[..., 1] - ymouth(p[..., 0]), p[..., 2]], -1), (0, 0, .055), (.068, .0165, .050))) - .0016, .03 - p[..., 2], .004), .004)
    d = smax(d, -mouth(p), .004)
    ear = ellipsoid(q, (.090, -.010, -.022), (.010, .036, .019)); d = smin(d, smax(ear, -ellipsoid(q, (.100, -.008, -.016), (.007, .022, .011)), .005), .006)
    n = capsule(p, (0, -.34, -.045), (0, -.07, -.035), .039, .040); y = p[..., 1]; n = n - .0045 * np.maximum(0, np.cos(np.arctan2(p[..., 0], p[..., 2] + .04) * 7)) * ss(-.10, -.18, y)
    n = smin(n, capsule(q, (.040, -.07, -.035), (.012, -.33, -.005), .010, .010), .010)
    return smin(d, n, .016)
V, N, T = mesh(head, Hf + v(-.115, -.33, -.145), Hf + v(.115, .19, .135), .0034); p = V - Hf; x, y, z = p.T; q = mir(p); dm = mouth(p)
inside = (dm < .0035) & (z > -.05); sock = np.exp(-(((np.abs(x) - .034) / .034) ** 2 + ((y - .018) / .034) ** 2) ** 1.0) * (z > .02); lip = np.exp(-(dm / .010) ** 2) * (z > .03)
col = np.tile(PALE, (len(V), 1)); 
def mixc(c, k): 
    global col; col = col * (1 - k[:, None]) + np.array(hexc(c), F) * k[:, None]
hol = np.exp(-(((np.abs(x) - .070) / .022) ** 2 + ((y + .078) / .045) ** 2)) * (z > 0); mixc('6f6a72', .55 * hol); mixc('2a1c22', np.clip(sock * 1.45, 0, .97)); mixc('5a2227', .80 * lip); mixc('1a0507', inside * ss(.10, .055, z).astype(F) * .9 + inside * .1)
t = ymouth(np.abs(x)) - y; soft = .003 + .075 * np.maximum(ss(.046, .078, np.abs(x)), ss(.045, .0, z)); jw = ss(-soft, soft, t) * ss(-.055, .015, z) * ss(-.225, -.195, y + .25 * np.maximum(0, .02 - z) * 0)
nk = ss(-.10, -.20, y) * ss(.03, -.01, z); hd = np.clip(1 - jw, 0, 1)
bi = {b: names.index(b) for b in names}; n2 = ss(-.16, -.27, y); W = np.stack([jw, (1 - jw) * (1 - nk), (1 - jw) * nk * (1 - n2), (1 - jw) * nk * n2], -1).astype(F); W /= W.sum(-1, keepdims=True); I = np.tile(np.array([bi['jaw'], bi['head'], bi['neck2'], bi['neck']], np.uint8), (len(V), 1))
m.add('head', V, N, T, col, 1.0, I, W, kind='head')
# olhos
for S, s in (('L', 1), ('R', -1)):
    c = (H + np.array([.034 * s, .020, .062])).astype(F); V, N, T = mesh(lambda p: length(p - c) - .0215, c - .026, c + .026, .0024); si = np.zeros((len(V), 4), np.uint8); si[:, 0] = bi['eye' + S]; sw = np.zeros((len(V), 4), F); sw[:, 0] = 1
    m.add('eye' + S, V, N, T, hexc('e9e6d8'), 3.0, si, sw, kind='eye', center=[float(a) for a in c])
# dentes: finos, compridos, irregulares
rng = np.random.default_rng(5)
for jaw in (0, 1):
    P = []
    for i in range(11):
        xx = (i - 5) * .0088 + rng.uniform(-.0012, .0012); zz = .094 - 6.5 * xx * xx + rng.uniform(-.001, .001) - .006 * jaw; y0 = ymouth(xx) + (.012 if not jaw else -.012); L = rng.uniform(.016, .027) * (1 - .3 * abs(xx) / .055) * (.85 if jaw else 1)
        P.append(((xx, y0, zz), (xx + rng.uniform(-.002, .002), y0 + (-L if not jaw else L), zz + .002), rng.uniform(.0036, .0046)))
    def teeth(p):
        p = p - Hf; d = np.full(p.shape[:-1], 9., F)
        for a, b, r in P: d = np.minimum(d, capsule(p, a, b, r, r * .38))
        return smin(d, capsule(p, (-.045, ymouth(.045) + (.016 if not jaw else -.016), .078), (.045, ymouth(.045) + (.016 if not jaw else -.016), .078), .001), .001)
    V, N, T = mesh(teeth, Hf + v(-.07, -.16, .03), Hf + v(.07, -.04, .115), .0019); si = np.zeros((len(V), 4), np.uint8); si[:, 0] = bi['jaw' if jaw else 'head']; sw = np.zeros((len(V), 4), F); sw[:, 0] = 1
    yy = (V - Hf)[:, 1] - ymouth((V - Hf)[:, 0]); g = np.clip(np.abs(yy) / .014, 0, 1)[:, None]; col = np.array(hexc('d8cfae'), F) * (1 - .55 * g * (np.sign(yy)[:, None] == (1 if not jaw else -1))) ; m.add('teeth' + 'UL'[jaw], V, N, T, col, 4.0, si, sw, kind='teeth')
# ---------- tronco + braços
def arms(q):
    d = capsule(q, SH, EL, .034, .026); d = smin(d, length(q - EL.astype(F)) - .032, .02); d = smin(d, capsule(q, EL, WR, .027, .021), .02)
    return smin(d, capsule(q, SH + np.array([-.02, .01, 0]), SH + np.array([.0, -.01, 0]), .037), .03)
def body(p):
    q = mir(p); y = p[..., 1]; d = ellipsoid(p, (0, 1.70, -.005), (.150, .22, .092)); d = smin(d, capsule(q, (.03, 1.89, .02), (.150, 1.885, -.005), .020, .024), .035); d = smin(d, arms(q), .035)
    d = smin(d, capsule(p, (0, 1.84, -.022), (0, 1.94, -.022), .044, .040), .03); d = smin(d, capsule(q, (.030, 1.885, .030), (.135, 1.895, .018), .0085, .008), .012)
    return d - .0028 * np.sin(y * 170) * ss(1.60, 1.70, y) * ss(1.88, 1.80, y) * (q[..., 0] < .13) * ss(0, .03, p[..., 2])
V, N, T = mesh(body, (-.46, .80, -.13), (.46, 1.98, .12), .0062); q = mir(V); segs = {'hips': ((0, 1.1, 0), (0, 1.2, 0)), 'spine': ((0, 1.35, 0), (0, 1.55, 0)), 'chest': ((-.03, 1.64, 0), (.03, 1.84, 0)), 'neck': ((0, 1.93, -.02), (0, 2.0, -.02))}
for S, s in (('L', 1), ('R', -1)): M = np.array([s, 1, 1]); segs['clav' + S] = ((.06 * s, 1.86, 0), (.13 * s, 1.87, 0)); segs['arm' + S] = ((SH + DR * .02) * M, EL * M); segs['fore' + S] = (EL * M, WR * M)
si, sw = skin(V, names, segs, .02, {'chest': -.03, 'spine': -.03}); m.add('body', V, N, T, PALE * .93, 1.0, si, sw, kind='skinbody')
# mãos
for S, s in (('L', 1), ('R', -1)):
    M = np.array([s, 1, 1]); J, JW, RH, ts = HJ[S]; W_ = (WR * M).astype(F); f = lambda p: hand_sdf((p - W_) @ RH, J, ts, HL, .74, .30, .020); c = W_ + RH @ v(0, -.15, 0)
    V, N, T = mesh(f, c - .22, c + .22, .0040); L_ = (V - W_) @ RH; col = np.tile(PALE, (len(V), 1)); k = ss(-.17, -.30, L_[:, 1])[:, None] * .75; col = col * (1 - k) + np.array(hexc('4a3e46'), F) * k
    segs = {k_: (RH @ np.asarray(a) + W_, RH @ np.asarray(b) + W_) for k_, (a, b) in hand_segs(J, S).items()}; segs['fore' + S] = (W_ + RH @ v(0, .12, 0), W_ + RH @ v(0, .015, 0)); si, sw = skin(V, names, segs, .006, {S + 'hand': -.012})
    m.add('hand' + S, V, N, T, col, 1.0, si, sw, kind='hand', handR=[float(z) for z in RH.reshape(-1)], handO=[float(z) for z in W_], side=ts)
# ---------- vestido encharcado e rasgado
def gown(p):
    q = mir(p); y = p[..., 1]; t = np.clip((1.90 - y) / 1.86, 0, 1); a = np.arctan2(p[..., 0], p[..., 2]); rx = np.interp(t, [0, .10, .30, .45, 1], [.150, .168, .140, .165, .250]).astype(F); rz = np.interp(t, [0, .10, .30, .45, 1], [.075, .108, .100, .125, .200]).astype(F)
    fold = (.004 + .022 * ss(.25, 1, t)) * np.sin(a * 9 + np.sin(y * 3) * 1.2 + snoise(p, (3, 2, 3)) * 1.5); k = np.sqrt((p[..., 0] / rx) ** 2 + (p[..., 2] / rz) ** 2 + 1e-9); d = (k - 1) * np.minimum(rx, rz) * .85 - fold
    d = np.abs(d + .004) - .005; d = smax(d, y - (1.80 + .035 * np.cos(a * 2) - .02 * np.cos(a)), .006); hem = .10 + .09 * np.sin(a * 13) * np.sin(a * 5 + 1) + .05 * snoise(p, (22, 0, 22)); d = smax(d, hem - y, .006)
    arm = capsule(q, SH + np.array([.03, .02, 0]), SH + DR * .22, .062, .052); return smax(d, -arm, .008)
V, N, T = mesh(gown, (-.31, .0, -.27), (.31, 1.86, .27), .0105); segs = {'hips': ((0, .9, 0), (0, 1.2, 0)), 'spine': ((0, 1.35, 0), (0, 1.5, 0)), 'chest': ((0, 1.62, 0), (0, 1.85, 0))}
for S, s in (('L', 1), ('R', -1)): M = np.array([s, 1, 1]); segs['thigh' + S] = (np.array([.09, .90, 0]) * M, np.array([.10, .58, .0]) * M); segs['shin' + S] = (np.array([.10, .58, 0]) * M, np.array([.10, .10, 0]) * M)
si, sw = skin(V, names, segs, .06, {'hips': -.02}); g = ss(.8, .05, V[:, 1])[:, None]; col = np.array(hexc('3a3b42'), F) * (1 - .45 * g) * (1 - .22 * ss(0, 1, snoise(V, (7, 3, 7))))[:, None]; m.add('gown', V, N, T, col, 6.0, si, sw, kind='cloth')
# pés
def feet(p): q = mir(p); d = capsule(q, (.095, .30, -.01), (.095, .07, -.015), .028, .024); return smin(d, capsule(q, (.095, .035, -.02), (.108, .022, .13), .026, .017), .02)
V, N, T = mesh(feet, (-.15, -.01, -.07), (.15, .32, .17), .006); si, sw = skin(V, names, {'shinL': ((.09, .5, 0), (.095, .1, 0)), 'shinR': ((-.09, .5, 0), (-.095, .1, 0)), 'footL': ((.095, .04, 0), (.10, .02, .1)), 'footR': ((-.095, .04, 0), (-.10, .02, .1))}, .01); m.add('feet', V, N, T, PALE * .8, 1.0, si, sw, kind='skinbody')
m.save('assets')
