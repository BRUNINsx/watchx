"""O que o voluntário veste: de onde vem cada peça, quantos triângulos e como é pintada."""
import glob
import os

import numpy as np
from mathutils import Vector

import base_mh as mh
import peca as pc
import pintura as pt
import pose

ACERVO = os.path.join(mh.FONTE, "p")
MATERIAIS = ["pele_rosto", "detalhe", "pele_corpo", "traje_camiseta", "traje_camisa", "traje_jaqueta", "traje_cargo", "traje_moletom",
             "traje_sueter", "sapato_tenis", "sapato_cano", "sapato_bota", "cabelo_curto", "cabelo_afro", "cabelo_comprido", "liso", "palha"]
MAT = {n: i for i, n in enumerate(MATERIAIS)}

_M = "macrodetails/"
MACRO = {_M + r + "-male-young": w for r, w in (("african", 0.30), ("asian", 0.25), ("caucasian", 0.45))}
for _a, _w in (("averagemuscle", 0.55), ("maxmuscle", 0.45)):
    MACRO[_M + f"universal-male-young-{_a}-averageweight"] = _w
    MACRO[_M + f"proportions/male-young-{_a}-averageweight-idealproportions"] = _w * 0.8
# Traços: olhos maiores, maçã do rosto e queixo marcados, canto da boca para cima.
TRACOS = {"eyes/*-eye-scale-incr": 1.15, "eyes/*-eye-height2-incr": 0.25, "nose/nose-scale-horiz-decr": 0.25, "nose/nose-scale-depth-decr": 0.25,
          "nose/nose-width3-decr": 0.45, "nose/nose-point-up": 0.3, "mouth/mouth-angles-up": 0.35, "mouth/mouth-scale-horiz-incr": 0.2,
          "chin/chin-bones-incr": 0.35, "chin/chin-prominent-incr": 0.4, "cheek/*-cheek-bones-incr": 0.3, "head/head-age-decr": 0.35,
          "neck/neck-scale-horiz-incr": 0.35, "neck/neck-scale-depth-incr": 0.25}

# Rosto parado já simpático: sobrancelha solta e um começo de sorriso.
REPOUSO = {"browInnerUp": 0.55, "browOuterUpLeft": 0.25, "browOuterUpRight": 0.25, "mouthSmileLeft": 0.22, "mouthSmileRight": 0.22}
_EXPR = {
    "piscar": {"eyeBlinkLeft": 1, "eyeBlinkRight": 1},
    "semi": {"eyeBlinkLeft": 0.55, "eyeBlinkRight": 0.55},
    "arregalado": {"eyeWideLeft": 1, "eyeWideRight": 1},
    "sorriso": {"cheekSquintLeft": 0.8, "cheekSquintRight": 0.8, "eyeSquintLeft": 0.4, "eyeSquintRight": 0.4},
    "sobr_alta": {"browInnerUp": 0.8, "browOuterUpLeft": 0.9, "browOuterUpRight": 0.9},
    "sobr_brava": {"browDownLeft": 1.1, "browDownRight": 1.1, "noseSneerLeft": 0.35, "noseSneerRight": 0.35},
    "sobr_triste": {"browInnerUp": 1.2},
    "sobr_torta": {"browOuterUpLeft": 1.1, "browDownRight": 0.8},
    "boca_feliz": {"mouthSmileLeft": 0.9, "mouthSmileRight": 0.9, "jawOpen": 0.10, "mouthUpperUpLeft": 0.35, "mouthUpperUpRight": 0.35},
    "boca_susto": {"jawOpen": 0.75, "mouthFunnel": 0.45},
    "boca_dor": {"mouthStretchLeft": 0.9, "mouthStretchRight": 0.9, "jawOpen": 0.14, "mouthUpperUpLeft": 0.8, "mouthUpperUpRight": 0.8,
                 "mouthLowerDownLeft": 0.8, "mouthLowerDownRight": 0.8},
    "boca_tonto": {"jawOpen": 0.28, "mouthLeft": 0.7, "mouthFrownRight": 0.4},
    "boca_riso": {"jawOpen": 0.5, "mouthSmileLeft": 1, "mouthSmileRight": 1, "mouthUpperUpLeft": 0.4, "mouthUpperUpRight": 0.4},
    "boca_confiante": {"mouthSmileLeft": 1, "mouthDimpleLeft": 0.5, "mouthPressRight": 0.4},
    "boca_surpreso": {"jawOpen": 0.38, "mouthPucker": 0.55},
    "boca_triste": {"mouthFrownLeft": 1, "mouthFrownRight": 1, "mouthShrugLower": 0.5},
    "boca_bravo": {"mouthFrownLeft": 0.6, "mouthFrownRight": 0.6, "mouthPressLeft": 0.8, "mouthPressRight": 0.8, "mouthStretchLeft": 0.3, "mouthStretchRight": 0.3},
}


