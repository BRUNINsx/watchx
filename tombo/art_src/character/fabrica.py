"""Do campo de distância à peça aberta (Peca): por colapso ou por quads regulares."""
import comum
from peca import abre

BRANCO_C, PRETO, CINZA = (0.96, 0.95, 0.92), (0.085, 0.09, 0.11), (0.55, 0.57, 0.62)
AMARELO, VERMELHO = (1.0, 0.76, 0.10), (0.90, 0.24, 0.19)


def fina(nome, f, lo, hi, h, tris, cortes=(), tipo="corpo", peso=None, sim=False, **kw):
    """Peça por colapso: guarda detalhe pequeno. sim=True espelha a metade esquerda."""
    ob = comum.de_sdf_fino(nome, f, lo, hi, h, tris, peso=peso)
    if sim:
        comum.simetriza(ob)
    p = abre(ob, f, cortes, tipo=tipo, **kw)
    comum.bpy.data.objects.remove(ob)
    return p


def pano(nome, f, lo, hi, quads, cortes, tipo="pano", h=0.007, sim=True, **kw):
    """Peça por quads regulares: deforma limpo."""
    ob = comum.de_sdf(nome, f, lo, hi, h, quads)
    if sim:
        comum.simetriza(ob)
        comum.projeta(ob, f, 1, 0)
    p = abre(ob, f, cortes, tipo=tipo, **kw)
    comum.bpy.data.objects.remove(ob)
    return p
