"""Utilidades compartilhadas pelos scripts do personagem (rodam com bpy 5.3)."""
import math
import os
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

AQUI = os.path.dirname(os.path.abspath(__file__))
PROJETO = os.path.dirname(os.path.dirname(AQUI))
BASE_GLB = os.path.join(AQUI, "base_ual2.glb")  # esqueleto + manequim CC0, sem animações

sys.path.insert(0, AQUI)
import sdf  # noqa: E402


def limpa_cena():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def importa_base():
    """Devolve (armature, manequim) do UAL2."""
    bpy.ops.import_scene.gltf(filepath=BASE_GLB)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    man = next(o for o in bpy.data.objects if o.name.startswith("Mannequin"))
    for o in list(bpy.data.objects):
        if o not in (arm, man):
            bpy.data.objects.remove(o)
    return arm, man


def objeto(nome, V, F):
    me = bpy.data.meshes.new(nome)
    me.from_pydata(np.asarray(V).tolist(), [], [list(map(int, q)) for q in F])
    me.update()
    ob = bpy.data.objects.new(nome, me)
    bpy.context.collection.objects.link(ob)
    return ob


def ativa(ob):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)


def de_sdf(nome, f, lo, hi, h=0.006, quads=None):
    """Campo -> malha de quads regulares (QuadriFlow), com os vértices de volta na superfície."""
    for t in range(6):
        V, F = sdf.malha(f, lo, hi, h * (1 - 0.043 * t))  # outra grade quando a remalha recusa a malha
        ob = objeto(nome, V, F)
        if not quads:
            return ob
        if remalha(ob, quads):
            projeta(ob, f)
            return ob
        bpy.data.objects.remove(ob)
    raise RuntimeError("QuadriFlow falhou em " + nome)


def remalha(ob, quads):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    ed = [e.calc_length() for e in bm.edges]
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=float(np.median(ed)) * 0.12)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    ativa(ob)
    r = bpy.ops.object.quadriflow_remesh(mode="FACES", target_faces=int(quads), use_mesh_symmetry=False, seed=1)
    return "FINISHED" in r


def de_sdf_fino(nome, f, lo, hi, h, alvo, sim=False, peso=None, fator=0.3):
    """Campo -> malha reduzida por colapso: guarda detalhe pequeno (dedos, orelha, nariz)."""
    V, F = sdf.malha(f, lo, hi, h)
    ob = objeto(nome, V, F)
    ativa(ob)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=h * 0.1)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    m = ob.modifiers.new("d", "DECIMATE")
    m.ratio = alvo / len(ob.data.polygons)
    m.use_symmetry = sim
    if peso is not None:
        g = ob.vertex_groups.new(name="_p")
        w = peso(verts(ob))
        for i, x in enumerate(w):
            g.add([i], 1.0 - 0.95 * float(x), "REPLACE")  # peso alto = guarda mais detalhe
        m.vertex_group = "_p"
        m.vertex_group_factor = fator
    bpy.ops.object.modifier_apply(modifier="d")
    ob.vertex_groups.clear()
    V = verts(ob)
    for _ in range(2):
        V = V - sdf.gradiente(f, V) * f(V)[:, None]
    poe_verts(ob, V)
    return ob


def verts(ob):
    a = np.empty(len(ob.data.vertices) * 3)
    ob.data.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)


def poe_verts(ob, V):
    ob.data.vertices.foreach_set("co", np.asarray(V, dtype=np.float32).ravel())
    ob.data.update()


def projeta(ob, f, passos=4, suaviza=1):
    """Volta os vértices à superfície do campo, relaxando a malha no plano tangente."""
    V = verts(ob)
    viz = vizinhos(ob)
    for p in range(passos):
        if p < passos - 1 and suaviza:
            m = media(V, viz)
            g = sdf.gradiente(f, V)
            d = m - V
            V = V + (d - (d * g).sum(1, keepdims=True) * g) * 0.5
        V = V - sdf.gradiente(f, V) * f(V)[:, None]
    poe_verts(ob, V)


def vizinhos(ob):
    e = np.empty(len(ob.data.edges) * 2, dtype=int)
    ob.data.edges.foreach_get("vertices", e)
    return e.reshape(-1, 2)


