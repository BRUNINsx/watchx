class_name LabSet
extends Node3D
## Cenário do menu: o galpão de ensaios do Instituto. Tudo de caixa e cilindro
## com seis materiais, uma luz com sombra; leve o bastante para celular fraco.

const FLOOR_SHADER := "
shader_type spatial;
// Piso de concreto com a malha de medição do ensaio: linha fina a cada metro,
// grossa a cada cinco, e a pista amarela que leva até a mureta.
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float grid(vec2 p, float w) {
	vec2 d = abs(fract(p - 0.5) - 0.5);
	vec2 f = fwidth(p);
	vec2 l = smoothstep(vec2(w) + f, vec2(w), d);
	return max(l.x, l.y);
}
float noise(vec2 p) { return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.5); }
void fragment() {
	vec2 p = wp.xz;
	float slab = noise(p / 5.0 + 7.0);
	vec3 c = mix(vec3(0.030, 0.033, 0.041), vec3(0.040, 0.044, 0.054), slab);
	float fade = 1.0 - smoothstep(14.0, 34.0, length(p));
	c = mix(c, vec3(0.16, 0.17, 0.20), grid(p, 0.012) * 0.4 * fade);
	c = mix(c, vec3(0.30, 0.32, 0.36), grid(p / 5.0, 0.006) * 0.6 * fade);
	float fx = fwidth(p.x);
	float lane = smoothstep(0.07 + fx, 0.07, abs(abs(p.x) - 1.9)) * step(p.y, -4.2);
	c = mix(c, vec3(1.0, 0.54, 0.02), lane);
	ALBEDO = c;
	ROUGHNESS = mix(0.55, 0.8, slab);
	SPECULAR = 0.25;
}"
const HAZARD_SHADER := "
shader_type spatial;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float s = (wp.x + wp.y + wp.z) * 1.6;
	float f = fwidth(s);
	float k = smoothstep(-f, f, abs(fract(s) - 0.5) - 0.25);
	ALBEDO = mix(vec3(1.0, 0.54, 0.02), vec3(0.012, 0.013, 0.016), k);
	ROUGHNESS = 0.6;
}"
const TARGET_SHADER := "
shader_type spatial;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float f = fwidth(r);
	if (r > 1.0) discard;
	vec3 y = vec3(1.0, 0.54, 0.02);
	vec3 k = vec3(0.012, 0.013, 0.016);
	vec3 c = mix(y, k, smoothstep(0.90 + f, 0.90, r));
	c = mix(c, y, smoothstep(0.76 + f, 0.76, r));
	float q = p.x * p.y;
	c = mix(c, k, smoothstep(0.76 + f, 0.76, r) * smoothstep(-0.004, 0.004, q));
	ALBEDO = c;
	ROUGHNESS = 0.7;
}"

var turntable: Node3D
var actor_spot: Node3D

var _mats: Dictionary = {}


func _init() -> void:
	_materials()
	_light()
	_ground()
	_barrier()
	_back_wall()
	_yard()
	_camera_rig()


func _materials() -> void:
	_mats.concrete = _plain(Color("565b66"), 0.9)
	_mats.dark = _plain(Color("23272f"), 0.7)
	_mats.steel = _plain(Color("7d8594"), 0.4, 0.7)
	_mats.yellow = _plain(UiKit.YELLOW, 0.55)
	_mats.wood = _plain(Color("a9743f"), 0.85)
	_mats.floor = _shader(FLOOR_SHADER)
	_mats.hazard = _shader(HAZARD_SHADER)
	_mats.target = _shader(TARGET_SHADER)
	var lamp := StandardMaterial3D.new()
	lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp.albedo_color = Color("fff4d6")
	_mats.lamp = lamp


func _plain(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _shader(code: String) -> ShaderMaterial:
	var s := Shader.new()
	s.code = code
	var m := ShaderMaterial.new()
	m.shader = s
	return m


func _light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("191c23")
	# O céu nunca aparece: serve só de reflexo na lataria.
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("cfd6e4")
	sky_mat.sky_horizon_color = Color("5b6270")
	sky_mat.ground_horizon_color = Color("2c3038")
	sky_mat.ground_bottom_color = Color("15171c")
	sky_mat.sun_angle_max = 0.0
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("aab6cf")
	env.ambient_light_energy = 0.42
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("191c23")
	env.fog_depth_begin = 18.0
	env.fog_depth_end = 46.0
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-36, 32, 0)   # baixo o bastante para clarear o rosto
	sun.light_color = Color("fff1d9")
	sun.light_energy = 1.7
	add_child(sun)
	Quality.setup_sun(sun, env)
	sun.directional_shadow_max_distance = 26.0


func _ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(90, 90)
	_mesh(plane, _mats.floor, Vector3.ZERO)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	body.add_child(shape)
	add_child(body)
	turntable = Node3D.new()
	add_child(turntable)
	# Disco raso: anel amarelo por fora, chapa escura por dentro.
	_cylinder(4.05, 0.03, _mats.yellow, Vector3(0, 0.0, 0), 64)
	_cylinder(3.92, 0.036, _mats.dark, Vector3(0, 0.0, 0), 64)
	actor_spot = Node3D.new()
	actor_spot.position = Vector3(4.4, 0.0, 2.7)
	add_child(actor_spot)
	var decal := QuadMesh.new()
	decal.size = Vector2(1.7, 1.7)
	var spot := _mesh(decal, _mats.target, actor_spot.position + Vector3.UP * 0.012)
	spot.rotation_degrees.x = -90
	spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m in range(1, 4):
		var mark := _text("%d m" % (m * 5), 0.55, Vector3(-2.6, 0.015, -m * 5.0 + 2.0), UiKit.PAPER)
		mark.rotation_degrees.x = -90


