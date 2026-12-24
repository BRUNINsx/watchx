from sdf import *; from hand import *
A = np.radians(52); DR = np.array([np.cos(A), -np.sin(A), 0])
SH = np.array([.158, 1.262, -.005]); EL = SH + DR * .235 + np.array([0, 0, -.004]); WR = EL + DR * .225 + np.array([0, 0, .012])
HP = np.array([.082, .84, 0]); KN = np.array([.098, .465, .012]); AN = np.array([.106, .092, -.012]); TO = np.array([.118, .03, .085])
B = [('root', -1, (0, 0, 0)), ('hips', 0, (0, .87, 0)), ('spine', 1, (0, .99, -.004)), ('chest', 2, (0, 1.13, -.006)), ('neck', 3, (0, 1.325, -.008)), ('head', 4, (0, 1.395, .004)), ('hood', 3, (0, 1.30, -.06))]
names = [b[0] for b in B]
def addb(n, par, pos): B.append((n, names.index(par), pos)); names.append(n)
HJ = {}
for side, s in (('L', 1), ('R', -1)):
    M = np.array([s, 1, 1])
    addb('clav' + side, 'chest', np.array([.045, 1.275, -.005]) * M); addb('arm' + side, 'clav' + side, SH * M); addb('fore' + side, 'arm' + side, EL * M); addb(side + 'hand', 'fore' + side, WR * M)
    # base da mão: -y da mão alinhado ao antebraço; palma virada para trás/dentro
    y = -DR * M; z = np.array([-np.sin(A) * s, -np.cos(A), 0]) * 1.0; z = z / np.linalg.norm(z)   # normal da palma: para o corpo
    x = np.cross(y, z); RH = np.stack([x, y, z], 1).astype(F)      # colunas = eixos da mão no mundo
    ts = 1 if (RH @ np.array([1, 0, 0]))[2] > 0 else -1            # polegar para a frente (+z)
    J = hand_rig(ts); JW = {k: RH @ J[k] + WR * M for k in J}; HJ[side] = (J, JW, RH, ts)
    for f in R0:
        for i in range(3): addb(f'{side}{f}{i+1}', side + 'hand' if i == 0 else f'{side}{f}{i}', JW[f'{f}{i+1}'])
    addb('thigh' + side, 'hips', HP * M); addb('shin' + side, 'thigh' + side, KN * M); addb('foot' + side, 'shin' + side, AN * M); addb('toe' + side, 'foot' + side, TO * M)
m = Model('lucas', B)
TEAL, TEAL_D, PAN, PAN_D, SKIN_, WHITE, BLK, BAG = [hexc(h) for h in ('23717c', '1b5a66', '4b4b52', '3e3e45', 'e6b48c', 'eceae6', '222228', '2a2a30')]
mir = lambda p: np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)

# ================= moletom =================
def sleeve(q):
    d = capsule(q, SH + np.array([-.02, .0, 0]), EL, .070, .060); d = smin(d, capsule(q, EL, WR - DR * .035, .060, .055), .03)
    t = (q - SH.astype(F)) @ DR.astype(F); L = .46
    pf = np.exp(-((t - .392) / .032) ** 2) * .010; d = d - pf                      # tecido acumulado antes do punho
    n = snoise(q, (15, 15, 9)); ring = np.sin(t * 95 + n * 3.2 + np.arctan2(q[..., 2], q[..., 0] - .3) * 1.0)
    amp = .0035 * np.exp(-((t - .235) / .06) ** 2) + .0040 * np.exp(-((t - .37) / .05) ** 2) + .0012
    d = d - amp * ring
    cuff = capsule(q, WR - DR * .050, WR - DR * .006, .037, .034); return d, cuff, t