class Corpo:
    def __init__(self, tex):
        self.tex = tex
        self.m = m = mh.corpo(MACRO, TRACOS)
        for e, w in REPOUSO.items():
            m.V = m.V + w * mh.expressao(e, len(m.V))
        self.J = mh.juntas(m)
        self.W = mh.pesos(len(m.V), pose.OSSOS)
        self.V = pose.veste_esqueleto(m.V, self.W, self.J)
        self.W2 = pose.pesos_coluna(self.V, self.W)
        cache = {}
        self.morfos = {}
        for k, soma in _EXPR.items():
            D = np.zeros_like(m.V)
            for e, w in soma.items():
                if e not in cache:
                    cache[e] = mh.expressao(e, len(m.V))
                D = D + w * cache[e]
            self.morfos[k] = D * pose.CABECA
        self._pele = self._calcas = None

    def pele(self, escolhe, sup):
        """Pedaço do corpo; `escolhe` recebe os centros das faces (pose original) e os pesos."""
        m = self.m
        I = [i for i, g in enumerate(m.G) if g == "body"]
        T, UV = pc.triangula([m.F[i] for i in I], [m.FT[i] for i in I], m.VT)
        p = pc.Peca(self.V, self.W2, T, UV, sup=MAT[sup])
        return p.corta(escolhe(m.V[T].mean(1), self.W[T].mean(1)))

    def veste(self, caminho, sup, tinta=1.0, morfos=False):
        """Peça do acervo já na pose do jogo. Caminho da pasta, sem extensão."""
        pasta = os.path.join(ACERVO, caminho)
        q = mh.Presa((glob.glob(pasta + "/*.mhclo") + glob.glob(pasta + "/*.proxy"))[0])
        W = q.leva(self.W)
        W = np.clip(W, 0, None)
        W /= W.sum(1, keepdims=True)
        V = pose.veste_esqueleto(q.veste(self.m.V), W, self.J)
        T, UV = pc.triangula(q.malha.F, q.malha.FT, q.malha.VT)
        return pc.Peca(V, pose.pesos_coluna(V, W), T, UV, tinta, MAT[sup], 0.0,
                       {k: q.leva(d) for k, d in self.morfos.items()} if morfos else None)

    def calcas(self):
        if self._calcas is None:
            j = self.veste("sys/clothes/male_casualsuit06", "liso")
            self._calcas = [pc.arvore(j.corta(j.ilhas() == 1))] + [
                pc.arvore(self.veste("pants01/clothes/" + n, "liso")) for n in ("cortu_cargo_pants", "toigo_wool_pants")]
        return self._calcas

    def img(self, caminho, lado=None, modo="RGB"):
        return pt.abre(os.path.join(ACERVO, caminho), lado, modo)

    def arvore_pele(self):
        if self._pele is None:
            self._pele = pc.arvore(self.pele(lambda c, w: np.ones(len(c), bool), "pele_corpo"))
        return self._pele


def _osso(W, *nomes):
    return W[:, [i for i, b in enumerate(pose.OSSOS) if any(n in b for n in nomes)]].sum(1)


DEDOS = ("hand", "index", "middle", "ring", "pinky", "thumb")


# --- Pele -----------------------------------------------------------------------

PELE_TEX = "sys/skins/young_caucasian_male/young_lightskinned_male_diffuse.png"


def _pele_normalizada(c, lado):
    a = pt.lin(c.img(PELE_TEX, lado))
    m = a[int(0.62 * lado):int(0.66 * lado), int(0.86 * lado):int(0.89 * lado)].reshape(-1, 3).mean(0)   # bochecha
    return a / m * pt.MEDIA


def _recorta_uv(p, x0, y0, x1, y1):
    """Passa a janela da UV (origem embaixo) para 0..1."""
    p.UV = (p.UV - [x0, y0]) / [x1 - x0, y1 - y0]


def rosto(c):
    J = c.J
    y_gola = J["neck_01"][0][1] - 0.135

    def escolhe(q, w):
        return (q[:, 1] > y_gola) & (np.abs(q[:, 0]) < 0.17) & (_osso(w, "upperarm") < 0.2)
    p = c.pele(escolhe, "pele_rosto")
    # Mapa de volta para o corpo original: morfos e pescoço.
    u = np.array([np.argmin(((c.V - v) ** 2).sum(1)) for v in p.V])
    p.morfos = {k: d[u] for k, d in c.morfos.items()}
    y = c.m.V[u, 1]
    fundo = np.clip((J["neck_01"][0][1] - 0.02 - y) / 0.05, 0, 1)   # a gola cobre: encolhe para não furar a roupa
    p.V = p.V - p.normais() * (0.012 * fundo)[:, None]
    p.gordo = np.clip((J["Head"][0][1] - y) / 0.08, 0, 1) * 0.6
    gordo = p.gordo
    UV0 = p
    p = pc.simplifica(p, 4300)
    _acalma_nariz(p)
    p.gordo = _leva_perto(UV0.V, gordo, p.V)
    pc.sombra_contato(p, c.arvore_pele(), 0.45, 0.05)
    x0, x1, y0, y1 = p.UV[..., 0].min(), p.UV[..., 0].max(), p.UV[..., 1].min(), p.UV[..., 1].max()
    lado = 2048
    a = _pele_normalizada(c, lado)
    alt = np.asarray(a.mean(2))
    M, _ = pt.mapa(p, lado)
    a = pt.sangra(np.dstack([a, np.ones((lado, lado))]), M)[..., :3]
    jan = [int(x0 * lado), int((1 - y1) * lado), int(np.ceil(x1 * lado)), int(np.ceil((1 - y0) * lado))]
    from PIL import Image
    n = pt.relevo(pt._borra(alt, 1) * 1.0, M, 5.0)

    def corte(x):
        x = x[jan[1]:jan[3], jan[0]:jan[2]]
        return np.dstack([np.asarray(Image.fromarray(x[..., i].astype("f")).resize((1024, 1024), Image.LANCZOS)) for i in range(x.shape[2])])
    pt.grava(c.tex, "pele_rosto", pt.srgb(corte(a)), np.ones((1024, 1024)), None, corte(n), 1024)
    _recorta_uv(p, jan[0] / lado, 1 - jan[3] / lado, jan[2] / lado, 1 - jan[1] / lado)
    return pc.junta(p, _detalhes(c))


def _acalma_nariz(p):
    """O sorriso puxa a asa do nariz aos trancos na malha leve: divide o movimento com os vizinhos."""
    x, y, z = p.V.T
    perto = np.flatnonzero((np.abs(x) < 0.034) & (y > 1.553) & (y < 1.59) & (z > 0.092))
    E = np.concatenate([p.T[:, [0, 1]], p.T[:, [1, 2]], p.T[:, [2, 0]]])
    viz = {i: np.unique(E[(E == i).any(1)]) for i in perto}
    for k, D in p.morfos.items():
        if k.startswith("boca") or k == "sorriso":
            for _ in range(4):
                N = D.copy()
                for i, v in viz.items():
                    N[i] = D[v].mean(0)
                D[:] = N


