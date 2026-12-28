"""Percursos de exame descritos por nós; vira lista de faixas e confere o que a
prova exige (Pare, travessia, conversão para os dois lados, quilometragem)."""
import heapq

import numpy as np

from linha import dire, raio_min


def _len(l):
    return float(np.linalg.norm(np.diff(np.array(l["pts"]), axis=0), axis=1).sum())


def caminho(lanes, a, b):
    """Mesma regra de RoadNet.path: menor caminho com mudança de faixa permitida."""
    fila, dist, veio = [(0.0, a)], {a: 0.0}, {}
    while fila:
        d, c = heapq.heappop(fila)
        if d > dist[c]:
            continue
        if c == b:
            break
        l = lanes[c]
        viz = [(n, _len(l)) for n in l["next"]]
        viz += [(l[k], 25.0) for k in ("left", "right") if l["change_" + k] and l[k] >= 0]
        for n, w in viz:
            if d + w < dist.get(n, 1e18):
                dist[n], veio[n] = d + w, c
                heapq.heappush(fila, (d + w, n))
    if b not in dist:
        return []
    out = [b]
    while out[-1] != a:
        out.append(veio[out[-1]])
    return out[::-1]


def rota(rede, id, nome, cats, nos, spot, park, spot_s=8.0, exame=True):
    """nos = ["45", "44", ...]: a prova começa na rua do 1º ao 2º nó e acaba na do penúltimo ao último."""
    via = []
    for k, (a, b) in enumerate(zip(nos, nos[1:])):
        i = -1
        if k + 2 < len(nos):                               # vira à esquerda depois: faixa de dentro
            u, w = rede.nos[b].p - rede.nos[a].p, rede.nos[nos[k + 2]].p - rede.nos[b].p
            if float(w @ dire(u)) < -0.4 * float(np.linalg.norm(u) * np.linalg.norm(w)):
                i = 0
        via.append(rede.faixa(a, b, i, 0.0 if k == 0 else 0.999))
    if spot:
        via[0] = rede.partida(spot, nos[0], nos[1], spot_s)
    if park:
        via[-1] = next(p["lane"] for p in rede.parking if p["id"] == park)
    L = rede.lanes
    todo = [via[0]]
    for a, b in zip(via, via[1:]):
        t = caminho(L, a, b)
        if not t:
            raise ValueError(f"{id}: sem caminho de {a} para {b}")
        todo += t[1:]
    metros = sum(_len(L[i]) for i in todo) - spot_s
    # Quem troca de faixa anda só um trecho de cada uma: desconta a dobra.
    for a, b in zip(todo, todo[1:]):
        if b in (L[a]["left"], L[a]["right"]):
            metros -= _len(L[a])
    paradas = {(s["lane"]): s["control"] for s in rede.stops if s["control"] != "none"}
    pare = sum(1 for i in todo if paradas.get(i) == "stop")
    cruz = {k for k, c in enumerate(rede.crosswalks) for i, _ in c["lanes"] if i in todo}
    vira = [L[i]["turn"] for i in todo if L[i]["junction"] >= 0]
    info = f"{id}: {metros:.0f} m, {pare} Pare, {len(cruz)} travessias, {vira.count('right')} dir, {vira.count('left')} esq, luz {sum(1 for i in todo if paradas.get(i) == 'light')}"
    info += f", raio mínimo {min(raio_min(np.array(L[i]['pts'])[:, [0, 2]]) for i in todo if L[i]['junction'] >= 0):.1f} m"
    justo = min((i for i in todo if L[i]["junction"] >= 0), key=lambda i: raio_min(np.array(L[i]["pts"])[:, [0, 2]]))
    info += f" ({L[justo]['road']} {L[justo]['turn']} {L[justo]['pts'][0]})"
    if exame and (not pare or not cruz or "right" not in vira or "left" not in vira):
        raise ValueError("percurso incompleto " + info)
    print("  ", info)
    rede.routes.append({"id": id, "name": nome, "cats": cats, "start": spot, "via": via, "park": park or "", "km": round(metros / 1000, 2)})
    return todo
