class_name BlastFx
extends Node3D
## Explosão em camadas: clarão e luz, bola de fogo que escurece, onda no chão,
## poeira rente, faíscas, lataria, estilhaços com rastro, coluna de fumaça e
## marca de queimado. Partículas saem do BurstPool; o resto é fixo e reaproveitado.

const MARKS := 14            ## marcas de queimado no chão ao mesmo tempo
const WAVES := 3
const WAVE_LIFE := 0.55
const LIGHT_LIFE := 0.9
const FEEL := 75.0           ## m; alcance do tremor
const SLOW_NEAR := 16.0      ## m do jogador para a câmera lenta
const SLOW_REST := 6.0
const DEAF_NEAR := 13.0      ## m; mais perto que isto o ouvido zumbe
const SAME_PLACE := 4.0      ## duas chamadas da mesma explosão contam uma
const SAME_TIME := 0.3

var pool: BurstPool

var _ground := MultiMesh.new()      # marcas primeiro, ondas no fim
var _ground_node: MultiMeshInstance3D
var _mark := 0
var _marks := 0
var _waves: Array[Dictionary] = []
var _lights: Array[OmniLight3D] = []
var _flashes: Array[MeshInstance3D] = []
var _shots: Array[Dictionary] = []  # {t, scale, light, flash}
var _late: Array[Dictionary] = []   # camadas que começam depois
var _next := 0
var _clock := 0.0
var _last_pos := Vector3.INF
var _last_time := -10.0
var _last_scale := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ground.transform_format = MultiMesh.TRANSFORM_3D
	_ground.use_custom_data = true
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_ground.mesh = plane
	_ground.instance_count = MARKS + WAVES
	_ground.custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1000, 4000))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/fx/queimado.gdshader")
	mat.set_shader_parameter(&"map", preload("res://assets/fx/queimado.png"))
	_ground_node = MultiMeshInstance3D.new()
	_ground_node.multimesh = _ground
	_ground_node.material_override = mat
	_ground_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground_node)
	for i in 2:
		_lights.append(_make_light())
		_flashes.append(_make_flash())
	clear()


## `size`: 1 = carro inteiro; barril ~0.6.
func fire(pos: Vector3, size: float) -> void:
	if _clock - _last_time < SAME_TIME and pos.distance_to(_last_pos) < SAME_PLACE and size <= _last_scale * 1.15:
		return
	_last_pos = pos
	_last_time = _clock
	_last_scale = size
	var up := Vector3.UP
	pool.fire(&"blast_fire", pos + up * 0.5 * size, up, 1.0, size)
	pool.fire(&"blast_sparks", pos + up * 0.3, up, 1.0, lerpf(size, 1.0, 0.4))
	pool.fire(&"blast_chips", pos + up * 0.4, up, size, 1.0)
	pool.fire(&"blast_trails", pos + up * 0.4, up, 1.0, size)
	# A coluna sai de dentro da bola de fogo, quando ela já escurece.
	_late.append({"t": _clock + 0.22, "kind": &"blast_column", "pos": pos + up * 0.6 * size, "size": size})
	var floor_hit := pool.ground(pos, 3.0 + size * 2.0)
	if not floor_hit.is_empty():
		var n: Vector3 = floor_hit.normal
		pool.fire(&"blast_dust", floor_hit.position + n * 0.35, n, 1.0, size)
		_stamp(_mark, floor_hit.position, n, 9.0 * size, 1.0, 0.0)
		_mark = (_mark + 1) % MARKS
		_marks = mini(_marks + 1, MARKS)
		_start_wave(floor_hit.position, n, 17.0 * size)
	_start_flash(pos + up * 0.8 * size, size)
	_ground_node.visible = true
	set_process(true)
	_shake(pos, size)


func clear() -> void:
	for i in MARKS + WAVES:
		_ground.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -400, 0)))
		_ground.set_instance_custom_data(i, Color(1, 1, 0, 0))
	_marks = 0
	_waves.clear()
	_late.clear()
	_shots.clear()
	for i in _lights.size():
		_lights[i].visible = false
		_flashes[i].visible = false
	_ground_node.visible = false
	_last_time = -10.0


func mark_count() -> int:
	return _marks


