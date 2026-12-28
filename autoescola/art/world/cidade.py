"""Gera a malha da cidade (data/maps/cidade.json). `--desenho arq.png` mostra o mapa."""
import json
import os
import sys

import chao2d
import cidade_lotes
import cidade_rede
import confere
import lotes
import sinais
from percursos import rota

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../..")


def percursos(r):
    leve, moto = ["B", "A", "ACC"], ["A", "ACC", "B"]
    n = lambda t: t.split()
    r.partida("start", "43", "53", 38)
    rota(r, "b1", "Percurso 1: Rosário e rotatória", leve, n("43 53 54 44 34 24 25 35 45 55 65 66 56 46"), "exame_1", "vaga_e1", 22)
    rota(r, "b2", "Percurso 2: centro e escola", leve, n("47 46 45 44 43 42 41 31 32 33 34 35 25 26 36"), "exame_2", "vaga_e2", 30)
    rota(r, "b3", "Percurso 3: avenida e jardim", leve, n("26 36 46 56 55 54 44 43 33 34 24 25 35 45"), "exame_3", "vaga_e3", 14)
    rota(r, "a1", "Percurso da moto: Ipês e comércio", moto, n("45 46 56 55 45 35 36 37 27 26 25 35 45 46 56"), "exame_moto", "vaga_m1", 30)
    pes, p1, p2, e1 = ["C", "D"], *cidade_rede.PESADOS
    rota(r, "p1", "Pesados 1: avenida e perimetral", ["D", "C"], p1, "exame_pesado", "vaga_p1", 12)
    rota(r, "p2", "Pesados 2: operários", pes, p2, "exame_pesado", "vaga_p3", 12)
    rota(r, "e1", "Conjunto: distrito industrial", ["E", "C", "D"], e1, "exame_pesado", "vaga_p1", 12)


def montar():
    r = cidade_rede.rede().montar()
    c = chao2d.Chao(r, cidade_rede.LIMITE)
    ls, esp = cidade_lotes.quadras(r, c)
    ent = cidade_lotes.entradas_especiais(esp)
    lotes.guias_dos_lotes(r, ls + ent)
    lotes.vagas_de_rua(r, 0.35)
    percursos(r)
    s = sinais.Sinais(r)
    s.nos()
    s.ruas()
    for a, b, m in (("24", "34", 42), ("64", "54", 60), ("67", "75", 190), ("73", "61", 150)):
        s.radar(a, b, m)
    s.afasta(c)
    sinais.zonas_de_rua(r)
    return r, c, ls, esp, s


def salvar(r, nome):
    os.makedirs(os.path.join(RAIZ, "data/maps"), exist_ok=True)
    with open(os.path.join(RAIZ, f"data/maps/{nome}.json"), "w") as f:
        json.dump(r.json(), f, separators=(",", ":"), ensure_ascii=False)


if __name__ == "__main__":
    r, c, ls, esp, s = montar()
    j = r.json()
    for e in confere.malha(j):
        print("ERRO", e)
    print(len(j["lanes"]), "faixas", len(j["parking"]), "vagas", len(j["signs"]), "placas", len(ls), "lotes")
    salvar(r, "cidade")
    if "--desenho" in sys.argv:
        ex = [([lotes.mundo(l, 0), lotes.mundo(l, l["w"]), lotes.mundo(l, l["w"], l["d"]), lotes.mundo(l, 0, l["d"])], (150, 90, 40)) for l in ls]
        ex += [([(q[0], q[1]), (q[2], q[1]), (q[2], q[3]), (q[0], q[3])], (160, 0, 160)) for q in esp.values()]
        confere.desenhar(j, sys.argv[sys.argv.index("--desenho") + 1], 2.2, c, ex)