def torso(p, q):
    y = p[..., 1]; t = np.clip((y - .80) / .50, 0, 1)
    rx = np.interp(t, [0, .12, .3, .6, .85, 1], [.180, .190, .176, .172, .160, .105]).astype(F); rz = np.interp(t, [0, .12, .3, .6, .85, 1], [.134, .142, .129, .122, .108, .080]).astype(F)
    x = p[..., 0]; z = p[..., 2] + .004 + .012 * (1 - t)
    k = np.sqrt((x / rx) ** 2 + (z / rz) ** 2 + 1e-9); d = (k - 1) * np.minimum(rx, rz) * .93
    d = smax(d, np.abs(y - 1.055) - .245, .05)
    n = snoise(p, (6, 9, 6)); w = np.sin(y * 62 + n * 4.5 + x * 7 * np.sign(z))
    d = d - (.0050 * np.exp(-((y - .895) / .06) ** 2) + .0016) * w                 # dobras acima da barra
    return smin(d, ellipsoid(q, (.105, 1.258, -.004), (.085, .055, .075)), .05)
def hoodpart(p):
    Rm = rot(17, 0, 0); a = torus(p, (0, 1.338, -.022), .083, .036, Rm, 1.06, .98)
    b = ellipsoid(p, (0, 1.275, -.118), (.112, .098, .058)); b = smin(b, ellipsoid(p, (0, 1.335, -.105), (.100, .045, .055)), .04)
    d = smin(a, b, .035); n = np.sin(np.arctan2(p[..., 0], p[..., 2] + .02) * 9 + snoise(p, (12, 12, 12)) * 3)
    d = d - .0025 * n
    cut = -(length((p - v(0, 1.36, .000)) / v(.074, .10, .072)) - 1) * .072        # buraco do pescoço
    return smax(d, cut, .014)
def vneck(p): return p
def hoodie(p):
    q = mir(p); s, cuff, _ = sleeve(q); d = smin(torso(p, q), s, .040)
    d = smin(d, hoodpart(p), .012)
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    # bolso canguru: chapa por cima
    pk = np.maximum(np.maximum(np.abs(x) - (.118 - .055 * ss(.915, .985, y)), np.abs(y - .925) - .062), -z)
    d = d - .0065 * (1 - ss(-.004, .004, pk))
    hem = np.sqrt((x / .176) ** 2 + ((z + .008) / .134) ** 2) ; hem = smax((hem - 1) * .145, np.abs(y - .812) - .027, .010); d = smin(d, hem, .006)
    d = smin(d, cuff, .005)
    d = smax(d, -(np.sqrt((x / .162) ** 2 + ((z + .008) / .120) ** 2) - 1) * .1 - 10 * np.maximum(y - .80, 0), .006)
    return d
V, N, T = mesh(hoodie, (-.56, .775, -.20), (.56, 1.42, .17), .0062)
q = mir(V); s_, cuff, tt = sleeve(q); x, y, z = V.T
pid = np.ones(len(V)) * 1.0; col = np.tile(np.array(TEAL, F), (len(V), 1))
iscuff = (cuff < .004) & (tt > .405) & (q[:, 0] > .3); pid[iscuff] = 1.35
hemm = (y < .842) & (q[:, 0] < .2); pid[hemm] = 1.35
pk = np.maximum(np.maximum(np.abs(x) - (.118 - .055 * ss(.915, .985, y)), np.abs(y - .925) - .062), -z); pid[(pk < 0) & (q[:, 0] < .2)] = 1.7
hd = hoodpart(V); ishood = (hd < torso(V, q) - .0) & (q[:, 0] < .16) & (y > 1.2); pid[ishood] = 2.05
sm_ = seam(T, iscuff | hemm | ((pk < 0) & (q[:, 0] < .2)) | ishood, 3); pid = 1.0 + sm_
col[iscuff | hemm] = TEAL_D
col *= (1 - .10 * ss(.0, 1, snoise(V, (9, 9, 9))))[:, None]
segs = {'hips': ((-.05, .84, 0), (.05, .84, 0)), 'spine': ((0, .93, 0), (0, 1.03, 0)), 'chest': ((0, 1.10, 0), (0, 1.25, 0)), 'hood': ((-.05, 1.29, -.115), (.05, 1.29, -.115)), 'neck': ((0, 1.345, .02), (0, 1.36, 0))}
for S, s in (('L', 1), ('R', -1)):
    M = np.array([s, 1, 1]); segs['clav' + S] = ((.07 * s, 1.25, 0), (.125 * s, 1.262, 0)); segs['arm' + S] = ((SH + DR * .03) * M, EL * M); segs['fore' + S] = (EL * M, WR * M)