func _barrier() -> void:
	_box(Vector3(7.4, 2.9, 1.8), _mats.concrete, Vector3(0, 1.45, -17.0))
	_box(Vector3(7.46, 0.34, 1.86), _mats.hazard, Vector3(0, 2.76, -17.0))
	var quad := QuadMesh.new()
	quad.size = Vector2(1.9, 1.9)
	_mesh(quad, _mats.target, Vector3(0, 1.35, -16.08))
	for x: float in [-4.4, 4.4]:
		_box(Vector3(0.5, 1.1, 2.6), _mats.dark, Vector3(x, 0.55, -17.2))


func _back_wall() -> void:
	_box(Vector3(64, 11, 0.6), _mats.dark, Vector3(4, 5.5, -22.0))
	for i in 9:
		_box(Vector3(0.7, 11, 0.7), _mats.concrete, Vector3(-28.0 + i * 8.0, 5.5, -21.6))
	_text("INSTITUTO TOMBO", 1.65, Vector3(0.2, 5.25, -21.2), UiKit.PAPER)
	_text("Ensaios de queda e impacto", 0.72, Vector3(0.2, 3.95, -21.2), UiKit.YELLOW)
	# Placa de segurança do trabalho, do jeito que ela seria aqui.
	_box(Vector3(7.0, 2.7, 0.12), _mats.yellow, Vector3(-13.6, 4.9, -21.1))
	_text("Estamos há 0 dias", 1.0, Vector3(-13.6, 5.4, -21.0), UiKit.INK)
	_text("sem acidentes", 1.0, Vector3(-13.6, 4.4, -21.0), UiKit.INK)
	for i in 4:
		for row in 3:
			_box(Vector3(5.2, 0.12, 0.5), _mats.lamp, Vector3(-15.0 + i * 10.0, 9.6, -19.0 + row * 9.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Canto dos objetos de teste: aparece no Sandbox.
func _yard() -> void:
	var o := Vector3(-13.0, 0.0, -7.0)
	for c: Array in [[0.0, 0.6, 0.0, 0.1], [1.35, 0.6, 0.15, -0.12], [0.65, 1.8, 0.05, 0.3], [2.75, 0.6, -0.2, 0.05]]:
		var crate := _box(Vector3.ONE * 1.18, _mats.wood, o + Vector3(c[0], c[1], c[2]))
		crate.rotation.y = c[3]
	for i in 3:
		_cylinder(0.42, 1.1, _mats.yellow if i == 1 else _mats.steel, o + Vector3(-1.5 - i * 0.95, 0.55, 0.4 + (i % 2) * 0.5), 20)
	var ramp := PrismMesh.new()
	ramp.size = Vector3(4.6, 1.5, 2.6)
	ramp.left_to_right = 0.0
	_mesh(ramp, _mats.steel, o + Vector3(6.6, 0.75, 0.2))
	for i in 4:
		_cone(o + Vector3(-3.0 + i * 1.5, 0.0, 3.0))


func _cone(at: Vector3) -> void:
	var c := CylinderMesh.new()
	c.top_radius = 0.04
	c.bottom_radius = 0.2
	c.height = 0.6
	c.radial_segments = 14
	c.rings = 0
	_mesh(c, _mats.hazard, at + Vector3.UP * 0.33)
	_box(Vector3(0.5, 0.05, 0.5), _mats.dark, at + Vector3.UP * 0.025)


## Câmera de alta velocidade no tripé: quem registra o tombo.
func _camera_rig() -> void:
	var o := Vector3(-6.2, 0.0, -9.0)
	_box(Vector3(0.34, 0.36, 0.62), _mats.dark, o + Vector3(0, 1.62, 0)).rotation.y = -0.9
	var lens := _cylinder(0.12, 0.3, _mats.steel, o + Vector3(0.36, 1.62, 0.29), 16)
	lens.rotation = Vector3(0, -0.9, PI * 0.5)
	for i in 3:
		var a := TAU * i / 3.0
		var foot := o + Vector3(cos(a) * 0.62, 0.0, sin(a) * 0.62)
		var top := o + Vector3(0, 1.45, 0)
		var leg := _cylinder(0.028, foot.distance_to(top), _mats.steel, (foot + top) * 0.5, 6)
		leg.look_at_from_position((foot + top) * 0.5, top, Vector3.RIGHT)
		leg.rotate_object_local(Vector3.RIGHT, PI * 0.5)


# --- Peças --------------------------------------------------------------------

func _mesh(mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mi)
	return mi


func _box(size: Vector3, mat: Material, at: Vector3) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _mesh(m, mat, at)


func _cylinder(radius: float, height: float, mat: Material, at: Vector3, sides: int) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = sides
	m.rings = 0
	return _mesh(m, mat, at)


func _text(text: String, height: float, at: Vector3, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = load(UiKit.FONT_TITLE)
	l.font_size = 96
	l.outline_size = 0
	l.pixel_size = height / 96.0
	l.modulate = color
	l.position = at
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	add_child(l)
	return l
