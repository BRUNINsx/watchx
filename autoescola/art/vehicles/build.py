"""Gera os veículos: /opt/blender-venv/bin/python -I art/vehicles/build.py [modelo ...] [--lod=0,1,2]
Escreve assets/vehicles/<modelo>.glb, _lod1.glb, _lod2.glb e o JSON de medidas."""
import os
import sys
import time

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
import bpy  # noqa: E402  (tem de vir antes de mathutils)

import atlas  # noqa: E402
import saida  # noqa: E402
import solido  # noqa: E402
import specs  # noqa: E402


def familia(nome):
    if specs.S[nome]["kind"] == "car":
        import carro
        from carros import FICHAS
        return carro.construir, FICHAS[nome]
    if specs.S[nome]["kind"] == "moto":
        import moto
        from motos import FICHAS
        return moto.construir, FICHAS[nome]
    import pesado
    from pesados import FICHAS
    return pesado.construir, FICHAS[nome]


def main():
    nomes = [a for a in sys.argv[1:] if not a.startswith("--")] or list(specs.S)
    if "--sem-atlas" not in sys.argv:
        atlas.draw(os.path.join(specs.OUT, "atlas.png"))
    for nome in nomes:
        t = time.time()
        bpy.ops.wm.read_factory_settings(use_empty=True)
        fn, ficha = familia(nome)
        mods = fn(nome, ficha)
        extra, tris = {}, {}
        for i, m in enumerate(mods[:3]):
            saida.grava(m, specs.OUT, "" if i == 0 else f"_lod{i}", amostras=32 if i == 0 else 12)
            tris[str(i)] = m.tris()
        for i, m in enumerate(mods[3:]):                       # reboque
            saida.grava(m, specs.OUT, "" if i == 0 else f"_lod{i}", amostras=32 if i == 0 else 12)
            tris[str(i)] += m.tris()
        extra["tris"] = tris
        if hasattr(mods[0], "cabine"):
            extra["cabin"] = mods[0].cabine
        extra.update(getattr(mods[0], "medidas", {}))
        specs.write_meta(nome, extra)
        if "--pecas" in sys.argv:
            print(sorted(((p[0].tris(), n) for n, p in mods[0].pecas.items()), reverse=True)[:24])
        for a in solido.AVISOS:
            print("  aviso:", a)
        solido.AVISOS.clear()
        print(f"{nome}: {tris} em {time.time() - t:.1f} s", flush=True)


main()
