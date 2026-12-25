class_name BurstPool
extends Node3D
## Emissores de disparo único, criados na primeira vez que o efeito aparece e
## reaproveitados. Todos ocupados: o mais antigo recomeça.

const PER_KIND := 4

var _slots := {}      # kind -> Array[GPUParticles3D]
var _ends := {}       # emissor -> instante (ms) em que a última partícula morre


func fire(kind: StringName, pos: Vector3, normal: Vector3, intensity: float) -> void:
	var recipe: Dictionary = FxLibrary.KINDS[kind]
	var p := _take(kind, recipe)
	var k := clampf(intensity, 0.0, 1.0)
	p.global_transform = Transform3D(_facing(normal), pos)
	p.amount_ratio = lerpf(0.25, 1.0, k)
	var move := p.process_material as ShaderMaterial
	move.set_shader_parameter(&"power", lerpf(0.55, 1.25, k))
	if recipe.has("bounce"):
		move.set_shader_parameter(&"floor_y", _floor_under(pos + normal * 0.1))
	p.visible = true
	p.restart()
	p.emitting = true
	_ends[p] = Time.get_ticks_msec() + int(float(recipe.life) * 2100.0 / maxf(Engine.time_scale, 0.1))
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


func _process(_delta: float) -> void:
	if get_tree().paused:
		return
	var now := Time.get_ticks_msec()
	for p: GPUParticles3D in _ends.keys():
		if now > int(_ends[p]):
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
		if oldest == null or int(_ends[p]) < int(_ends[oldest]):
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
func _floor_under(pos: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.3, pos + Vector3.DOWN * 8.0, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else -10000.0
