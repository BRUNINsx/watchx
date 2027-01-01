"""Mão parametrizada: 5 dedos, 3 falanges cada. Espaço da mão: punho na origem, dedos para -y, palma para +z*pal, polegar para +x*side."""
from sdf import *
def hand_rig(side, L=0.165, long=1.0, spread=1.0, knob=0.0, thin=1.0):
    """retorna juntas {nome:(x,y,z)} no espaço da mão. side=+1: polegar em +x"""
    s = L / 0.165; J = {}
    base = dict(index=(.026, -.078, 0), middle=(.008, -.083, .001), ring=(-.010, -.079, 0), pinky=(-.027, -.070, -.002))
    lens = dict(index=(.031, .021, .018), middle=(.034, .024, .019), ring=(.031, .022, .018), pinky=(.024, .017, .016))
    fan = dict(index=.10, middle=.02, ring=-.07, pinky=-.17)
    for f in base:
        b = np.array(base[f]) * s; a = fan[f] * spread; d = np.array([np.sin(a), -np.cos(a), 0]); p = b.copy(); J[f + '1'] = p.copy()
        for i, l in enumerate(lens[f]):
            p = p + d * l * s * long; J[f + ('2', '3', 'T')[i]] = p.copy()
    b = np.array([.022, -.022, .010]) * s; J['thumb1'] = b
    d = np.array([.72, -.66, .22]); d /= np.linalg.norm(d); d2 = np.array([.45, -.88, .12]); d2 /= np.linalg.norm(d2)
    J['thumb2'] = b + d * .034 * s * (1 + (long - 1) * .5); J['thumb3'] = J['thumb2'] + d2 * .028 * s * long; J['thumbT'] = J['thumb3'] + d2 * .021 * s * long
    for k in J: J[k] = J[k] * np.array([side, 1, 1])
    return J
R0 = dict(index=.0098, middle=.0102, ring=.0096, pinky=.0084, thumb=.0118)
def hand_sdf(p, J, side, L=0.165, thin=1.0, knob=0.0, wrist_r=.022):
    s = L / 0.165; q = p * np.array([side, 1, 1], F)
    d = rbox(q, (0, -.046 * s, 0), (.036 * s * thin, .040 * s, .0135 * s), .0125 * s)
    d = smin(d, capsule(q, (0, .035 * s, 0), (0, -.012 * s, 0), wrist_r * s * thin, wrist_r * .95 * s * thin), .022 * s)
    d = smin(d, ellipsoid(q, (.021 * s * thin, -.036 * s, .009 * s), (.017 * s, .028 * s, .013 * s)), .010 * s)   # tênar
    d = smin(d, ellipsoid(q, (-.024 * s * thin, -.040 * s, .007 * s), (.012 * s, .030 * s, .010 * s)), .010 * s)  # hipotênar
    for f, r in R0.items():
        r = r * s * thin; a = [J[f + k] * np.array([side, 1, 1]) for k in ('1', '2', '3', 'T')]
        g = capsule(q, a[0], a[1], r * 1.05, r); g = smin(g, capsule(q, a[1], a[2], r, r * .93), .004 * s); g = smin(g, capsule(q, a[2], a[3], r * .93, r * (.80 if knob == 0 else .42)), .004 * s)
        if knob: 
            for j in (0, 1, 2): g = smin(g, length(q - a[j].astype(F)) - r * (1 + knob), .006 * s)
        d = smin(d, g, (.010 if f == 'thumb' else .0055) * s)
    # leve concavidade da palma e nós dos dedos
    d = smax(d, -(length(q - v(0, -.050 * s, .040 * s)) - .0285 * s), .010 * s)
    return d
def nail_mask(p, J, side, L=0.165, back=-1):
    s = L / 0.165; m = np.zeros(p.shape[0], F)
    for f in R0:
        a, b = J[f + '3'], J[f + 'T']; d = (b - a) / np.linalg.norm(b - a); c = a + (b - a) * .92 + np.array([0, 0, back * .009 * s])
        if f == 'thumb': c = a + (b - a) * .85 + np.array([.004 * side, 0, back * .010 * s])
        m = np.maximum(m, 1 - ss(.80, 1.0, length((p - c.astype(F)) / v(.0068 * s, .0095 * s, .0075 * s))))
    return m
def hand_segs(J, pre, wrist_top=(0, .03, 0)):
    g = {pre + 'hand': (np.array([0, .0, 0]), (J['middle1'] + J['ring1']) / 2)}
    for f in R0:
        for i, (a, b) in enumerate((('1', '2'), ('2', '3'), ('3', 'T'))): g[f'{pre}{f}{i+1}'] = (J[f + a], J[f + b])
    return g