def _leva_perto(V0, campo, V):
    from scipy.spatial import cKDTree
    d, i = cKDTree(V0).query(V, k=3)
    w = 1 / (d + 1e-5)
    return (campo[i] * w).sum(1) / w.sum(1)


def _detalhes(c):
    """Olhos, sobrancelhas, cílios e dentes num atlas 2x2."""
    def cel(p, i, j):
        p.UV = (np.clip(p.UV, 0.002, 0.998) + [i, j]) / 2
        return p
    olho = c.veste("sys/eyes/low-poly", "detalhe", 0.0, True)
    # Só a bola do olho com a íris: sem a córnea transparente.
    olho = olho.corta(~((olho.UV[..., 0].mean(1) > 0.85) & (olho.UV[..., 1].mean(1) < 0.15)))
    olho.olho[:] = 1.0
    sobr = c.veste("sys/eyebrows/eyebrow001", "detalhe", 0.5, True)
    for m in (sobr.V[:, 0] > 0, sobr.V[:, 0] < 0):   # mais grossa e mais alta na ponta de dentro
        y = sobr.V[m, 1].mean()
        dentro = 1 - np.clip((np.abs(sobr.V[m, 0]) - 0.012) / 0.03, 0, 1)
        sobr.V[m, 1] = y + (sobr.V[m, 1] - y) * 1.2 + 0.0022 * dentro + 0.001
    sobr.V = sobr.V + sobr.normais() * 0.0010
    cil = c.veste("sys/eyelashes/eyelashes01", "detalhe", 0.0, True)
    dente = pc.junta(_arcada(c, "helper-upper-teeth", 1), _arcada(c, "helper-lower-teeth", -1))
    print("   detalhes: olho", len(olho.T), "sobr", len(sobr.T), "cílio", len(cil.T), "dente", len(dente.T))
    # A pálpebra de cima faz sombra no olho.
    pc.sombra_contato(olho, c.arvore_pele(), 0.55, 0.03)
    A = np.zeros((1024, 1024, 4))

    def poe(im, i, j):
        A[(1 - j) * 512:(2 - j) * 512, i * 512:(i + 1) * 512] = im
    o = c.img("sys/eyes/materials/brown_eye.png", 1024, "RGBA")
    poe(_olho(o), 0, 1)
    s = c.img("sys/eyebrows/eyebrow001/eyebrow001.png", 512, "RGBA")
    poe(np.dstack([np.full((512, 512, 3), pt.srgb(pt.MEDIA * 0.8)), np.clip(s[..., 3] * 1.5, 0, 1)]), 1, 1)
    s = c.img("sys/eyelashes/eyelashes01/eyelashes01.png", 512, "RGBA")
    poe(np.dstack([np.full((512, 512, 3), 0.05), np.clip(s[..., 3] * 1.4, 0, 1)]), 0, 0)
    poe(_dentes(512), 1, 0)
    pt.grava(c.tex, "detalhe", A[..., :3], A[..., 3])
    return pc.junta(cel(olho, 0, 1), cel(sobr, 1, 1), cel(cil, 0, 0), cel(dente, 1, 0))


def _arcada(c, grupo, lado):
    """Fileira de dentes do próprio corpo; a UV dá a volta no arco."""
    m = c.m
    I = [i for i, g in enumerate(m.G) if g == grupo]
    T, UV = pc.triangula([m.F[i] for i in I], [m.FT[i] for i in I], m.VT)
    p = pc.Peca(c.V, c.W2, T, UV, 0.0, MAT["detalhe"], morfos=c.morfos).corta(np.ones(len(T), bool))
    # Os de cima são do crânio e não se mexem; os de baixo só acompanham a mandíbula.
    I = np.array([np.argmin(((c.V - v) ** 2).sum(1)) for v in p.V])
    J = mh.expressao("jawOpen", len(c.V))[I] * pose.CABECA
    p.morfos = {k: J * (0 if lado > 0 else e.get("jawOpen", 0.0)) for k, e in _EXPR.items()}
    p.V[:, 2] -= 0.0025
    x, y, z = p.V.T
    fundo = z.min()
    u = np.arctan2(x, z - fundo + 0.006) / np.pi + 0.5
    v = (y - y.min()) / np.ptp(y)
    p.UV = np.stack([u, v if lado > 0 else 1 - v], 1)[p.T]
    p.ao = 0.55 + 0.45 * np.clip((z - fundo) / np.ptp(z), 0, 1)
    p.gordo[:] = 0
    return p


def _dentes(n):
    """Dente marfim com a divisa marcada e a gengiva em cima."""
    yy, xx = np.mgrid[0:n, 0:n] / n
    v = 1 - yy
    k = np.abs(((xx * 14) % 1) - 0.5) * 2
    risco = np.clip((k - 0.80) / 0.2, 0, 1) ** 2
    cor = np.array([0.95, 0.93, 0.87]) * (1 - 0.35 * risco[..., None])
    gengiva = np.clip((v - 0.74 - 0.08 * k ** 2) / 0.04, 0, 1)[..., None]
    cor = cor * (1 - gengiva) + np.array([0.72, 0.33, 0.32]) * gengiva
    return np.dstack([cor, np.ones((n, n))])


