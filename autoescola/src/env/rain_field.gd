class_name RainField
extends Node3D
## Chuva em volta da câmera: uma malha de gotas e uma de respingos, dois desenhos ao
## todo. A cada quadro só mudam as medidas passadas aos shaders.

const DROPS := 2000
const SPLASHES := 700

var session: Session
var drops := MeshInstance3D.new()
var splashes := MeshInstance3D.new()
var _drop := ShaderMaterial.new()
var _splash := ShaderMaterial.new()
var _eye := Vector3.ZERO
var _rate := Vector3.ZERO
var _built := -1.0


func setup(s: Session) -> void:
	session = s
	_drop.shader = preload("res://src/env/rain.gdshader")
	_splash.shader = preload("res://src/env/splash.gdshader")
	for pair: Array in [[drops, _drop], [splashes, _splash]]:
		var mi: MeshInstance3D = pair[0]
		mi.material_override = pair[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# As posições são feitas no shader: o motor não pode descartar pela caixa da malha.
		mi.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(mi)
	visible = false


func build(scale: float) -> void:
	if is_equal_approx(scale, _built):
		return
	_built = scale
	drops.mesh = _quads(int(DROPS * scale), 11)
	splashes.mesh = _quads(int(SPLASHES * scale), 23)


func set_weather(rain: float, tint: Color) -> void:
	visible = rain > 0.05
	for m: ShaderMaterial in [_drop, _splash]:
		m.set_shader_parameter("amount", clampf(0.15 + rain * 0.95, 0.0, 1.0))
		m.set_shader_parameter("tint", tint)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not visible or cam == null:
		return
	var at := cam.global_position
	var rate := (at - _eye) / maxf(delta, 0.001)
	# Salto de câmera não é velocidade.
	_rate = _rate.lerp(rate, minf(delta * 8.0, 1.0)) if rate.length() < 70.0 else Vector3.ZERO
	_eye = at
	var v := session.vehicle if session else null
	var half := Vector3.ZERO
	var inv := Projection.IDENTITY
	if v:
		var xf := v.get_global_transform_interpolated()
		inv = Projection(xf.affine_inverse())
		if not v.is_moto():
			half = v.size() * 0.5 - Vector3(0.05, 0.0, 0.05)
		_splash.set_shader_parameter("ground", xf.origin)
		_splash.set_shader_parameter("ground_up", xf.basis.y if xf.basis.y.y > 0.8 else Vector3.UP)
		var lit := 1.0 if v.headlight > 0 and Climate.is_night() else 0.0
		var nose := xf * Vector3(0, 0.7, -v.size().z * 0.5)
		_drop.set_shader_parameter("beam", Vector4(nose.x, nose.y, nose.z, lit))
		_drop.set_shader_parameter("beam_dir", -xf.basis.z)
	for m: ShaderMaterial in [_drop, _splash]:
		m.set_shader_parameter("eye", at)
		m.set_shader_parameter("car_inverse", inv)
		m.set_shader_parameter("car_mid", Vector3(0, half.y, 0))
		m.set_shader_parameter("car_half", half)
	_drop.set_shader_parameter("eye_speed", _rate)


## Quadrados soltos com sorteio próprio em CUSTOM0; o canto vai em UV.
static func _quads(count: int, lot: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = lot
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var extra := PackedFloat32Array()
	var index := PackedInt32Array()
	for i in count:
		var home := Vector3(rng.randf(), rng.randf(), rng.randf())
		var luck := [rng.randf(), rng.randf(), rng.randf(), rng.randf()]
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			verts.append(home)
			uvs.append(c)
			extra.append_array(luck)
		for k: int in [0, 1, 2, 0, 2, 3]:
			index.append(i * 4 + k)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_TEX_UV] = uvs
	a[Mesh.ARRAY_CUSTOM0] = extra
	a[Mesh.ARRAY_INDEX] = index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m