si, sw = skin(V, names, segs, .022, {'hips': -.03, 'spine': -.03, 'chest': -.03, 'neck': .01, 'hood': -.02}); m.add('hoodie', V, N, T, col, pid, si, sw, kind='cloth', seam=1)

# cordões
def cords(p):
    q = mir(p); a = capsule(q, (.034, 1.302, .078), (.040, 1.235, .117), .0042); a = np.minimum(a, capsule(q, (.040, 1.235, .117), (.043, 1.150, .124), .0042)); return np.minimum(a, capsule(q, (.043, 1.150, .124), (.043, 1.130, .1245), .0062))
V, N, T = mesh(cords, (-.06, 1.11, .06), (.06, 1.32, .14), .0028); si, sw = skin(V, names, {'chest': ((0, 1.1, 0), (0, 1.25, 0))}); m.add('cords', V, N, T, hexc('1c525d'), 3.0, si, sw, kind='cloth')
# gola da camiseta
def tee(p): return smax(ellipsoid(p, (0, 1.30, .012), (.066, .045, .064)), -(length((p - v(0, 1.36, .004)) / v(.052, .062, .050)) - 1) * .05, .006)
V, N, T = mesh(tee, (-.08, 1.25, -.07), (.08, 1.36, .09), .005); si, sw = skin(V, names, {'chest': ((0, 1.1, 0), (0, 1.25, 0))}); m.add('tee', V, N, T, WHITE, 3.4, si, sw, kind='cloth')

# ================= calça =================
def cargo(q): 
    a = rbox(q, (.176, .585, .006), (.018, .068, .055), .012, rot(0, 4, 2)); fl = rbox(q, (.181, .640, .006), (.019, .022, .060), .009, rot(0, 4, 2)); return a, fl
def pants(p):
    q = mir(p); d = ellipsoid(p, (0, .855, -.006), (.140, .10, .106))
    leg = capsule(q, HP + np.array([.004, 0, 0]), KN, .082, .074); leg = smin(leg, capsule(q, KN, AN + np.array([0, .035, .005]), .074, .073), .03)
    y = q[..., 1]; n = snoise(q, (11, 8, 11)); ang = np.arctan2(q[..., 2], q[..., 0] - .1)
    leg = leg - (.0055 * np.exp(-((y - .155) / .055) ** 2) + .0036 * np.exp(-((y - .455) / .055) ** 2) + .0013) * np.sin(y * 88 + n * 4.2 + ang)
    d = smin(d, leg, .022); a, fl = cargo(q); d = smin(d, a, .006); d = smin(d, fl, .003)
    return smax(d, .078 - y, .012)
V, N, T = mesh(pants, (-.23, .07, -.15), (.23, .93, .14), .0062); q = mir(V); a, fl = cargo(q); pid = np.full(len(V), 4.0); pid[a < .002] = 4.35; pid[fl < .002] = 4.7; pid = 4.0 + seam(T, (a < .002) & ~(fl < .002), 2)
col = np.tile(np.array(PAN, F), (len(V), 1)) * (1 - .12 * ss(0, 1, snoise(V, (8, 8, 8))))[:, None]; col[fl < .002] *= 1.10
segs = {'hips': ((-.03, .87, 0), (.03, .87, 0))}
for S, s in (('L', 1), ('R', -1)): M = np.array([s, 1, 1]); segs['thigh' + S] = ((HP - np.array([-.01, .05, 0])) * M, KN * M); segs['shin' + S] = (KN * M, AN * M)
si, sw = skin(V, names, segs, .022, {'hips': -.03}); m.add('pants', V, N, T, col, pid, si, sw, kind='cloth', seam=1)

