"""Geometria da Vila Aurora."""
import numpy as np

import cidade
import cidade_especiais
import cidade_rede as cr
import fundo
import predios
from cena3d import Cena, grava
from malha3d import Malha
from piso3d import Piso, chao
from pintura import Pintura
from placas3d import Rua3D

ARVORES = {cr.AVENIDA: ["palmeira", "oiti"], cr.ACACIAS: ["sibipiruna", "ipe"], cr.ANSELMO: ["oiti"], cr.ROSARIO: ["oiti", "ipe_roxo"], cr.LARANJ: ["oiti", "sibipiruna"],
           cr.IPES: ["ipe", "ipe_roxo"], cr.JASMINS: ["ipe", "oiti"], cr.VIOLETAS: ["ipe_roxo", "sibipiruna"], cr.ESTACAO: ["oiti"], cr.MIRANTE: ["sibipiruna"],
           cr.SERRA: ["sibipiruna", "oiti"], cr.CAMPO: ["sibipiruna"], cr.PERIM: ["oiti"], cr.AGOSTO: ["oiti"]}
PECAS = {cr.AVENIDA: ["lixeira", "orelhao", "banco"], cr.COMERCIO: ["lixeira", "orelhao", "banco"], cr.AGOSTO: ["lixeira", "banco"], cr.ROSARIO: ["lixeira", "orelhao"],
         cr.ESTACAO: ["lixeira"], cr.LARANJ: ["lixeira"]}


def gera():
    r, c, ls, esp, s = cidade.montar()
    piso, pred, miu = Piso(r.altura), Malha(), Malha()
    cena = Cena(piso)
    pisos = predios.constroi(pred, cena, piso, ls)
    pisos += cidade_especiais.constroi(pred, miu, cena, piso, esp, c)
    rb = chao(piso, r, c, pisos)
    Pintura(r, c).tudo().deita(piso)
    rng = np.random.default_rng(77)
    rua = Rua3D(r, c, piso, miu, cena, rb, rng)
    rua.placas()
    rua.semaforos(s.semaforos)
    rua.radares(s.radares)
    rua.onibus()
    rua.postes()
    rua.espalha(PECAS, rng)
    rua.arvores(ARVORES, rng)
    longe = Malha()
    fundo.horizonte(longe, cena, piso, cr.LIMITE, rng)
    cidade.salvar(r, "cidade")
    grava("cidade", piso, pred, miu, cena, cr.LIMITE, fundo=longe)
