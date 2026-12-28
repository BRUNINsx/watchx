class_name WindshieldRain
extends MeshInstance3D
## Água no para-brisa em primeira pessoa. Usa a malha do vidro do modelo quando há;
## sem ela, um painel no lugar onde o para-brisa costuma ficar. Na moto a água fica
## na viseira, e o vento leva parte dela.

const SLICES := 24
const FILL := 0.42                       ## Enchimento por segundo na chuva mais forte.
const DRY := 0.12                        ## Quanto some por segundo sem chuva.
const GLASS: Array[StringName] = [&"glass_front", &"windshield", &"glass"]
const VISOR_AT := 0.16                   ## m à frente do olho.

var session: Session
var level := 0.0                         ## Água acumulável, 0..1.
var wiper := WiperClock.new()
var _paint := ShaderMaterial.new()
var _vehicle: SimVehicle
var _rain := 0.0
var _clock := 100.0
var _passed := PackedFloat32Array()
var _was := 0.0


func setup(s: Session) -> void:
	session = s
	_paint.shader = preload("res://src/env/glass_water.gdshader")
	_paint.render_priority = 2
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	visible = false
	_passed.resize(SLICES)


func set_weather(rain: float, tint: Color) -> void:
	_rain = rain if rain > 0.05 else 0.0
	_paint.set_shader_parameter("tint", tint)
	_paint.set_shader_parameter("rate", FILL * maxf(_rain, 0.15))


## Água num ponto do curso do limpador (0..1), a mesma conta do shader.
func water_at(k: float) -> float:
	var age := _clock - _passed[clampi(roundi(k * (SLICES - 1)), 0, SLICES - 1)]
	return level * (1.0 - exp(-age * FILL * maxf(_rain, 0.15)))


func _process(delta: float) -> void:
	var v := session.vehicle
	if v == null:
		visible = false
		return
	if v != _vehicle:
		_fit(v)
	_clock += delta
	level = move_toward(level, _limit(v), delta * (0.5 if _rain > 0.0 else DRY))
	if not v.is_moto():
		_wipe(v.wiper, delta)
	visible = level > 0.01 and session.camera != null and session.camera.view == &"first" and (not v.is_moto() or (v.helmet and v.visor_closed))
	if not visible:
		return
	if v.is_moto():
		var cam := get_viewport().get_camera_3d()
		if cam:
			global_transform = cam.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, -VISOR_AT))
	else:
		global_transform = _seat()
	_paint.set_shader_parameter("level", level)
	_paint.set_shader_parameter("clock", _clock)
	_paint.set_shader_parameter("rush", smoothstep(45.0, 90.0, v.speed_kmh))
	_paint.set_shader_parameter("passed", _passed)


## Na viseira o vento a 90 km/h leva mais da metade da água.
func _limit(v: SimVehicle) -> float:
	if _rain <= 0.0:
		return 0.0
	return lerpf(1.0, 0.4, clampf(v.speed_kmh / 90.0, 0.0, 1.0)) * 0.8 if v.is_moto() else 1.0


## Marca a hora em todas as fatias que a borracha cruzou neste quadro.
func _wipe(mode: int, delta: float) -> void:
	wiper.advance(mode, delta)
	if wiper.moving() or _was != wiper.pos:
		var a := minf(_was, wiper.pos) * (SLICES - 1)
		var b := maxf(_was, wiper.pos) * (SLICES - 1)
		for i in range(ceili(a - 0.01), floori(b + 0.01) + 1):
			_passed[i] = _clock
	_was = wiper.pos


func _seat() -> Transform3D:
	var glass := _glass_of(_vehicle)
	return glass.global_transform if glass else _vehicle.get_global_transform_interpolated()


func _glass_of(v: SimVehicle) -> MeshInstance3D:
	for n in GLASS:
		var g := v.part(n) as MeshInstance3D
		if g:
			return g
	return null


func _fit(v: SimVehicle) -> void:
	_vehicle = v
	_passed.fill(0.0)
	wiper = WiperClock.new()
	_was = 0.0
	_paint.set_shader_parameter("arm", Vector4.ZERO)
	_paint.set_shader_parameter("front", -10000.0)
	_paint.set_shader_parameter("up_scale", 1.0)
	if v.is_moto():
		mesh = _sheet(Vector3(0, -0.16, 0), Vector3(0, 0.16, 0), 0.62)
		return
	var meta := VehicleVisualLink.read_meta(v.spec.get("model", ""))
	var e: Array = meta.get("eye", [-0.36, v.size().y * 0.8, 0.1])
	var eye := Vector3(e[0], e[1], e[2])
	var tall := v.kind != &"car"
	var low := eye + (Vector3(0, -0.62, -0.82) if tall else Vector3(0, -0.30, -1.0))
	var top := eye + (Vector3(0, 0.55, -0.72) if tall else Vector3(0, 0.26, -0.42))
	var slope := low.distance_to(top) / (top.y - low.y)
	var glass := _glass_of(v)
	if glass:
		mesh = glass.mesh
		_paint.set_shader_parameter("front", eye.z - 0.25 - glass.position.z)
	else:
		mesh = _sheet(Vector3(0, low.y, low.z), Vector3(0, top.y, top.z), v.size().x * 0.86)
	# O eixo do braço é a normal do vidro: dá a inclinação verdadeira.
	var axle := v.part(&"wiper_l")
	if glass and axle:
		slope = 1.0 / maxf(absf(axle.basis.z.normalized().z), 0.3)
	_paint.set_shader_parameter("up_scale", slope)
	# Braços: os do modelo; sem eles, dois que limpam a frente do motorista.
	var sweep := float(meta.get("wiper_sweep", -1.45))
	var reach := (top.y - low.y) * slope * 0.98
	var span := v.size().x * 0.40
	var first := Vector2(eye.x - signf(sweep) * span * 0.55, (low.y - 0.02) * slope)
	var second := first + Vector2(span * 1.15, 0.0)
	var shift := glass.position if glass else Vector3.ZERO
	for i in 2:
		var w := v.part([&"wiper_l", &"wiper_r"][i]) as MeshInstance3D
		if w:
			var at := Vector2(w.position.x - shift.x, (w.position.y - shift.y) * slope)
			if i == 0:
				first = at
				reach = maxf(w.mesh.get_aabb().size.x, 0.3)
			else:
				second = at
	_paint.set_shader_parameter("pivots", Vector4(first.x, first.y, second.x, second.y))
	# Curso negativo: a ponta descansa à esquerda e sobe no sentido horário.
	_paint.set_shader_parameter("arm", Vector4(PI if sweep < 0.0 else 0.0, sweep, reach * 0.18, reach))


## Painel levemente curvo entre a base e o topo do vidro.
func _sheet(low: Vector3, top: Vector3, wide: float) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	const COLS := 8
	for r in 2:
		for c in COLS + 1:
			var x := (float(c) / COLS - 0.5) * wide
			var p := low if r == 0 else top
			s.set_normal(Vector3.BACK)
			s.add_vertex(p + Vector3(x, 0, x * x * 0.22))
	for c in COLS:
		for k: int in [0, 1, COLS + 1, 1, COLS + 2, COLS + 1]:
			s.add_index(c + k)
	return s.commit()