# ================= tênis cano alto preto e branco =================
for S, s in (('L', 1), ('R', -1)):
    M = np.array([s, 1, 1], F); yaw = rot(0, 9 * s, 0); C = v(.108 * s, 0, 0)
    def loc(p): return local(p, C, yaw)
    def shoe(p):
        q = loc(p); x, y, z = q[..., 0], q[..., 1], q[..., 2]
        hw = np.interp(z, [-.085, -.04, .03, .09, .14, .165], [.030, .036, .040, .046, .038, .012]).astype(F)
        foot = np.maximum(np.abs(x) - hw, np.abs(z - .037) - .128)
        sole = smax(foot - .004, np.abs(y - .017) - .017, .008)
        top = np.interp(z, [-.09, -.03, .03, .08, .12, .16], [.10, .11, .098, .072, .058, .040]).astype(F)
        up = smax(foot, y - top, .030); up = smax(up, .02 - y, .004)
        ank = ellipsoid(q, (0, .115, -.030), (.043, .070, .056)); up = smin(up, smax(ank, y - .158, .008), .022)
        up = smin(up, ellipsoid(q, (0, .045, .108), (.044, .034, .050)), .012)
        tong = rbox(q, (0, .128, .028), (.021, .045, .010), .008, rot(-30, 0, 0)); d = smin(up, tong, .008)
        for i in range(5):
            zz = .040 + i * .0145; yy = .116 - i * .0125; d = np.minimum(d, capsule(q, (-.022, yy, zz), (.022, yy, zz), .0042))
        return smin(d, sole, .002)
    lo = np.array([.108 * s - .08, -.004, -.115]); hi = np.array([.108 * s + .08, .20, .185]); V, N, T = mesh(shoe, lo, hi, .0036); q = loc(V); x, y, z = q.T
    col = np.tile(np.array(WHITE, F), (len(V), 1)); pid = np.full(len(V), 5.0); black = np.zeros(len(V), bool)
    black |= (y > .034) & (z < -.045) & (y < .085 + .2 * (-.045 - z)); black |= (y > .118) & (z < .02)                      # contraforte e colarinho
    black |= (np.abs(x) > .018) & (z > .018) & (z < .108) & (y > .034) & (y > .100 - .95 * (z - .018)) & (y < .125)          # ilhós
    black |= (y > .034) & (z > .100) & (y < .034 + .030 * ss(.165, .100, z) + .012) & (z > .128)                             # biqueira
    st = np.abs((y - .062) - (z - .0) * .22) < .0075; black |= st & (z > -.05) & (z < .085) & (np.abs(x) > .02)                # faixa lateral lisa
    sole = y < .034; pid = 5.0 + seam(T, black & ~sole, 2); col[sole] = hexc('dcdad6'); col[y < .009] = hexc('2b2b31')
    M_ = np.array([s, 1, 1]); si, sw = skin(V, names, {'foot' + S: (AN * M_, np.array([.11, .02, .04]) * M_), 'toe' + S: (np.array([.122, .02, .115]) * M_, np.array([.130, .02, .16]) * M_)}, .015)
    m.add('shoe' + S, V, N, T, col, pid, si, sw, kind='shoe', seam=2)

# ================= mãos =================
for S, s in (('L', 1), ('R', -1)):
    M = np.array([s, 1, 1]); J, JW, RH, ts = HJ[S]; W = (WR * M).astype(F); f = lambda p: hand_sdf((p - W) @ RH, J, ts)
    c = W + RH @ v(0, -.07, 0); V, N, T = mesh(f, c - .125, c + .125, .0030); L_ = (V - W) @ RH; nm = nail_mask(L_, J, ts)
    col = np.tile(np.array(SKIN_, F), (len(V), 1)); col = col * (1 - nm[:, None]) + np.array(hexc('f6d3bd'), F) * nm[:, None]
    warm = ss(-.10, -.16, L_[:, 1]); col[:, 1:] *= (1 - .06 * warm)[:, None]
    segs = {k: (RH @ np.asarray(a) + W, RH @ np.asarray(b) + W) for k, (a, b) in hand_segs(J, S).items()}; segs['fore' + S] = (W + RH @ v(0, .10, 0), W + RH @ v(0, .015, 0))
    si, sw = skin(V, names, segs, .0045, {S + 'hand': -.010}); m.add('hand' + S, V, N, T, col, 6.02 + nm * 0.0, si, sw, kind='skin', seam=1, handR=[float(z) for z in RH.reshape(-1)], handO=[float(z) for z in W], side=ts)

