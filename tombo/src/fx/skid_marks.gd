class_name SkidMarks
extends Node3D
## Marcas de pneu numa única malha instanciada (1 chamada de desenho). Cada
## instância é um trecho com quatro cantos livres: a malha base tem os vértices
## em 0, X, Y e Z, então a matriz do trecho *é* a lista de cantos, e trechos
## vizinhos dividem a mesma borda, sem fresta na curva.

const STEP := 0.22          ## comprimento de um trecho (m)
const STEP_SOFT := 0.7      ## sulco em chão fofo é longo: trecho maior, menos vagas
const BREAK := 1.6          ## salto maior que isto começa outra marca
const LIFT := 0.018
const SMOKERS := 4

class Wheel:
	var left: Vector3
	var right: Vector3
	var center: Vector3
	var strength := 0.0
	var slot := -1           ## trecho aberto, que ainda estica
	var ready := false
	var stamp := 0.0
	var smoker := -1
	var tint := Color.TRANSPARENT

var capacity := 1024

var _mm := MultiMesh.new()
var _material := ShaderMaterial.new()
var _head := -1
var _clock := 0.0
var _wheels := {}
var _smoke: Array[GPUParticles3D] = []
var _smoke_owner: PackedInt64Array = []


func _ready() -> void:
	capacity = 512 if Quality.preset == "low" else 1024
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = _base_mesh()
	_mm.instance_count = capacity
	_mm.custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1000, 4000))
	_material.shader = preload("res://src/fx/skid.gdshader")
	_material.set_shader_parameter(&"capacity", float(capacity))
	var node := MultiMeshInstance3D.new()
	node.multimesh = _mm
	node.material_override = _material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)
	clear()


## `strength` escurece a marca; `dust` (se dado) manda na fumaça ou poeira.
func mark(id: int, pos: Vector3, normal: Vector3, width: float, strength: float, ground := {}, dust := -1.0) -> void:
	var w: Wheel = _wheels.get(id)
	if strength <= 0.0:
		if w:
			_release_smoke(w)
			_wheels.erase(id)
		return
	var p := pos + normal * LIFT
	if w == null:
		w = Wheel.new()
		_wheels[id] = w
		w.center = p
	w.stamp = _clock
	_puff(w, id, pos, strength if dust < 0.0 else dust, ground)
	var move := p - w.center
	var dist := move.length()
	if dist > BREAK:
		w.ready = false
		w.slot = -1
		w.center = p
		return
	if dist < 0.04:
		return
	var side := move.cross(normal).normalized() * width * 0.5
	if not w.ready:
		w.left = w.center - side
		w.right = w.center + side
		w.strength = 0.0      # a marca nasce fraca, não com um corte
		w.ready = true
	if w.slot < 0:
		_head = (_head + 1) % capacity
		w.slot = _head
		_material.set_shader_parameter(&"head", float(_head))
	var l := p - side
	var r := p + side
	_mm.set_instance_transform(w.slot, strip(w.left, w.right, l, r))
	_mm.set_instance_custom_data(w.slot, Color(w.strength, strength, 0.0, float(ground.get("tone", 0))))
	if dist >= (STEP if int(ground.get("tone", 0)) == 0 else STEP_SOFT):
		w.left = l
		w.right = r
		w.center = p
		w.strength = strength
		w.slot = -1


## Pegada solta. `kind` 1 = pé esquerdo, 2 = direito.
func footprint(pos: Vector3, ahead: Vector3, normal: Vector3, kind: int, tone: int, strength: float) -> void:
	var f := (ahead - normal * ahead.dot(normal)).normalized()
	var side := f.cross(normal) * 0.062
	var p := pos + normal * (LIFT + 0.004)
	f *= 0.15
	_head = (_head + 1) % capacity
	_material.set_shader_parameter(&"head", float(_head))
	_mm.set_instance_transform(_head, strip(p - f - side, p - f + side, p + f - side, p + f + side))
	_mm.set_instance_custom_data(_head, Color(strength, strength, float(kind), float(tone)))


func active_wheels() -> int:
	return _wheels.size()


func clear() -> void:
	for w: Wheel in _wheels.values():
		_release_smoke(w)
	_wheels.clear()
	var flat := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0, -400, 0))
	for i in capacity:
		_mm.set_instance_transform(i, flat)
		_mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
	_head = -1


## Roda que sumiu sem avisar (carro apagado) não pode segurar um emissor.
func _process(delta: float) -> void:
	_clock += delta
	if _wheels.is_empty():
		return
	var limit := _clock - 0.4
	for id: int in _wheels.keys():
		var w: Wheel = _wheels[id]
		if w.stamp < limit:
			_release_smoke(w)
			_wheels.erase(id)


func _puff(w: Wheel, id: int, pos: Vector3, strength: float, ground: Dictionary) -> void:
	if strength < 0.3:
		_release_smoke(w)
		return
	if w.smoker < 0:
		w.smoker = _claim(id)
		w.tint = Color.TRANSPARENT
	if w.smoker >= 0:
		var p := _smoke[w.smoker]
		p.global_position = pos + Vector3.UP * (0.12 if int(ground.get("tone", 0)) == 0 else 0.3)
		p.amount_ratio = clampf(strength, 0.0, 1.0)
		var tint: Color = ground.tint if int(ground.get("tone", 0)) > 0 else Color(0.9, 0.9, 0.92)
		if tint != w.tint:
			# Troca de chão: a mesma nuvem muda de cor.
			w.tint = tint
			(p.process_material as ShaderMaterial).set_shader_parameter(&"tint", tint)
		p.emitting = true


func _claim(id: int) -> int:
	for i in _smoke.size():
		if _smoke_owner[i] == 0:
			_smoke_owner[i] = id
			return i
	if _smoke.size() >= SMOKERS:
		return -1
	var p := FxLibrary.build(FxLibrary.STREAMS[&"tire"], false)
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(p)
	_smoke.append(p)
	_smoke_owner.append(id)
	return _smoke.size() - 1


func _release_smoke(w: Wheel) -> void:
	if w.smoker >= 0:
		_smoke[w.smoker].emitting = false
		_smoke_owner[w.smoker] = 0
		w.smoker = -1


## Matriz que leva a malha base aos quatro cantos dados.
static func strip(from_l: Vector3, from_r: Vector3, to_l: Vector3, to_r: Vector3) -> Transform3D:
	return Transform3D(Basis(from_r - from_l, to_l - from_l, to_r - from_l), from_l)


static func _base_mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.BACK])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 1, 3, 2])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
