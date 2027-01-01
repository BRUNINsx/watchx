"""Brasa e Trovão: personagens originais. Uso: python3 sculpt/lutadoras.py (da raiz do vídeo)"""
import sys; sys.path.insert(0, 'sculpt')
from sdf import *; from hand import *
A = np.radians(52); DR = np.array([np.cos(A), -np.sin(A), 0])
SH = np.array([.150, 1.262, -.005]); EL = SH + DR * .245 + np.array([0, 0, -.004]); WR = EL + DR * .232 + np.array([0, 0, .012])
HP = np.array([.082, .86, 0]); KN = np.array([.094, .47, .012]); AN = np.array([.100, .092, -.012]); TO = np.array([.112, .03, .085])
mir = lambda p: np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)
def skeleton():
    B = [('root', -1, (0, 0, 0)), ('hips', 0, (0, .89, 0)), ('spine', 1, (0, .99, -.004)), ('chest', 2, (0, 1.13, -.006)), ('neck', 3, (0, 1.325, -.008)), ('head', 4, (0, 1.395, .004))]
    names = [b[0] for b in B]; HJ = {}
    def addb(n, par, pos): B.append((n, names.index(par), pos)); names.append(n)
    for side, s in (('L', 1), ('R', -1)):
        M = np.array([s, 1, 1]); addb('clav' + side, 'chest', np.array([.045, 1.275, -.005]) * M); addb('arm' + side, 'clav' + side, SH * M); addb('fore' + side, 'arm' + side, EL * M); addb(side + 'hand', 'fore' + side, WR * M)
        y = -DR * M; z = np.array([-np.sin(A) * s, -np.cos(A), 0]); z = z / np.linalg.norm(z); x = np.cross(y, z); RH = np.stack([x, y, z], 1).astype(F)
        ts = 1 if (RH @ np.array([1, 0, 0]))[2] > 0 else -1; J = hand_rig(ts, .158); JW = {k: RH @ J[k] + WR * M for k in J}; HJ[side] = (J, JW, RH, ts)
        for f in R0:
            for i in range(3): addb(f'{side}{f}{i+1}', side + 'hand' if i == 0 else f'{side}{f}{i}', JW[f'{f}{i+1}'])
        addb('thigh' + side, 'hips', HP * M); addb('shin' + side, 'thigh' + side, KN * M); addb('foot' + side, 'shin' + side, AN * M); addb('toe' + side, 'foot' + side, TO * M)
    return B, names, HJ
def arm(q, k=1.0):
    mid = (SH + EL) / 2; d = capsule(q, SH, EL, .047 * k, .037 * k); d = smin(d, ellipsoid(q, SH + np.array([.008, -.012, 0]), (.054 * k, .060 * k, .054 * k)), .02)
    d = smin(d, ellipsoid(q, mid + np.array([.004, 0, .012]), (.040 * k, .070 * k, .046 * k)), .02); fm = EL + (WR - EL) * .30
    return smin(d, smin(capsule(q, EL, WR, .037 * k, .025 * k), ellipsoid(q, fm, (.040 * k, .062 * k, .042 * k)), .02), .018)
def torso(p, q):
    d = ellipsoid(p, (0, 1.165, -.008), (.128, .165, .092)); d = smin(d, capsule(p, (0, 1.10, 0), (0, .95, 0), .098, .100) + .010, .05)
    d = smin(d, ellipsoid(p, (0, .885, -.008), (.142, .095, .104)), .05); d = smin(d, capsule(q, (.03, 1.285, -.012), SH, .046, .042), .04)
    d = smin(d, ellipsoid(q, (.054, 1.168, .052), (.060, .058, .048)), .035); return smin(d, capsule(p, (0, 1.26, -.012), (0, 1.36, -.008), .056, .047), .03)
