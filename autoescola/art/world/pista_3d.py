"""Geometria da pista da autoescola."""
from cena3d import Cena, grava
from cidade import salvar
from malha3d import Malha
from piso3d import Piso, chao
from pintura import Pintura
import pista_rede


def gera():
    r, c, s = pista_rede.montar()
    piso, pred, miu = Piso(r.altura), Malha(), Malha()
    cena = Cena(piso)
    chao(piso, r, c)
    Pintura(r, c).tudo().deita(piso, c.asfalto.union(c.patios[0][0]))
    salvar(r, "pista")
    grava("pista", piso, pred, miu, cena, pista_rede.LIMITE)