def _olho(o):
    """Íris mais viva, contorno escuro e brilho fixo, para o olhar aparecer de longe."""
    from PIL import Image
    n = o.shape[0]
    rgb = np.clip(o[..., :3] * [1.10, 1.10, 1.12], 0, 1)
    yy, xx = np.mgrid[0:n, 0:n] / n
    for cx, cy in ((0.707, 0.297), (0.290, 0.708)):
        r = np.hypot(xx - cx, yy - cy) / 0.113
        den = r < 1
        k = np.where(den & (r > 0.36), 1.45 + 0.7 * np.clip((yy - cy) / 0.113, -0.3, 1), 1)[..., None]   # luz por baixo da íris
        rgb = np.clip(rgb * k, 0, 1)
        borda = np.exp(-((r - 0.97) / 0.10) ** 2)[..., None] * 0.6
        rgb = rgb * (1 - borda)
        for dx, dy, rr, f in ((-0.030, -0.040, 0.026, 1.0), (0.032, 0.036, 0.013, 0.5)):
            b = np.clip(1.4 - np.hypot(xx - cx - dx, yy - cy - dy) / rr * 1.0, 0, 1)[..., None] * f
            rgb = rgb * (1 - b) + b
    im = np.dstack([rgb, np.ones((n, n))])
    return np.asarray(Image.fromarray((im * 255).astype("u1"), "RGBA").resize((512, 512), Image.LANCZOS)).astype(float) / 255


def _textura_corpo(c, lado=1024):
    """Só braços, mãos, canelas e pés; o resto da folha fica vazio."""
    if getattr(c, "_tem_corpo", False):
        return
    c._tem_corpo = True
    p = c.pele(lambda q, w: (_osso(w, "lowerarm", "upperarm", *DEDOS) > 0.6) | (_osso(w, "calf", "foot", "ball") > 0.35), "pele_corpo")
    a = _pele_normalizada(c, lado)
    M, _ = pt.mapa(p, lado)
    alt = a.mean(2)
    a[~M] = pt.MEDIA
    pt.grava(c.tex, "pele_corpo", pt.srgb(a), np.ones((lado, lado)), M, pt.relevo(alt, M, 3.0), 512)


def _ao_longo(c, q, a, b):
    """Posição 0..1 entre duas juntas, para qualquer lado do corpo."""
    out = np.zeros(len(q))
    for s, m in (("_l", q[:, 0] >= 0), ("_r", q[:, 0] < 0)):
        A, B = c.J[a + s][0], c.J[b + s][0]
        out[m] = (q[m] - A) @ (B - A) / ((B - A) @ (B - A))
    return out


def pele_bracos(c):
    _textura_corpo(c)
    p = c.pele(lambda q, w: (_osso(w, "upperarm", "lowerarm", *DEDOS) > 0.55) & (_ao_longo(c, q, "upperarm", "lowerarm") > 0.36), "pele_corpo")
    p.gordo[:] = 1 - np.clip(_osso(p.W, *DEDOS), 0, 1)
    g, p0 = p.gordo, p
    p = pc.simplifica(p, 1600)
    p.gordo = _leva_perto(p0.V, g, p.V)
    pc.sombra_contato(p, c.arvore_pele(), 0.35, 0.05)
    return p


def pele_maos(c):
    _textura_corpo(c)
    p = c.pele(lambda q, w: (_osso(w, *DEDOS) > 0.5) | ((_osso(w, "lowerarm") > 0.4) & (_ao_longo(c, q, "lowerarm", "hand") > 0.88)), "pele_corpo")
    p = pc.simplifica(p, 1500)
    p.gordo[:] = 0
    pc.sombra_contato(p, c.arvore_pele(), 0.35, 0.05)
    return p


def pele_pernas(c):
    _textura_corpo(c)
    p = c.pele(lambda q, w: (_ao_longo(c, q, "thigh", "calf") > 0.72) & (_osso(w, "ball") < 0.1) & (_osso(w, "foot") < 0.7)
               & (_osso(w, "thigh", "calf", "foot") > 0.9), "pele_corpo")
    p = pc.simplifica(p, 900)
    pc.sombra_contato(p, c.arvore_pele(), 0.3, 0.06)
    return p


# --- Roupa ----------------------------------------------------------------------

def _pasta(caminho, fim):
    return os.path.relpath(sorted(glob.glob(os.path.join(ACERVO, caminho, "*" + fim)))[0], ACERVO)


def _traje(c, nome, caminho, tinge, lado=1024, contraste=1.0, normal=True, usa=None, ln=1024):
    """Textura de um conjunto. `tinge(rgb, M por ilha)` -> quanto a tinta vale por pixel."""
    p = c.veste(caminho, nome)
    ilha = p.ilhas()
    if usa is not None:
        k = np.isin(ilha, usa)
        p, ilha = p.corta(k), ilha[k]
    rgb = c.img(_pasta(caminho, "iffuse.png"), lado)
    ao = None
    if glob.glob(os.path.join(ACERVO, caminho, "*_ao.png")):
        ao = 0.35 + 0.65 * c.img(_pasta(caminho, "_ao.png"), lado, "L")
    cor, alfa, tudo = rgb.copy(), np.zeros((lado, lado)), np.zeros((lado, lado), bool)
    for i in np.unique(ilha):
        M, _ = pt.mapa(p.corta(ilha == i), lado)
        a = tinge(i, rgb, M)
        L = pt.tingivel(rgb, M & (a > 0.5) if (M & (a > 0.5)).any() else M, contraste, ao)
        semt = pt.srgb(pt.lin(rgb) * (ao[..., None] if ao is not None else 1))
        cor[M] = (L * a[..., None] + semt * (1 - a[..., None]))[M]
        alfa[M] = a[M]
        tudo |= M
    n = c.img(_pasta(caminho, "ormal.png"), lado) if normal else None
    return cor, alfa, tudo, n, ln


def _fecha(p, c, alvo, forca=0.4, sobre=False):
    """`sobre`: vai por cima da calça."""
    p = pc.simplifica(p, alvo)
    for _ in range(2):
        pc.por_fora(p, c.arvore_pele(), 0.005)
        if sobre:
            for a in c.calcas():
                pc.por_fora(p, a, 0.006)
    pc.sombra_contato(p, pc.arvore(p), forca, 0.12)
    return p