# ================= cabeça =================
HC = v(0, 1.522, .0)
def head(p):
    q = mir(p); x, y, z = q[..., 0], q[..., 1], q[..., 2]
    d = ellipsoid(p, (0, 1.545, -.012), (.100, .106, .110))                                 # crânio
    f = ellipsoid(p, (0, 1.503, .016), (.087, .098, .084)); d = smin(d, f, .02)              # face
    j = capsule(q, (.024, 1.450, .030), (0, 1.424, .062), .043, .021); d = smin(d, j, .030)  # maxilar -> queixo fino
    d = smin(d, ellipsoid(q, (.043, 1.480, .052), (.032, .030, .030)), .022)                 # bochecha
    d = smax(d, -(ellipsoid(q, (.040, 1.514, .118), (.032, .026, .022))), .020)              # órbita leve
    d = smin(d, capsule(p, (0, 1.512, .092), (0, 1.482, .1045), .0045, .0085), .013)         # nariz pequeno
    d = smin(d, ellipsoid(p, (0, 1.452, .083), (.020, .010, .010)), .010)                    # lábios
    ear = ellipsoid(q, (.101, 1.507, -.016), (.012, .031, .021)); ear = smax(ear, -ellipsoid(q, (.113, 1.509, -.008), (.009, .020, .012)), .006); d = smin(d, ear, .007)
    nk = capsule(p, (0, 1.28, -.012), (0, 1.42, -.008), .050, .046); return smin(d, nk, .018)
V, N, T = mesh(head, (-.13, 1.27, -.14), (.13, 1.67, .13), .0040); x, y, z = V.T
col = np.tile(np.array(SKIN_, F), (len(V), 1)); shade = ss(1.43, 1.38, y) * .0; blush = np.exp(-(((np.abs(x) - .056) / .020) ** 2 + ((y - 1.470) / .014) ** 2)) * (z > 0) * .20 + np.exp(-((x / .012) ** 2 + ((y - 1.484) / .010) ** 2)) * (z > .09) * .18
earb = (np.abs(x) > .097) * .18; col = col * (1 - (blush + earb)[:, None]) + np.array(hexc('d97b62'), F) * (blush + earb)[:, None]
si, sw = skin(V, names, {'head': ((0, 1.45, 0), (0, 1.60, 0)), 'neck': ((0, 1.30, 0), (0, 1.375, 0)), 'chest': ((0, 1.1, 0), (0, 1.27, 0))}, .016, {'head': -.02}); m.add('head', V, N, T, col, 7.0, si, sw, kind='face')
# touca base do cabelo
def cap(p):
    q = mir(p); d = ellipsoid(p, (0, 1.556, -.022), (.112, .115, .116)); d = d - .003 * np.sin(np.arctan2(p[..., 0], p[..., 2]) * 16 + p[..., 1] * 30)
    face = ellipsoid(p, (0, 1.478, .10), (.094, .112, .125)); d = smax(d, -face, .012)          # recorte do rosto
    ear = ellipsoid(q, (.12, 1.497, -.004), (.035, .032, .030)); d = smax(d, -ear, .008)
    return smax(d, 1.452 - p[..., 1] + .20 * (p[..., 2] + .08), .012)
V, N, T = mesh(cap, (-.135, 1.42, -.155), (.135, 1.69, .115), .0052); si, sw = skin(V, names, {'head': ((0, 1.45, 0), (0, 1.60, 0))}); m.add('haircap', V, N, T, hexc('1d1d26'), 8.0, si, sw, kind='hair')

# ================= bolsa transversal =================
BC = v(.200, .815, -.048); BR = rot(4, 118, 4)
def bag(p):
    d = rbox(p, BC, (.078, .058, .034), .016, BR); q = local(p, BC, BR); fl = rbox(q, (0, .018, .006), (.080, .042, .034), .012); d = smin(d, fl, .002)
    return smin(d, rbox(q, (0, -.022, .040), (.014, .012, .005), .003), .001)
