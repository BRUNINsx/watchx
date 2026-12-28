"""Gera os veículos: /opt/blender-venv/bin/python -I art/vehicles/build.py [modelo ...] [--sem-atlas] [--pecas]
Escreve assets/vehicles/<modelo>.glb, _lod1.glb, _lod2.glb e o JSON de medidas."""
import argparse
import sys
import time
from pathlib import Path

sys.path.append(str(Path(__file__).resolve().parent))    # o -I tira a pasta do caminho
import bpy  # noqa: E402  (antes de quem usa mathutils)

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
    ler = argparse.ArgumentParser()
    ler.add_argument("modelos", nargs="*", choices=[[], *specs.S], default=[])
    ler.add_argument("--sem-atlas", action="store_true")
    ler.add_argument("--pecas", action="store_true", help="lista as peças mais pesadas")
    op = ler.parse_args()
    if not op.sem_atlas:
        atlas.draw(str(Path(specs.OUT) / "atlas.png"))
    for nome in op.modelos or specs.S:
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
        if op.pecas:
            print(sorted(((p[0].tris(), n) for n, p in mods[0].pecas.items()), reverse=True)[:24])
        for a in solido.AVISOS:
            print("  aviso:", a)
        solido.AVISOS.clear()
        print(f"{nome}: {tris} em {time.time() - t:.1f} s", flush=True)


main()
