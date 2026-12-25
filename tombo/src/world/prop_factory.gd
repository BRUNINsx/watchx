class_name PropFactory
extends RefCounted
## Cria objetos a partir de data/props.json. Malhas vêm todas de um .glb só;
## formas de colisão vêm dos dados e são compartilhadas entre cópias iguais.

const MODELS := "res://assets/props/objetos.glb"

## Atrito e quique por material.
const SURFACE := {
	"wood": [0.65, 0.05], "metal": [0.45, 0.08], "rubber": [1.0, 0.6], "concrete": [0.8, 0.0],
	"plastic": [0.5, 0.2], "glass": [0.4, 0.0], "cloth": [0.8, 0.0], "food": [0.5, 0.15], "cardboard": [0.55, 0.02],
}
const MECHANISMS := {
	"trampolim": "res://src/world/mechanisms/trampoline.gd",
	"ventilador": "res://src/world/mechanisms/fan.gd",
	"martelo": "res://src/world/mechanisms/hammer.gd",
	"pendulo": "res://src/world/mechanisms/pendulum.gd",
	"esteira": "res://src/world/mechanisms/conveyor.gd",
	"plataforma": "res://src/world/mechanisms/moving_platform.gd",
	"canhao": "res://src/world/mechanisms/cannon.gd",
}

static var _meshes: Dictionary = {}      # nome do nó no .glb -> Mesh
static var _shapes: Dictionary = {}      # "id@escala" -> Array[[Shape3D, Transform3D]]
static var _surfaces: Dictionary = {}    # material -> PhysicsMaterial


static func create(id: String) -> Prop:
	if not Catalog.has("props", id):
		push_error("PropFactory: objeto desconhecido '%s'" % id)
		return null
	var p := Prop.new()
	p.setup(id)
	return p


## Malha de um objeto ou de uma parte dele ("ventilador__helice").
static func mesh(id: String) -> Mesh:
	if _meshes.is_empty():
		var scene := (load(MODELS) as PackedScene).instantiate()
		for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(node.name)] = (node as MeshInstance3D).mesh
		scene.free()
	return _meshes.get(id)


static func mesh_node(id: String, small := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = id.get_slice("__", 1) if "__" in id else "Mesh"
	node.mesh = mesh(id)
	# Cada objeto é um desenho a mais (dois com sombra): longe, some.
	node.visibility_range_end = 48.0 if small else 105.0
	node.visibility_range_end_margin = 5.0
	return node


## Prop.setup() chama: visual, colisão, material físico, assentos e mecanismo.
static func dress(p: Prop) -> void:
	var def := p.def
	var model := String(def.get("model", p.prop_id))
	p.visual = Node3D.new()
	p.visual.name = "Visual"
	p.add_child(p.visual)
	var node := mesh_node(model, float(def.get("radius", 1.0)) < 0.6)
	p.visual.add_child(node)
	for extra: String in def.get("parts", []):
		p.visual.add_child(mesh_node(model + "__" + extra))
	p.physics_material_override = surface(String(def.get("material", "concrete")))
	p.set_meta("surface", String(def.get("surface", "metal")))
	p.continuous_cd = bool(def.get("ccd", false))
	p.angular_damp = float(def.get("angular_damp", 0.1))
	apply_shapes(p)
	for seat: Array in def.get("seats", []):
		SeatPoint.add_to(p, Vector3(seat[0], seat[1], seat[2]))
	if def.has("ladder"):
		var l: Array = def.ladder
		LadderArea.add_to(p, Vector3(l[0], l[1], l[2]), float(l[3]), float(l[4]))
	if def.has("mech"):
		p.mechanism = (load(MECHANISMS[def.mech]) as GDScript).new()
		p.mechanism.name = "Mechanism"
		p.mechanism.prop = p
		p.add_child(p.mechanism)


## (Re)cria as formas no tamanho atual do objeto.
static func apply_shapes(p: Prop) -> void:
	for owner_id: int in p.get_shape_owners():
		p.shape_owner_clear_shapes(owner_id)
		p.remove_shape_owner(owner_id)
	for pair: Array in shapes_for(p.prop_id, p.scale_factor):
		var owner_id := p.create_shape_owner(p)
		p.shape_owner_set_transform(owner_id, pair[1])
		p.shape_owner_add_shape(owner_id, pair[0])
	if p.def.has("com"):
		p.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
		p.center_of_mass = _v(p.def.com) * p.scale_factor


static func shapes_for(id: String, s := 1.0) -> Array:
	var key := "%s@%.3f" % [id, s]
	if not _shapes.has(key):
		var out: Array = []
		for entry: Array in Catalog.get_def("props", id).get("shapes", []):
			out.append(make_shape(entry, s))
		_shapes[key] = out
	return _shapes[key]


## [tipo, medidas, centro, rotação em graus]. Tipos: box, cyl (raio, altura), sphere, hull (pontos).
static func make_shape(entry: Array, s := 1.0) -> Array:
	var size: Variant = entry[1]
	var shape: Shape3D
	match String(entry[0]):
		"box":
			shape = BoxShape3D.new()
			(shape as BoxShape3D).size = _v(size) * s
		"cyl":
			shape = CylinderShape3D.new()
			(shape as CylinderShape3D).radius = float(size[0]) * s
			(shape as CylinderShape3D).height = float(size[1]) * s
		"sphere":
			shape = SphereShape3D.new()
			(shape as SphereShape3D).radius = float(size[0]) * s
		"hull":
			shape = ConvexPolygonShape3D.new()
			var pts := PackedVector3Array()
			for p: Array in size:
				pts.append(_v(p) * s)
			(shape as ConvexPolygonShape3D).points = pts
	var basis := Basis()
	if entry.size() > 3:
		basis = Basis.from_euler(_v(entry[3]) * PI / 180.0)
	return [shape, Transform3D(basis, (_v(entry[2]) if entry.size() > 2 else Vector3.ZERO) * s)]


static func surface(kind: String) -> PhysicsMaterial:
	if not _surfaces.has(kind):
		var values: Array = SURFACE.get(kind, [0.6, 0.05])
		var m := PhysicsMaterial.new()
		m.friction = values[0]
		m.bounce = values[1]
		_surfaces[kind] = m
	return _surfaces[kind]


static func _v(a: Variant) -> Vector3:
	return Vector3(a[0], a[1], a[2])
