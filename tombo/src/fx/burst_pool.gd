class_name BurstPool
extends Node3D
## Emissores de disparo único, criados na primeira vez que o efeito aparece e
## reaproveitados. Todos ocupados: o mais antigo recomeça.

const PER_KIND := 4

var _slots := {}      # kind -> Array[GPUParticles3D]
var _ends := {}       # emissor -> hora em que a última partícula morre
var _clock := 0.0     # tempo de jogo: acompanha pausa e câmera lenta


func fire(kind: StringName, pos: Vector3, normal: Vector3, intensity: float, bulk := 1.0, tint := Color.WHITE) -> void:
	var recipe: Dictionary = FxLibrary.KINDS[kind]
	var p := _take(kind, recipe)
	var k := clampf(intensity, 0.0, 1.0)
	p.global_transform = Transform3D(_facing(normal), pos)
	p.amount_ratio = lerpf(0.25, 1.0, k)
	var move := p.process_material as ShaderMaterial
	move.set_shader_parameter(&"power", lerpf(0.55, 1.25, k))
	if bulk != 1.0 or p.has_meta(&"bulk"):
		p.set_meta(&"bulk", bulk)
		move.set_shader_parameter(&"bulk", bulk)
	if tint != Color.WHITE or p.has_meta(&"tint"):
		p.set_meta(&"tint", true)
		move.set_shader_parameter(&"tint", tint)
	if recipe.has("bounce") or recipe.has("floor"):
		move.set_shader_parameter(&"floor_y", floor_under(pos + normal * 0.1))
	p.visible = true
	p.restart()
	p.emitting = true
	# Quem solta aos poucos leva uma vida soltando e outra até o último sumir.
	_ends[p] = _clock + float(recipe.life) * (2.1 if recipe.has("burn") else 1.1) + 0.1
	set_process(true)


func active_count() -> int:
	return _ends.size()


func clear() -> void:
	for p: GPUParticles3D in _ends:
		p.emitting = false
		p.visible = false
	_ends.clear()


func refresh_quality() -> void:
	for kind: StringName in _slots:
		for p: GPUParticles3D in _slots[kind]:
			FxLibrary.size_for_quality(p, FxLibrary.KINDS[kind])


func _process(delta: float) -> void:
	_clock += delta
	for p: GPUParticles3D in _ends.keys():
		if _clock > float(_ends[p]):
			# Invisível não simula nem desenha.
			p.visible = false
			_ends.erase(p)
	set_process(not _ends.is_empty())


func _take(kind: StringName, recipe: Dictionary) -> GPUParticles3D:
	var slots: Array = _slots.get_or_add(kind, [])
	var oldest: GPUParticles3D = null
	for p: GPUParticles3D in slots:
		if not _ends.has(p):
			return p
		if oldest == null or float(_ends[p]) < float(_ends[oldest]):
			oldest = p
	if slots.size() >= PER_KIND:
		return oldest
	var fresh := FxLibrary.build(recipe, true)
	add_child(fresh)
	slots.append(fresh)
	return fresh


static func _facing(normal: Vector3) -> Basis:
	var up := normal.normalized() if normal.length_squared() > 0.001 else Vector3.UP
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(side, up, side.cross(up))


## Piso plano para os cacos quicarem. Um raio por disparo.
func floor_under(pos: Vector3) -> float:
	var hit := ground(pos)
	return (hit.position as Vector3).y if not hit.is_empty() else -10000.0


func ground(pos: Vector3, reach := 8.0) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.3, pos + Vector3.DOWN * reach, Layers.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(q)
