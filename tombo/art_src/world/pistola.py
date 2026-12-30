"""Pistola do Sandbox. Uso (da pasta tombo): /opt/blender-venv/bin/python -I art_src/world/pistola.py
Cano para -Z do jogo (+Y do Blender), origem no punho."""
import os
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name, color, metal, rough):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*color, 1)
    p.inputs["Metallic"].default_value = metal
    p.inputs["Roughness"].default_value = rough
    return m


STEEL = mat("aco", (.10, .105, .12), .85, .34)
DARK = mat("armacao", (.035, .036, .04), .1, .62)
GRIP = mat("cabo", (.02, .02, .022), 0, .88)
MARK = mat("mira", (.95, .33, .05), 0, .5)
parts = []


def prism(points, width, m, bevel=.0018):
    """Perfil lateral (y, z) com largura em x."""
    n = len(points)
    v = [(-width / 2, y, z) for y, z in points] + [(width / 2, y, z) for y, z in points]
    f = [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    me = bpy.data.meshes.new("p")
    me.from_pydata(v, [], f)
    me.materials.append(m)
    o = bpy.data.objects.new("p", me)
    bpy.context.collection.objects.link(o)
    b = o.modifiers.new("b", "BEVEL")
    b.width, b.segments, b.limit_method = bevel, 2, "ANGLE"
    parts.append(o)


def tube(y0, y1, z, r, m):
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=r, depth=y1 - y0, location=(0, (y0 + y1) / 2, z), rotation=(1.5708, 0, 0))
    o = bpy.context.object
    o.data.materials.append(m)
    parts.append(o)


prism([(-.045, .052), (.148, .052), (.150, .056), (.150, .078), (.146, .083), (-.043, .083), (-.047, .076)], .026, STEEL, .003)      # ferrolho
prism([(-.040, .036), (.138, .036), (.140, .051), (-.045, .051)], .024, DARK)                                                       # armação
prism([(-.052, -.062), (-.012, -.068), (.012, .036), (-.040, .036), (-.049, .040), (-.040, .020)], .029, GRIP, .005)                 # cabo
prism([(-.056, -.071), (-.010, -.078), (-.011, -.068), (-.053, -.062)], .031, DARK)                                                  # carregador
for ring in ([(.010, .010), (.050, .006), (.050, .011), (.012, .015)], [(.050, .006), (.062, .018), (.057, .021), (.049, .011)], [(.062, .018), (.062, .037), (.057, .037), (.057, .020)]):
    prism(ring, .010, DARK, .001)                                                                                                    # guarda-mato
prism([(.026, .036), (.033, .036), (.030, .024), (.034, .015), (.029, .014), (.025, .025)], .007, STEEL, .001)                       # gatilho
for i in range(6):
    prism([(-.038 + i * .006, .057), (-.035 + i * .006, .057), (-.035 + i * .006, .079), (-.038 + i * .006, .079)], .0275, DARK, .0004)   # ranhuras
prism([(.060, .064), (.088, .064), (.088, .0825), (.060, .0825)], .0268, DARK, .001)                                                 # janela
tube(.140, .156, .067, .0068, STEEL)
tube(.1545, .1565, .067, .0045, GRIP)
prism([(.134, .083), (.141, .083), (.139, .090), (.136, .090)], .004, MARK, .0005)
for x in (-1, 1):
    prism([(-.040, .083), (-.031, .083), (-.033, .090), (-.039, .090)], .005, DARK, .0005)
    parts[-1].location.x = x * .0062

bpy.ops.object.select_all(action="DESELECT")
for o in parts:
    o.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
bpy.ops.object.convert(target="MESH")
bpy.ops.object.join()
o = bpy.context.object
o.name = "pistola"
bpy.ops.object.shade_smooth_by_angle(angle=.6)
bpy.ops.export_scene.gltf(filepath=os.path.join(os.getcwd(), "assets/props/pistola.glb"), export_yup=True, use_selection=True, export_apply=True)
print("pistola", len(o.data.polygons), "faces")