def folds(p, a=1.0): n = snoise(p, (7, 9, 7)); return .0022 * a * np.sin(p[..., 1] * 70 + n * 5 + p[..., 0] * 9)
def head(p):
    q = mir(p); d = ellipsoid(p, (0, 1.545, -.012), (.098, .106, .110)); d = smin(d, ellipsoid(p, (0, 1.503, .016), (.084, .098, .084)), .02)
    d = smin(d, capsule(q, (.024, 1.450, .030), (0, 1.418, .060), .040, .017), .028); d = smin(d, ellipsoid(q, (.045, 1.484, .050), (.029, .024, .029)), .022)
    d = smax(d, -ellipsoid(q, (.040, 1.514, .118), (.032, .024, .022)), .020); d = smin(d, capsule(p, (0, 1.515, .092), (0, 1.480, .106), .0042, .0075), .012)
    d = smin(d, ellipsoid(p, (0, 1.450, .081), (.019, .010, .010)), .010); ear = ellipsoid(q, (.099, 1.507, -.016), (.012, .030, .020)); ear = smax(ear, -ellipsoid(q, (.111, 1.509, -.008), (.009, .020, .012)), .006); d = smin(d, ear, .007)
    return smin(d, capsule(p, (0, 1.28, -.012), (0, 1.42, -.008), .047, .043), .018)