def _estampa(cor, alfa, cx, cy, larg):
    """Alvo de teste de colisão com o nome do jogo, no peito."""
    from PIL import Image, ImageDraw, ImageFont
    n = cor.shape[0]
    s = int(larg * n)
    im = Image.new("RGBA", (s * 4, s * 4), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    r = s * 4 * 0.33
    x, y = s * 2, s * 4 * 0.36
    for k in range(4):
        d.pieslice([x - r, y - r, x + r, y + r], k * 90, k * 90 + 90, fill=(255, 194, 26, 255) if k % 2 else (24, 28, 38, 255))
    d.ellipse([x - r, y - r, x + r, y + r], outline=(24, 28, 38, 255), width=int(s * 0.16))
    f = ImageFont.load_default(size=int(s * 0.98))
    d.text((x, s * 4 * 0.86), "TOMBO", font=f, anchor="mm", fill=(24, 28, 38, 255), stroke_width=int(s * 0.05), stroke_fill=(24, 28, 38, 255))
    a = np.asarray(im.resize((s, s), Image.LANCZOS)).astype(float) / 255
    x0, y0 = int(cx * n - s / 2), int(cy * n - s / 2)
    j = np.s_[y0:y0 + s, x0:x0 + s]
    k = a[..., 3:]
    cor[j] = np.where(k > 0.04, a[..., :3], cor[j])   # a mistura da borda fica por conta do alfa
    alfa[j] *= 1 - k[..., 0]


def _tex_camiseta(c):
    if getattr(c, "_tem_camiseta", False):
        return
    c._tem_camiseta = True

    def tinge(i, rgb, M):
        if i == 0:
            return np.ones(M.shape)
        # Etiqueta de couro e costura laranja ficam na cor delas.
        q = rgb[..., 0] - rgb[..., 2]
        return 1 - np.clip((q + 0.02) / 0.06, 0, 1)
    caminho = "sys/clothes/male_casualsuit06"
    # O tecido branco não tem desenho: apaga o logotipo do acervo antes de tudo.
    velho = c.img
    c.img = lambda p, l=None, m="RGB": _sem_logo(velho(p, l, m)) if p.endswith("iffuse.png") else velho(p, l, m)
    cor, alfa, M, n, ln = _traje(c, "traje_camiseta", caminho, tinge)
    c.img = velho
    _estampa(cor, alfa, 0.180, 0.185, 0.115)
    _estampa(cor, alfa, 0.532, 0.165, 0.115)
    pt.grava(c.tex, "traje_camiseta", cor, alfa, M, n, ln)


def _sem_logo(a):
    n = a.shape[0]
    a = a.copy()
    j = np.s_[int(0.08 * n):int(0.25 * n), int(0.15 * n):int(0.75 * n)]
    a[j] = np.median(a[j].reshape(-1, a.shape[2]), 0)
    return a


def top_camiseta(c):
    _tex_camiseta(c)
    p = c.veste("sys/clothes/male_casualsuit06", "traje_camiseta")
    return _fecha(p.corta(p.ilhas() == 0), c, 2300, sobre=True)


def _jeans(c):
    _tex_camiseta(c)
    p = c.veste("sys/clothes/male_casualsuit06", "traje_camiseta")
    return p.corta(p.ilhas() == 1)


def bottom_calca(c):
    return _fecha(_jeans(c), c, 1700)


def bottom_bermuda(c):
    p = _jeans(c)
    P = {b: x[1] for b, x in pose.globais().items()}
    y = P["calf_l"][1] + 0.035
    q = p.apara(p.V[:, 1], y)
    quadril = np.where(q.V[:, 0:1] > 0, P["thigh_l"], P["thigh_r"])
    k = np.clip((P["thigh_l"][1] - q.V[:, 1]) / 0.35, 0, 1)[:, None]   # abre um pouco na barra
    q.V[:, [0, 2]] += ((q.V - quadril) * 0.13 * k)[:, [0, 2]]
    return _fecha(q, c, 1300)


def _tex_jaqueta(c):
    if getattr(c, "_tem_jaqueta", False):
        return
    c._tem_jaqueta = True

    def tinge(i, rgb, M):
        # A camisa de baixo é listrada de vermelho; o resto é pano da jaqueta.
        return (~_mapa_listra(rgb)).astype(float)
    cor, alfa, M, n, ln = _traje(c, "traje_jaqueta", "sys/clothes/male_casualsuit05", tinge, usa=[0, 2, 3])
    pt.grava(c.tex, "traje_jaqueta", cor, alfa, M, n, ln)


def _jaqueta(c):
    _tex_jaqueta(c)
    p = c.veste("sys/clothes/male_casualsuit05", "traje_jaqueta")
    i = p.ilhas()
    return p, i


def top_jaqueta(c):
    p, i = _jaqueta(c)
    return _fecha(p.corta(i != 1), c, 3300, sobre=True)


def top_colete(c):
    """Colete aberto sobre camiseta: o corpo da jaqueta sem mangas."""
    _tex_camiseta(c)
    p, i = _jaqueta(c)
    q = p.corta((i == 0) | (i == 2) | (i == 3))
    # Tira mangas e a camisa listrada de dentro.
    listra = _listrado(c, q)
    q = q.corta(~listra)
    q = q.apara(-_osso(q.W, "upperarm", "lowerarm", "hand"), -0.40)
    q.V = q.V + q.normais() * 0.006
    c_ = c.veste("sys/clothes/male_casualsuit06", "traje_camiseta", 0.5)
    c_ = c_.corta(c_.ilhas() == 0)
    # Debaixo do colete ninguém vê: encolhe.
    dentro = np.clip(1 - _osso(c_.W, "upperarm") * 2.2, 0, 1)
    c_.V = c_.V - c_.normais() * (0.007 * dentro)[:, None]
    a, b = _fecha(q, c, 1700, sobre=True), _fecha(c_, c, 1500, sobre=True)
    # O que o colete cobre sai: some a briga entre os dois panos e metade dos triângulos.
    arv, N = pc.arvore(a), b.normais()
    coberto = np.array([arv.ray_cast(Vector(v - n * 0.012), Vector(n), 0.05)[3] is not None for v, n in zip(b.V, N)])
    b = b.corta(~coberto[b.T].all(1))
    pc.sombra_contato(b, pc.arvore(a), 0.45, 0.06)
    return pc.junta(a, b)


def _mapa_listra(rgb):
    v = pt._borra(np.clip(np.abs(rgb[..., 0] - rgb[..., 1]) * 6, 0, 1), rgb.shape[0] // 90)
    return v > 0.16


def _listrado(c, q):
    v = _mapa_listra(c.img("sys/clothes/male_casualsuit05/male_casualsuit05_diffuse.png", 1024))
    u = np.clip((q.UV.mean(1) * [1, -1] + [0, 1]) * 1024, 0, 1023).astype(int)
    return v[u[:, 1], u[:, 0]]


def top_camisa(c):
    cor, alfa, M, n, ln = _traje(c, "traje_camisa", "sys/clothes/male_casualsuit03", lambda i, rgb, M: np.ones(M.shape), contraste=0.55, usa=[0])
    pt.grava(c.tex, "traje_camisa", cor, alfa, M, n, ln)
    p = c.veste("sys/clothes/male_casualsuit03", "traje_camisa")
    return _fecha(p.corta(p.ilhas() == 0), c, 2900, sobre=True)


def _simples(c, nome, caminho, cor_arq, normal_arq, alvo, contraste=1.0, tinge=None, lado=1024, ln=1024, forca=0.4, sobre=False):
    p = c.veste(caminho, nome)
    rgb = c.img(os.path.join(caminho, cor_arq), lado)
    M, _ = pt.mapa(p, lado)
    a = np.ones((lado, lado)) if tinge is None else tinge(rgb)
    ref = M & (a > 0.5)
    L = pt.tingivel(rgb, ref if ref.any() else M, contraste)
    cor = L * a[..., None] + rgb * (1 - a[..., None])
    n = c.img(os.path.join(caminho, normal_arq), lado) if normal_arq else None
    pt.grava(c.tex, nome, cor, a, M, n, ln)
    return _fecha(p, c, alvo, forca, sobre)


def top_moletom(c):
    return _simples(c, "traje_sueter", "shirts01/clothes/toigo_fisherman_sweater", "shirt-knit.png", "shirt-knit-NORM.png", 2900, 1.3, sobre=True)


def bottom_cargo(c):
    return _simples(c, "traje_cargo", "pants01/clothes/cortu_cargo_pants", "cargo_pants_diff.png", "cargo_pants_norm.png", 2000, 0.8)


def bottom_moletom(c):
    return _simples(c, "traje_moletom", "pants01/clothes/toigo_wool_pants", "Pants_wool.png", None, 1700, 1.6, ln=512)


# --- Calçado --------------------------------------------------------------------

def _sem_meia(rgb):
    """A meia fica no canto de baixo da folha e não leva a cor do tênis."""
    n = rgb.shape[0]
    k = np.ones((n, n))
    k[int(0.84 * n):, int(0.75 * n):] = 0
    return k


def shoes_tenis(c):
    def tinge(rgb):   # o branco do cabedal recebe a cor; sola e forro ficam
        return np.clip((rgb.min(2) - 0.42) / 0.12, 0, 1) * (np.abs(rgb[..., 1] - rgb[..., 0]) < 0.12) * _sem_meia(rgb)
    return _simples(c, "sapato_tenis", "sys/clothes/shoes05", "shoes05_diffuse.png", None, 1900, 1.0, tinge)


def shoes_cano_alto(c):
    return _simples(c, "sapato_cano", "sys/clothes/shoes02", "shoes02_diffuse.png", None, 1900, 0.9,
                    lambda rgb: np.clip(1.15 - np.abs(rgb[..., 0] - rgb[..., 2]) * 4, 0, 1) * _sem_meia(rgb))


def shoes_bota(c):
    def tinge(rgb):
        return (rgb.max(2) < 0.34).astype(float)
    return _simples(c, "sapato_bota", "shoes01/clothes/toigo_ankle_boots_male", "BootsAnkleM.png", "BootsAnkle-norm.png", 2200, 1.0, tinge)


def shoes_chinelo(c):
    """Pé descalço sobre sola de borracha, com as tiras."""
    _textura_corpo(c)
    pe = c.pele(lambda q, w: _osso(w, "foot", "ball") > 0.3, "pele_corpo")
    pe = pc.simplifica(pe, 1700)
    pe.tinta[:] = 0.5
    pe.gordo[:] = 0
    pe.V[:, 1] += 0.016
    pc.sombra_contato(pe, c.arvore_pele(), 0.3, 0.05)
    partes = [pe]
    i_ball = pose.OSSOS.index("ball_l"), pose.OSSOS.index("ball_r")
    i_foot = pose.OSSOS.index("foot_l"), pose.OSSOS.index("foot_r")
    P = {b: x[1] for b, x in pose.globais().items()}
    for lado, sx in ((0, 1), (1, -1)):
        V = pe.V[(pe.V[:, 0] * sx > 0) & (pe.V[:, 1] < 0.09)]
        zs = np.linspace(V[:, 2].min() - 0.008, V[:, 2].max() + 0.010, 15)
        esq, dir_ = [], []
        for z in zs:
            f = V[np.abs(V[:, 2] - z) < 0.018]
            esq.append(f[:, 0].min() - 0.006)
            dir_.append(f[:, 0].max() + 0.006)
        # A sola acompanha a planta do pé, que no descanso fica com o calcanhar alto.
        planta = np.polyfit(zs, [V[np.abs(V[:, 2] - z) < 0.018][:, 1].min() for z in zs], 2)
        k = np.sqrt(np.clip(1 - np.abs(np.linspace(-1, 1, 15)) ** 5, 0.02, 1))
        meio, larg = (np.array(esq) + dir_) / 2, (np.array(dir_) - esq) / 2 * k
        anel = [(meio[i] - larg[i], zs[i]) for i in range(15)] + [(meio[i] + larg[i], zs[i]) for i in range(14, -1, -1)]
        sola = _solido(anel, 0.0, 0.020, P, i_foot[lado], i_ball[lado], ("ball_l", "ball_r")[lado])
        sola.V[:, 1] += np.polyval(planta, sola.V[:, 2]) - 0.016
        partes.append(sola)
        # Tiras: do vão do dedão aos dois lados do pé.
        zd = P[("ball_l", "ball_r")[lado]][2]
        dedo = np.array([meio[10] - sx * larg[10] * 0.42, 0.030, zd + 0.035])
        topo = V[np.abs(V[:, 2] - zd) < 0.02]
        for x in (esq[8], dir_[8]):
            a, b = dedo + [0, 0.008, 0], np.array([x + (0.004 if x < meio[8] else -0.004), np.polyval(planta, zd - 0.045) + 0.004, zd - 0.045])
            m = (a + b) / 2 + [0, 0.0, 0]
            f = pe.V[(np.hypot(pe.V[:, 0] - m[0], pe.V[:, 2] - m[2]) < 0.014)]
            m[1] = f[:, 1].max() + 0.004 if len(f) else 0.06
            partes.append(_tira([a, a * 0.5 + m * 0.5 + [0, 0.010, 0], m, m * 0.5 + b * 0.5 + [0, 0.012, 0], b], 0.0055, i_foot[lado], i_ball[lado], zd))
        del topo
    return pc.junta(*partes)


def _pesos_pe(V, f, b, z):
    W = np.zeros((len(V), len(pose.OSSOS)))
    t = np.clip((V[:, 2] - z) / 0.04 + 0.5, 0, 1)
    W[:, f], W[:, b] = 1 - t, t
    return W


def _solido(anel, y0, y1, P, f, b, nome):
    n = len(anel)
    A = np.array(anel)
    V = np.concatenate([np.column_stack([A[:, 0], np.full(n, y), A[:, 1]]) for y in (y0, y1)])
    T = []
    for i in range(n):
        j = (i + 1) % n
        T += [(i, j, n + j), (i, n + j, n + i)]
    m = n // 2
    for i in range(m - 1):   # tampas em faixas
        a, b2, c2, d = i, i + 1, n - 2 - i, n - 1 - i
        T += [(a, c2, b2), (a, d, c2), (n + a, n + b2, n + c2), (n + a, n + c2, n + d)]
    T = np.array(T)
    p = pc.Peca(V, _pesos_pe(V, f, b, P[nome][2]), T, np.full((len(T), 3, 2), 0.5), 1.0, MAT["liso"])
    N = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    if (N * (V[T].mean(1) - V.mean(0))).sum() < 0:
        p.T = p.T[:, ::-1]
    # Quina viva entre lateral e tampa.
    k = 2 * n
    q = [p.corta(np.arange(len(T)) < k), p.corta(np.arange(len(T)) >= k)]
    q[0].V = q[0].V * 1.0001
    r = pc.junta(*q)
    r.gordo[:] = 0
    return r


def _tira(pts, r, f, b, z):
    C = np.array(pts)
    V, T = [], []
    for i, c in enumerate(C):
        d = C[min(i + 1, len(C) - 1)] - C[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        l = np.cross(d, [0, 1, 0])
        l /= np.linalg.norm(l)
        u = np.cross(l, d)
        for a in np.arange(6) * np.pi / 3:
            V.append(c + l * np.cos(a) * r * 1.5 + u * np.sin(a) * r * 0.7)
    for i in range(len(C) - 1):
        for k in range(6):
            j = (k + 1) % 6
            a, b2, c2, d2 = i * 6 + k, i * 6 + j, i * 6 + 6 + j, i * 6 + 6 + k
            T += [(a, b2, c2), (a, c2, d2)]
    V, T = np.array(V), np.array(T)
    p = pc.Peca(V, _pesos_pe(V, f, b, z), T, np.full((len(T), 3, 2), 0.5), 1.0, MAT["liso"])
    p.gordo[:] = 0
    return p


# --- Cabelo e chapéu ------------------------------------------------------------

def _cabelo(c, nome, caminho, cor_arq, alvo, contraste=0.6, lado=1024, normal_arq=None, relevo=2.5, forca=0.35, piso=0.0):
    p = c.veste(caminho, nome)
    a = c.img(os.path.join(caminho, cor_arq), lado, "RGBA")
    M = a[..., 3] > 0.3
    cor = np.maximum(pt.tingivel(a[..., :3], M, contraste), pt.srgb(np.array(piso)))
    n = c.img(os.path.join(caminho, normal_arq), lado) if normal_arq else pt.relevo(pt._borra(cor.mean(2), 1), M, relevo)
    pt.grava(c.tex, nome, pt.sangra(cor, M), a[..., 3], None, n, lado // 2)
    p = pc.simplifica(p, alvo)
    _acaba_cabelo(c, p, forca)
    return p


def _acaba_cabelo(c, p, forca=0.35):
    p.gordo[:] = 0
    pc.sombra_contato(p, pc.arvore(p), forca, 0.05)
    topo, base = p.V[:, 1].max(), p.V[:, 1].min()
    p.ao *= 0.80 + 0.20 * np.clip((p.V[:, 1] - base) / (topo - base), 0, 1)   # raiz e nuca mais escuras


def hair_curto(c):
    return _cabelo(c, "cabelo_curto", "hair01/hair/culturalibre_hair_02", "male02_diffuse_black.png", 3000)


def hair_topete(c):
    p = c.veste("hair01/hair/culturalibre_hair_05", "liso")
    p = pc.simplifica(p, 3000)
    _acaba_cabelo(c, p, 0.8)
    return p


def hair_cacheado(c):
    a = _pasta("sys/hair/afro01", "iffuse.png")
    p = _cabelo(c, "cabelo_afro", "sys/hair/afro01", os.path.basename(a), 2192, 0.12, relevo=0.5, forca=0.0, piso=0.32)
    # Os tufos são cartões de pé: a luz bate como se fossem uma bola só.
    p.N = p.V - (p.V.min(0) + p.V.max(0)) / 2 + [0, 0.03, 0]
    p.N /= np.linalg.norm(p.N, axis=1, keepdims=True)
    return p


def hair_comprido(c):
    a = _pasta("hair01/hair/sonntag78_junglebook_hair", "png")
    return _cabelo(c, "cabelo_comprido", "hair01/hair/sonntag78_junglebook_hair", os.path.basename(a), 3000, 0.6)


def _sob_chapeu(faz):
    """Só o que aparece abaixo da aba."""
    def f(c):
        p = faz(c)
        cab = c.V[[i for i in np.flatnonzero(c.W[:, pose.OSSOS.index("Head")] > 0.9) if i < 13380]]
        topo = cab[:, 1].max()
        nivel = topo - 0.050 + (p.V[:, 2] - cab[:, 2].mean()) * 0.10
        r = p.apara(nivel - p.V[:, 1], 0.0)
        # O que fica debaixo do chapéu deita no couro cabeludo.
        arv = c.arvore_pele()
        for i, v in enumerate(r.V):
            t = np.clip((v[1] - (topo - 0.135)) / 0.03, 0, 1)
            if t > 0:
                co, n, _, d = arv.find_nearest(Vector(v))
                r.V[i] = v * (1 - t) + np.array(co + n * min(d, 0.004)) * t
        return pc.simplifica(r, 1100) if len(r.T) > 1100 else r
    return f


def hat_palha(c):
    p = c.veste("sys/clothes/fedora01", "palha")
    lado = 512
    M, _ = pt.mapa(p, lado)
    L = c.img("sys/clothes/fedora01/fedora_diffuse.png", lado) @ [0.3, 0.59, 0.11]
    yy, xx = np.mgrid[0:lado, 0:lado]
    trama = 0.5 + 0.5 * np.sin(xx * np.pi / 3.5) * np.sign(np.sin(yy * np.pi / 7))
    v = 0.75 + 0.30 * trama + 0.5 * (L - L[M].mean())
    cor = pt.srgb(pt.lin(np.array([0.90, 0.74, 0.44])) * v[..., None])
    _, h = pt.mapa(p, lado, p.V[:, 1:2])
    y0, y1 = p.V[:, 1].min(), p.V[:, 1].max()
    fita = M & (h[..., 0] > y0 + 0.34 * (y1 - y0)) & (h[..., 0] < y0 + 0.52 * (y1 - y0))
    cor[fita] = pt.srgb(pt.lin(np.array([0.62, 0.16, 0.11])) * (0.85 + 0.2 * trama[fita])[:, None])
    pt.grava(c.tex, "palha", cor, np.zeros((lado, lado)), M, pt.relevo(trama, M, 0.6), lado)
    p.gordo[:] = 0
    # Aba larga de chapéu de palha.
    centro = p.V.mean(0)
    aba = np.clip((y0 + 0.30 * (y1 - y0) - p.V[:, 1]) / (0.2 * (y1 - y0)), 0, 1)[:, None]
    p.V = p.V + (p.V - centro) * [0.22, 0, 0.18] * aba
    p.V[:, 1] += 0.008
    pc.sombra_contato(p, pc.arvore(p), 0.45, 0.1)
    return p


def hat_bone(c):
    p = c.veste("hats01/clothes/toigo_maga_hat", "liso")
    p = pc.simplifica(p, 1500)
    p.gordo[:] = 0
    p.tinta[p.UV[..., 1].mean(1) > 0.49] = 0.5   # as duas faces da aba ficam no alto da folha
    p.UV[:] = 0.5
    pc.sombra_contato(p, pc.arvore(p), 0.45, 0.08)
    return p


def _oculos(caminho, alvo):
    def f(c):
        p = pc.simplifica(c.veste(caminho, "liso"), alvo)
        p.gordo[:] = 0
        p.UV[:] = 0.5
        return p
    return f


TODAS = {
    "rosto": rosto, "pele_bracos": pele_bracos, "pele_maos": pele_maos, "pele_pernas": pele_pernas,
    "top_camiseta": top_camiseta, "top_moletom": top_moletom, "top_colete": top_colete, "top_camisa": top_camisa, "top_jaqueta": top_jaqueta,
    "bottom_calca": bottom_calca, "bottom_bermuda": bottom_bermuda, "bottom_cargo": bottom_cargo, "bottom_moletom": bottom_moletom,
    "shoes_tenis": shoes_tenis, "shoes_bota": shoes_bota, "shoes_cano_alto": shoes_cano_alto, "shoes_chinelo": shoes_chinelo,
    "hair_curto": hair_curto, "hair_topete": hair_topete, "hair_cacheado": hair_cacheado, "hair_comprido": hair_comprido,
    "hair_curto_chapeu": _sob_chapeu(hair_curto), "hair_topete_chapeu": _sob_chapeu(hair_topete),
    "hair_cacheado_chapeu": _sob_chapeu(hair_cacheado), "hair_comprido_chapeu": _sob_chapeu(hair_comprido),
    "hat_bone": hat_bone, "hat_palha": hat_palha,
    "face_oculos": _oculos("glasses01/clothes/spamrakuen_tbm_glasses_frames_01", 808),
    "face_escuros": _oculos("glasses01/clothes/spamrakuen_sagerfrogs_glasses_01", 760),
}