def media(X, E):
    """Média dos vizinhos por aresta (X pode ter várias colunas)."""
    s = np.zeros_like(X, dtype=float)
    n = np.zeros(len(X))
    np.add.at(s, E[:, 0], X[E[:, 1]])
    np.add.at(s, E[:, 1], X[E[:, 0]])
    np.add.at(n, E[:, 0], 1)
    np.add.at(n, E[:, 1], 1)
    n = np.maximum(n, 1)
    return s / (n[:, None] if X.ndim > 1 else n)


def simetriza(ob, eixo_tol=0.002):
    """Corta em x=0 e espelha o lado +X: metade dos vértices, simetria exata."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, 0), plane_no=(1, 0, 0), clear_inner=True, dist=eixo_tol)
    for vt in bm.verts:
        if abs(vt.co.x) < eixo_tol:
            vt.co.x = 0
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    r = bmesh.ops.duplicate(bm, geom=geom)
    novos = [g for g in r["geom"] if isinstance(g, bmesh.types.BMVert)]
    for vt in novos:
        vt.co.x = -vt.co.x
    bmesh.ops.reverse_faces(bm, faces=[g for g in r["geom"] if isinstance(g, bmesh.types.BMFace)])
    bmesh.ops.remove_doubles(bm, verts=[vt for vt in bm.verts if abs(vt.co.x) < 1e-5], dist=1e-4)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.update()


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


# --- Prévia rápida (Cycles CPU) -------------------------------------------------

def previa(saida, obs=None, vistas=((0, 5), (90, 5), (180, 5)), alvo=(0, 0, 0.95), alt=2.0, larg=None, px=420, amostras=12, cores=None):
    """Folha com várias vistas ortográficas. vistas = [(yaw, elevação)]; yaw 0 = de frente."""
    from PIL import Image
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = amostras
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 2
    larg = larg or alt
    sc.render.resolution_x = int(px * larg / alt)
    sc.render.resolution_y = px
    sc.view_settings.view_transform = "Standard"
    if "PrevCam" not in bpy.data.objects:
        cam = bpy.data.objects.new("PrevCam", bpy.data.cameras.new("PrevCam"))
        sc.collection.objects.link(cam)
        cam.data.type = "ORTHO"
        sol = bpy.data.objects.new("PrevSol", bpy.data.lights.new("PrevSol", "SUN"))
        sc.collection.objects.link(sol)
        sol.data.energy = 2.6
        sol.data.angle = 0.2
        sol.parent = cam
        sol.rotation_euler = (math.radians(-40), math.radians(35), 0)
        w = bpy.data.worlds.new("W")
        sc.world = w
        w.color = (0.35, 0.38, 0.45)
    cam = bpy.data.objects["PrevCam"]
    sc.camera = cam
    cam.data.ortho_scale = max(alt, larg)
    esconder = {}
    if obs is not None:
        for o in bpy.data.objects:
            if o.type == "MESH":
                esconder[o] = o.hide_render
                o.hide_render = o not in obs
    ims = []
    for i, (yaw, el) in enumerate(vistas):
        y, e = math.radians(yaw), math.radians(el)
        d = Vector((math.sin(y) * math.cos(e), -math.cos(y) * math.cos(e), math.sin(e)))
        cam.location = Vector(alvo) + d * 6
        cam.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
        sc.render.filepath = "%s_%d.png" % (saida[:-4], i)
        bpy.ops.render.render(write_still=True)
        ims.append(Image.open(sc.render.filepath).convert("RGB"))
    W = sum(i.width for i in ims)
    out = Image.new("RGB", (W, ims[0].height))
    x = 0
    for i in ims:
        out.paste(i, (x, 0))
        x += i.width
    out.save(saida)
    for i in range(len(vistas)):
        os.remove("%s_%d.png" % (saida[:-4], i))
    for o, h in esconder.items():
        o.hide_render = h


def material(nome, cor):
    m = bpy.data.materials.get(nome) or bpy.data.materials.new(nome)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    if b:
        b.inputs["Base Color"].default_value = (*cor, 1)
        b.inputs["Roughness"].default_value = 0.7
    m.diffuse_color = (*cor, 1)
    return m


def normais_do_campo(ob, f):
    """Normais suaves tiradas do campo: a luz ignora a triangulação."""
    n = sdf.gradiente(f, verts(ob), 1.5e-3)
    ob.data.normals_split_custom_set_from_vertices([tuple(x) for x in n])