def build(name, c):
    B, names, HJ = skeleton(); m = Model(name, B); h = .0062; C = {k: np.array(hexc(v_), F) for k, v_ in c.items() if isinstance(v_, str)}; br = name == 'brasa'
    arms = {}
    for S, s in (('L', 1), ('R', -1)):
        M = np.array([s, 1, 1]); arms['clav' + S] = ((.06 * s, 1.27, 0), (.12 * s, 1.265, 0)); arms['arm' + S] = ((SH + DR * .03) * M, EL * M); arms['fore' + S] = (EL * M, WR * M)
    tr = {'hips': ((-.05, .88, 0), (.05, .88, 0)), 'spine': ((0, .96, 0), (0, 1.05, 0)), 'chest': ((0, 1.12, 0), (0, 1.25, 0)), 'neck': ((0, 1.33, 0), (0, 1.36, 0))}
    bias = {'hips': -.03, 'spine': -.03, 'chest': -.03}
    # corpo + braços
    k = 1.0 if br else 1.10
    def body(p):
        q = mir(p); d = smin(torso(p, q), arm(q, k), .03)
        if br: return d
        d = d - folds(p, .8); return smin(d, capsule(q, WR - DR * .075, WR - DR * .02, .040, .044), .006)      # luva isolante
    V, N, T = mesh(body, (-.50, .78, -.16), (.50, 1.40, .16), h); q = mir(V); x, y, z = V.T; t = (q - SH.astype(F)) @ DR.astype(F)
    if br:
        cloth = (q[:, 0] < .118 - .25 * np.maximum(y - 1.20, 0)) & (y < 1.285 - .9 * np.clip(.07 - q[:, 0], 0, 1) * (z > 0)); wrap = (t > .335) & (q[:, 0] > .28); mask = cloth | wrap; col = np.where(cloth[:, None], C['top'], np.where(wrap[:, None], C['wrap'], C['skin']))
        burn = ss(.10, .45, snoise(V, (16, 16, 16)) + .3 * snoise(V, (40, 40, 40))) * ss(.10, .16, t) * (x < 0) * ~mask; col = col * (1 - .55 * burn[:, None]) + np.array(hexc('8f3f2e'), F) * .55 * burn[:, None]   # queimadura no braço direito
        col[wrap] *= (.92 + .08 * np.sign(np.sin(t[wrap] * 330)))[:, None]
    else:
        glove = (t > .385) & (q[:, 0] > .28); stripe = (np.abs(np.abs(q[:, 2] + .0) - .0) < .012) & (t > .02) & (q[:, 0] > .17) & ~glove & (y < 1.5); yoke = y > 1.262 - .25 * q[:, 0]; mask = glove | stripe | yoke
        col = np.where(glove[:, None], C['glove'], np.where(stripe[:, None], C['trim'], np.where(yoke[:, None], C['dark'], C['suit'])))
    si, sw = skin(V, names, {**tr, **arms}, .020, bias); m.add('body', V, N, T, col, 1 + seam(T, mask, 2), si, sw, kind='body', seam=1)
    # calça
    def pants(p):
        q = mir(p); w = .012 if br else 0; d = ellipsoid(p, (0, .875, -.008), (.147, .098, .109)); leg = capsule(q, HP, KN, .084 + w * .4, .057 + w); leg = smin(leg, ellipsoid(q, (.092, .36, -.016), (.052 + w, .12, .054 + w)), .03); leg = smin(leg, capsule(q, KN, AN + np.array([0, .10, 0]), .054 + w, .044 + w), .02)
        d = smin(d, leg, .028) - folds(q, 1.5 if br else .6); kp = ellipsoid(q, KN + np.array([0, .005, .038]), (.046, .060, .028)); d = smin(d, kp, .004)
        return smax(d, .16 - p[..., 1], .01)
    V, N, T = mesh(pants, (-.22, .14, -.15), (.22, .985, .15), h); q = mir(V); kn = ellipsoid(q, KN + np.array([0, .005, .038]), (.046, .060, .028)) < .002; st = (np.abs(q[:, 2] + .004) < .010) & (q[:, 0] > .13) & (not br); belt = (V[:, 1] > .928) & (V[:, 1] < .962)
    col = np.where((kn | belt)[:, None], C['dark'], np.where(st[:, None], C['trim'], C['pants'])); legs = {'hips': tr['hips'], 'spine': tr['spine']}
    for S, s in (('L', 1), ('R', -1)): M = np.array([s, 1, 1]); legs['thigh' + S] = ((HP - np.array([-.01, .05, 0])) * M, KN * M); legs['shin' + S] = (KN * M, AN * M)
    si, sw = skin(V, names, legs, .020, {'hips': -.03}); m.add('pants', V, N, T, col, 4 + seam(T, kn | st | belt, 2), si, sw, kind='cloth', seam=1)
    # botas
    for S, s in (('L', 1), ('R', -1)):
        M = np.array([s, 1, 1]); Cc = v(.103 * s, 0, 0); yaw = rot(0, 8 * s, 0); top = .27 if br else .36
        def boot(p):
            q = local(p, Cc, yaw); x, y, z = q.T if q.ndim == 2 else np.moveaxis(q, -1, 0); hw = np.interp(z, [-.085, -.04, .03, .09, .14, .165], [.030, .036, .039, .045, .038, .012]).astype(F); foot = np.maximum(np.abs(x) - hw, np.abs(z - .037) - .128)
            tp = np.interp(z, [-.09, -.03, .03, .08, .12, .16], [.12, .13, .115, .080, .064, .045]).astype(F); up = smax(smax(foot, y - tp, .03), .02 - y, .004); shaft = smax(capsule(q, (0, .09, -.022), (0, .42, -.016), .050, .064), y - top, .008); d = smin(up, shaft, .03)
            for yy in ((.14, .20) if br else (.33,)): d = smin(d, smax(capsule(q, (0, .09, -.022), (0, .42, -.016), .056, .070), np.abs(y - yy) - .011, .003), .002)
            return smin(d, smax(foot - .005, np.abs(y - .018) - .018, .006), .002)
        V, N, T = mesh(boot, (.103 * s - .09, -.004, -.12), (.103 * s + .09, top + .02, .185), .0045); y = V[:, 1]; sole = y < .036; bu = np.zeros(len(V), bool)
        for yy in ((.14, .20) if br else (.33,)): bu |= np.abs(y - yy) < .012
        col = np.where(sole[:, None], C['dark'] * .6, np.where(bu[:, None], C['trim'] if not br else C['dark'], C['boot'])); si, sw = skin(V, names, {'shin' + S: (KN * M, (AN + np.array([0, .10, 0])) * M), 'foot' + S: (AN * M, np.array([.106, .02, .04]) * M), 'toe' + S: (np.array([.116, .02, .115]) * M, np.array([.124, .02, .16]) * M)}, .015)
        m.add('boot' + S, V, N, T, col, 5 + seam(T, sole | bu, 2), si, sw, kind='cloth', seam=1)
    # mãos
    for S, s in (('L', 1), ('R', -1)):
        M = np.array([s, 1, 1]); J, JW, RH, ts = HJ[S]; W = (WR * M).astype(F); f = lambda p: hand_sdf((p - W) @ RH, J, ts, .158) - (0 if br else .0015); c_ = W + RH @ v(0, -.07, 0); V, N, T = mesh(f, c_ - .125, c_ + .125, .0032); L_ = (V - W) @ RH
        base = np.tile(C['skin'] if br else C['glove'], (len(V), 1)); wr = (L_[:, 1] > -.050) & br; col = np.where(wr[:, None], C['wrap'], base)
        segs = {k_: (RH @ np.asarray(a) + W, RH @ np.asarray(b) + W) for k_, (a, b) in hand_segs(J, S).items()}; segs['fore' + S] = (W + RH @ v(0, .10, 0), W + RH @ v(0, .015, 0)); si, sw = skin(V, names, segs, .0045, {S + 'hand': -.010})
        m.add('hand' + S, V, N, T, col, 6 + seam(T, wr, 2), si, sw, kind='skin', seam=1, handR=[float(a) for a in RH.reshape(-1)], handO=[float(a) for a in W], side=ts)
    # cabeça e base do cabelo
    V, N, T = mesh(head, (-.13, 1.27, -.14), (.13, 1.67, .13), .0040); x, y, z = V.T; col = np.tile(C['skin'], (len(V), 1)); bl = np.exp(-(((np.abs(x) - .056) / .020) ** 2 + ((y - 1.470) / .013) ** 2)) * (z > 0) * .22; col = col * (1 - bl[:, None]) + np.array(hexc('c2533f'), F) * bl[:, None]
    hs = {'head': ((0, 1.45, 0), (0, 1.60, 0)), 'neck': ((0, 1.30, 0), (0, 1.375, 0)), 'chest': ((0, 1.1, 0), (0, 1.27, 0))}; si, sw = skin(V, names, hs, .016, {'head': -.02}); m.add('head', V, N, T, col, 7.0, si, sw, kind='face')
    g = .004 if br else .014
    def cap(p):
        q = mir(p); d = ellipsoid(p, (0, 1.547, -.014), (.099 + g, .107 + g, .111 + g)); d = smax(d, -ellipsoid(p, (0, 1.478, .10), (.094, .108, .125)), .010); d = smax(d, -ellipsoid(q, (.12, 1.497, -.004), (.035, .032, .030)), .008); return smax(d, 1.452 - p[..., 1] + .20 * (p[..., 2] + .08), .012)
    V, N, T = mesh(cap, (-.135, 1.42, -.155), (.135, 1.69, .115), .0048); si, sw = skin(V, names, {'head': hs['head']}); m.add('haircap', V, N, T, C['cap'], 8.0, si, sw, kind='hair')
    m.save('assets')
P = dict(brasa=dict(skin='b9754c', top='34323a', wrap='d8c6a4', pants='5b5046', dark='2b2422', boot='6a3c26', cap='3a2220', trim='a06a3a'),
         trovao=dict(skin='f0c9a8', wrap='3b3f4c', suit='27386b', glove='3b3f4c', trim='37d0e6', dark='161d38', pants='27386b', boot='4a5068', cap='17203c'))
build(sys.argv[1], P[sys.argv[1]])
