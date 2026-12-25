class_name DebrisPool
extends Node3D
## Cacos de tudo que quebra. Quantidade fixa (Quality.debris_limit), corpos
## reaproveitados e uma MultiMesh por tipo de caco: no máximo ~9 desenhos.

const MODELS := "res://assets/props/cacos.glb"
const LIFE := 7.0
const FADE := 0.7
## Tamanho (m) dos lados da malha de caco, por tipo; igual a art_src/world/objetos.py.
const DIMS := {
	"madeira": Vector3(1, 0.22, 0.5), "tijolo": Vector3(1, 0.6, 0.6), "concreto": Vector3(1, 0.75, 0.85),
	"metal": Vector3(1, 0.10, 0.8), "plastico": Vector3(1, 0.16, 0.8), "vidro": Vector3(1, 0.03, 0.8),
	"polpa": Vector3(1, 0.7, 0.8), "papelao": Vector3(1, 0.03, 0.8), "terra": Vector3(1, 0.8, 0.9),
}

static var _instance: DebrisPool

class Shard:
	var body: RigidBody3D
	var shape: BoxShape3D
	var kind := ""
	var size := Vector3.ONE
	var age := INF

var _shards: Array[Shard] = []
var _next := 0
var _layers: Dictionary = {}   # tipo -> MultiMeshInstance3D
var _active := 0


## O pool é um só e mora no mapa (ou na raiz, em cenas soltas).
static func of(node: Node) -> DebrisPool:
	if not is_instance_valid(_instance) or not _instance.is_inside_tree():
		_instance = DebrisPool.new()
		_instance.name = "DebrisPool"
		var home: Node = Game.gameplay if is_instance_valid(Game.gameplay) else node.get_tree().root
		home.add_child(_instance)
	return _instance


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var limit := Quality.debris_limit()
	var scene := (load(MODELS) as PackedScene).instantiate()
	for kind: String in DIMS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = (scene.get_node(kind) as MeshInstance3D).mesh
		mm.instance_count = limit
		mm.custom_aabb = AABB(Vector3(-400, -60, -400), Vector3(800, 200, 800))
		for i in limit:
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.visible = false
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_layers[kind] = node
	scene.free()
	for i in limit:
		_shards.append(_make_shard())


func _make_shard() -> Shard:
	var s := Shard.new()
	s.body = RigidBody3D.new()
	s.body.collision_layer = Layers.DEBRIS
	s.body.collision_mask = Layers.MASK_DEBRIS
	# Caco guardado sai do espaço físico: custo zero.
	s.body.disable_mode = CollisionObject3D.DISABLE_MODE_REMOVE
	s.body.process_mode = Node.PROCESS_MODE_DISABLED
	s.body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var cs := CollisionShape3D.new()
	s.shape = BoxShape3D.new()
	cs.shape = s.shape
	s.body.add_child(cs)
	add_child(s.body)
	return s


func active_count() -> int:
	return _active


## Espalha os cacos do objeto pelo volume dele.
func shatter(p: Prop, push: Vector3) -> void:
	var spec: Array = p.def.get("debris", [])
	if spec.is_empty():
		return
	var kind := String(spec[0])
	var tint := Color(String(spec[3])) if spec.size() > 3 else Color.WHITE
	var box: Array = p.def.get("size", [0.6, 0.6, 0.6])
	var dims := Vector3(box[0], box[1], box[2]) * p.scale_factor
	# Nunca toma o pool inteiro de uma vez.
	var count := mini(int(spec[1]), maxi(_shards.size() / 3, 4))
	for i in count:
		var local := Vector3(randf_range(-0.42, 0.42) * dims.x, randf_range(0.1, 0.95) * dims.y, randf_range(-0.42, 0.42) * dims.z)
		var at := p.global_transform * local
		var out := (at - p.global_transform * Vector3(0, dims.y * 0.5, 0)).normalized()
		var vel := p.linear_velocity * 0.6 + push * randf_range(0.5, 1.2) + out * randf_range(0.8, 2.6) + Vector3.UP * randf_range(0.5, 2.5)
		var length := float(spec[2]) * p.scale_factor * randf_range(0.55, 1.15)
		var size: Vector3 = Vector3(length, length * randf_range(0.7, 1.1), length * randf_range(0.6, 1.1))
		spawn(kind, Transform3D(p.global_basis * Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), at), size, vel, tint)


func spawn(kind: String, xf: Transform3D, size: Vector3, vel: Vector3, tint := Color.WHITE) -> void:
	var s := _shards[_next]
	if not s.kind.is_empty():
		_hide(_next)
	s.kind = kind
	s.size = size
	s.age = 0.0
	_active += 1
	s.shape.size = (DIMS[kind] as Vector3 * size).max(Vector3.ONE * 0.03)
	s.body.process_mode = Node.PROCESS_MODE_INHERIT
	s.body.mass = clampf(size.x * size.y * size.z * 60.0, 0.2, 20.0)
	s.body.global_transform = xf.orthonormalized()
	s.body.linear_velocity = vel
	s.body.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	s.body.reset_physics_interpolation()
	var layer: MultiMeshInstance3D = _layers[kind]
	layer.visible = true
	layer.multimesh.set_instance_color(_next, tint.lightened(randf_range(0.0, 0.12)) if randf() > 0.5 else tint.darkened(randf_range(0.0, 0.18)))
	_next = (_next + 1) % _shards.size()


## Some com todos (reinício da fase).
func clear() -> void:
	for i in _shards.size():
		if not _shards[i].kind.is_empty():
			_hide(i)


func _hide(i: int) -> void:
	var s := _shards[i]
	var layer: MultiMeshInstance3D = _layers[s.kind]
	layer.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	var kind := s.kind
	s.kind = ""
	s.age = INF
	s.body.process_mode = Node.PROCESS_MODE_DISABLED
	_active -= 1
	layer.visible = _shards.any(func(o: Shard) -> bool: return o.kind == kind)


func _process(delta: float) -> void:
	if _active == 0:
		return
	for i in _shards.size():
		var s := _shards[i]
		if s.kind.is_empty():
			continue
		s.age += delta
		if s.age > LIFE + FADE:
			_hide(i)
			continue
		var k := 1.0 - clampf((s.age - LIFE) / FADE, 0.0, 1.0)
		if s.body.sleeping and k == 1.0 and s.age > 1.0:
			continue
		var xf := s.body.get_global_transform_interpolated()
		xf.basis = xf.basis.scaled_local(s.size * k)
		(_layers[s.kind] as MultiMeshInstance3D).multimesh.set_instance_transform(i, xf)