V, N, T = mesh(bag, BC - .125, BC + .125, .0045); q = local(V, BC, BR); pid = np.full(len(V), 9.0); fl = rbox(q, (0, .018, .006), (.080, .042, .034), .012) < .002; pid = 9.0 + seam(T, fl, 2); bk = rbox(q, (0, -.022, .040), (.014, .012, .005), .003) < .001; pid = pid
col = np.tile(np.array(BAG, F), (len(V), 1)); col[fl] = hexc('32323a'); col[bk] = hexc('70707c')
addbag = 'hips'; si, sw = skin(V, names, {'hips': ((0, .8, 0), (0, .9, 0))}); m.add('bag', V, N, T, col, pid, si, sw, kind='bag', seam=1, center=[float(a) for a in BC])
# alça: anel no plano inclinado, colado ao tronco
def strap_ring():
    top = np.array([-.092, 1.318, -.010]); low = np.array(BC) + np.array([-.01, .055, -.02]); ax = low - top; ax /= np.linalg.norm(ax); out = []
    for side in (1, -1):       # frente e costas
        pts = []
        for i in range(34):
            u = i / 33; c = top + (low - top) * u; dirz = np.array([0, 0, side], float); dirz -= ax * (dirz @ ax); dirz /= np.linalg.norm(dirz); lo, hi = 0.0, .30
            c0 = c.astype(F); rs = np.linspace(0, .30, 160, dtype=F); P = c0 + rs[:, None] * dirz.astype(F); dd = np.minimum(torso(P, mir(P)), hoodpart(P)); ins = np.where(dd < 0)[0]; r = rs[ins[-1]] if len(ins) else 0.0
            pts.append(c + dirz * (r + .006))
        P = np.array(pts); 
        for _ in range(3): P[1:-1] = (P[:-2] + 2 * P[1:-1] + P[2:]) / 4
        out.append(P)
    return out, ax
rings, ax = strap_ring(); VV, NN, TT = [], [], []; off = 0
for P in rings:
    tan = np.gradient(P, axis=0); tan /= np.linalg.norm(tan, axis=1)[:, None]; ctr = np.array([0, 0, -.01]); nrm = P - ctr; nrm[:, 1] = 0; nrm -= tan * (nrm * tan).sum(1)[:, None]; nrm /= np.linalg.norm(nrm, axis=1)[:, None]; bi = np.cross(tan, nrm); hw, th = .0165, .0035
    prof = [(-hw, -th), (-hw, th), (hw, th), (hw, -th)]
    for i in range(len(P)):
        for k, (a, b) in enumerate(prof):
            a2, b2 = prof[(k + 1) % 4]; e = np.array([a2 - a, b2 - b]); e /= np.linalg.norm(e); no = bi[i] * (-e[1]) * -1 + nrm[i] * (e[0]) 
            VV += [P[i] + bi[i] * a + nrm[i] * b, P[i] + bi[i] * a2 + nrm[i] * b2]; NN += [no, no]
    n = len(P)
    for i in range(n - 1):
        for k in range(4): a = off + i * 8 + k * 2; b = a + 8; TT += [(a, b, a + 1), (a + 1, b, b + 1)]
    off += n * 8
V = np.array(VV, F); N = np.array(NN, F); T = np.array(TT, np.uint32); o = V - np.array([0, 0, -.01], F); o[:, 1] = 0
segs = {'hips': ((-.05, .84, 0), (.05, .84, 0)), 'spine': ((0, .93, 0), (0, 1.03, 0)), 'chest': ((0, 1.10, 0), (0, 1.30, 0))}
si, sw = skin(V, names, segs, .03); m.add('strap', V, N, T, hexc('26262c'), 9.9, si, sw, kind='bag')
m.save('assets')
json.dump({S: {k: [float(z) for z in HJ[S][1][k]] for k in HJ[S][1]} for S in 'LR'}, open('assets/lucas_hand.json', 'w'))