func _process(delta: float) -> void:
	_clock += delta
	for i in range(_late.size() - 1, -1, -1):
		var l := _late[i]
		if _clock >= l.t:
			pool.fire(l.kind, l.pos, Vector3.UP, 1.0, l.size)
			_late.remove_at(i)
	for i in range(_waves.size() - 1, -1, -1):
		var w := _waves[i]
		w.t += delta / WAVE_LIFE
		_ground.set_instance_custom_data(w.slot, Color(2, minf(w.t, 1.0), 0, 0))
		if w.t >= 1.0:
			_waves.remove_at(i)
	for i in range(_shots.size() - 1, -1, -1):
		var s := _shots[i]
		s.t += delta
		var k: float = s.t / LIGHT_LIFE
		var light: OmniLight3D = s.light
		light.light_energy = 16.0 * s.size * (exp(-k * 9.0) + 0.16 * maxf(1.0 - k, 0.0) * (0.8 + 0.2 * sin(s.t * 60.0)))
		light.light_color = Color(1.0, 0.86, 0.62).lerp(Color(1.0, 0.42, 0.12), minf(k * 3.0, 1.0))
		var flash: MeshInstance3D = s.flash
		var f: float = s.t / 0.13
		flash.visible = f < 1.0
		flash.transparency = clampf(f * f, 0.0, 1.0)
		if k >= 1.0:
			light.visible = false
			flash.visible = false
			_shots.remove_at(i)


func _start_flash(pos: Vector3, size: float) -> void:
	_next = (_next + 1) % _lights.size()
	var light := _lights[_next]
	var flash := _flashes[_next]
	for i in range(_shots.size() - 1, -1, -1):
		if _shots[i].light == light:
			_shots.remove_at(i)
	light.global_position = pos + Vector3.UP * size
	light.omni_range = 20.0 * size
	light.visible = Quality.preset != "low"
	flash.global_position = pos
	flash.scale = Vector3.ONE * 11.0 * size
	flash.visible = true
	flash.transparency = 0.0
	_shots.append({"t": 0.0, "size": size, "light": light, "flash": flash})


func _start_wave(pos: Vector3, n: Vector3, width: float) -> void:
	var slot := MARKS + _next % WAVES
	for w in WAVES:
		if not _waves.any(func(d: Dictionary) -> bool: return d.slot == MARKS + w):
			slot = MARKS + w
			break
	_waves = _waves.filter(func(d: Dictionary) -> bool: return d.slot != slot)
	_stamp(slot, pos + n * 0.05, n, width, 2.0, 0.0)
	_waves.append({"slot": slot, "t": 0.0})


func _stamp(i: int, pos: Vector3, n: Vector3, width: float, what: float, age: float) -> void:
	var b := BurstPool._facing(n).rotated(n, randf() * TAU).scaled_local(Vector3(width, 1, width))
	_ground.set_instance_transform(i, Transform3D(b, pos + n * (0.02 + 0.002 * (i % 7))))
	_ground.set_instance_custom_data(i, Color(what, age, 0, 0))


## Tremor pela distância e câmera lenta se o jogador estava por perto.
func _shake(pos: Vector3, size: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		var near := clampf(1.0 - cam.global_position.distance_to(pos) / (FEEL * size), 0.0, 1.0)
		if near > 0.05:
			Events.camera_shake.emit(clampf(near * (0.45 + 0.75 * size), 0.0, 1.0))
		var ear := 1.0 - cam.global_position.distance_to(pos) / (DEAF_NEAR * size)
		if ear > 0.1 and Game.is_playing():
			Sfx.deafen(ear)
	if size > 0.8 and Game.is_playing() and Game.mode != Game.Mode.SANDBOX and is_instance_valid(Game.gameplay.player) \
			and Game.gameplay.player.focus_point().distance_to(pos) < SLOW_NEAR:
		Fx.slow_motion.trigger(SLOW_REST)


func _make_light() -> OmniLight3D:
	var l := OmniLight3D.new()
	l.shadow_enabled = false
	l.omni_attenuation = 1.3
	add_child(l)
	return l


func _make_flash() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var quad := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = preload("res://assets/fx/clarao.png")
	mat.albedo_color = Color(1.0, 0.9, 0.7)
	mat.disable_receive_shadows = true
	mat.no_depth_test = true
	quad.material = mat
	m.mesh = quad
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m
