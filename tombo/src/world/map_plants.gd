class_name MapPlants
extends Node3D
## Plantas do mapa: uma MultiMesh por tipo e célula, para o corte por câmera
## funcionar sem um desenho para cada cacto isolado. Os números ficam na cena; a MultiMesh nasce ao carregar.

const LIB := "res://assets/props/plantas.glb"
const CELL := 50.0
const CELL_MAX := 200.0
const PER_CELL := 6.0            ## Planta espalhada junta mais terreno por desenho.
const LOW_HEIGHT := 2.0          ## Até aqui some de longe e não faz sombra.

## tipo -> [x, y, z, giro em graus, escala, ...]
@export var plants: Dictionary = {}


func _ready() -> void:
	var lib := (load(LIB) as PackedScene).instantiate()
	for kind: String in plants:
		var mesh := (lib.get_node(kind) as MeshInstance3D).mesh
		var low := mesh.get_aabb().size.y < LOW_HEIGHT
		var list: PackedFloat32Array = plants[kind]
		var cell := CELL
		var cells := _split(list, cell)
		while not low and cell < CELL_MAX and list.size() / 5.0 / cells.size() < PER_CELL:
			cell *= 2.0
			cells = _split(list, cell)
		for key: Vector2i in cells:
			_add(mesh, cells[key], low)
	lib.free()


func _split(list: PackedFloat32Array, cell: float) -> Dictionary:
	var cells := {}
	for i in range(0, list.size(), 5):
		var key := Vector2i(floori(list[i] / cell), floori(list[i + 2] / cell))
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(list[i + 3])).scaled(Vector3.ONE * list[i + 4]), Vector3(list[i], list[i + 1], list[i + 2]))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(xf)
	return cells


func _add(mesh: Mesh, xforms: Array, low: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if low:
		node.visibility_range_end = 70.0
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
