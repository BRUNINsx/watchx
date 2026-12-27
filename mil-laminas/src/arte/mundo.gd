class_name Mundo
extends Node3D
## O cenário: arena, pátio, castelo, vila e céu. As malhas vêm prontas de assets/mundo (ver tools/assar.gd).

const RAIO := 60.0
var fechado := false: set = _fechar
var festa := 0.0
var sol: DirectionalLight3D
var ambiente: Environment
var _torcida: ShaderMaterial
var _portal: ShaderMaterial
var _petalas: ShaderMaterial
var _nos := {}
var _t_fech := 0.0
var _nivel := 2


static func dentro(x: float, z: float, porta_fechada: bool) -> bool:
	return Vector2(x, z).length() < RAIO - 1.5 or (not porta_fechada and absf(x) < 13.5 and z > 40.0 and z < 66.0) or (not porta_fechada and absf(x) < 19.5 and z >= 63.5 and z < 97.0)


static func seguro(z: float) -> bool: return z > 63.0


func _ready() -> void:
	var grao: Texture2D = load("res://assets/tex/grao.png")
	ambiente = Environment.new()
	var ceu := Sky.new(); var cm := ShaderMaterial.new(); cm.shader = load("res://assets/shaders/ceu.gdshader"); cm.set_shader_parameter("grao", grao); ceu.sky_material = cm; ceu.radiance_size = Sky.RADIANCE_SIZE_32; ceu.process_mode = Sky.PROCESS_MODE_QUALITY
	ambiente.background_mode = Environment.BG_SKY; ambiente.sky = ceu
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; ambiente.ambient_light_color = Color("a79cc4"); ambiente.ambient_light_energy = 0.55
	ambiente.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	ambiente.fog_enabled = true; ambiente.fog_mode = Environment.FOG_MODE_DEPTH; ambiente.fog_light_color = Color("bcd3cf"); ambiente.fog_depth_begin = 90.0; ambiente.fog_depth_end = 900.0; ambiente.fog_density = 0.62; ambiente.fog_sky_affect = 0.0
	var we := WorldEnvironment.new(); we.environment = ambiente; add_child(we)
	sol = DirectionalLight3D.new(); sol.look_at_from_position(Vector3(-0.55, 0.85, -0.45) * 10.0, Vector3.ZERO); sol.light_color = Color("fff0d6"); sol.light_energy = 0.70
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; sol.directional_shadow_max_distance = 78.0; sol.shadow_bias = 0.06; sol.shadow_normal_bias = 1.5; sol.shadow_opacity = 0.85; add_child(sol)
	var cena := ShaderMaterial.new(); cena.shader = Corpo.DES
	for n in ["arena", "portal", "cidade", "longe"]: _nos[n] = _malha(load("res://assets/mundo/%s.res" % n), cena, n in ["arena", "portal"])
	var pano := ShaderMaterial.new(); pano.shader = load("res://assets/shaders/pano.gdshader"); _nos.panos = _malha(load("res://assets/mundo/panos.res"), pano)
	_chao(Vector3(0, 0.0, 0), Vector2(124, 124), "res://assets/tex/areia.webp", 1.0, grao, 0.02, Color("ece2d2"), true)
	_chao(Vector3(0, 0, 81), Vector2(43, 44), "res://assets/tex/pedra.webp", 3.0, grao, 0.05, Color("e8dccb"))
	_chao(Vector3.ZERO, Vector2(900, 900), "", 1.0, grao, -0.35, Color("8fae5e"))
	_chao(Vector3(0, 0, -112), Vector2(16, 100), "res://assets/tex/pedra.webp", 5.0, grao, -0.25, Color("d8cdbb"))
	var ag := ShaderMaterial.new(); ag.shader = load("res://assets/shaders/agua.gdshader"); ag.set_shader_parameter("grao", grao)
	var disco := CylinderMesh.new(); disco.top_radius = 34; disco.bottom_radius = 34; disco.height = 0.1; disco.radial_segments = 28; disco.rings = 0
	var lago := _malha(disco, ag); lago.position = Vector3(124, -0.2, -4); lago.scale = Vector3(1, 1, 1.4)
	_portal = ShaderMaterial.new(); _portal.shader = load("res://assets/shaders/portal.gdshader"); _portal.set_shader_parameter("grao", grao)
	var q := QuadMesh.new(); q.size = Vector2(30.5, 14.5); var v := _malha(q, _portal); v.position = Vector3(0, 7.0, 61)
	# árvores, lanternas e plateia são muitas cópias da mesma malha: uma chamada de desenho para cada tipo
	var r := RandomNumberGenerator.new(); r.seed = 5
	var cer: Array[Transform3D] = []; var pin: Array[Transform3D] = []
	for p in [[27, 70], [-28, 74], [28, 86], [-27, 92], [30, 101], [-19, 112], [20, 113], [-33, 60], [35, 58]]: cer.append(_solto(r, p[0], p[1], 1.0, 1.35))
	for i in 34:
		var a := r.randf() * TAU; var d := r.randf_range(92, 150); var x := sin(a) * d; var z := cos(a) * d
		if absf(x) < 16 and z < 0 or Vector2(x - 124, z + 4).length() < 46: continue
		(cer if r.randf() < 0.55 else pin).append(_solto(r, x, z, 1.1, 1.9))
	for i in 40:
		var a := r.randf() * TAU; var d := r.randf_range(160, 215); pin.append(_solto(r, sin(a) * d, cos(a) * d, 1.5, 2.6))
	_nos.cer = _copias("cerejeira", cer, cena); _nos.pin = _copias("pinheiro", pin, cena)
	var lan: Array[Transform3D] = []
	for s in [1, -1]:
		for z in [67.0, 78.0, 89.0]: lan.append(Transform3D(Basis.IDENTITY, Vector3(s * 17.6, 0, z)))
		for k in 5: lan.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.6), Vector3(s * 11, -0.2, -92.0 - k * 13)))
	_nos.lan = _copias("lanterna", lan, cena)
	_torcida = ShaderMaterial.new(); _torcida.shader = load("res://assets/shaders/torcida.gdshader")
	var tor: Array[Transform3D] = []; var cores: Array[Color] = []
	for k in 3:
		var n := 78 + k * 5
		for i in n:
			var a := TAU * (i + r.randf_range(-0.3, 0.3)) / n
			if cos(a) > 0.90 or r.randf() < 0.14: continue
			var d := 66.2 + k * 4.0; tor.append(Transform3D(Basis(Vector3.UP, a + PI).scaled(Vector3.ONE * r.randf_range(0.92, 1.1)), Vector3(sin(a) * d, 2.9 + k * 2.0, cos(a) * d)))
			cores.append(Color(["e9785a", "f0c05a", "6fb0b8", "f3e6cc", "8a78b8", "88b070", "d8688a"][r.randi() % 7]))
	_nos.tor = _copias("torcedor", tor, _torcida, cores)
	_petalas = ShaderMaterial.new(); _petalas.shader = load("res://assets/shaders/petalas.gdshader")
	var pt := MultiMesh.new(); pt.transform_format = MultiMesh.TRANSFORM_3D; pt.use_colors = true; var qm := QuadMesh.new(); qm.size = Vector2(0.42, 0.28); pt.mesh = qm; pt.instance_count = 130
	for i in 130: pt.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(r.randf() * 80, r.randf() * 30, r.randf() * 80))); pt.set_instance_color(i, Color("ffc6d6") if i % 3 else Color("fff0f2"))
	var pi := MultiMeshInstance3D.new(); pi.multimesh = pt; pi.material_override = _petalas; pi.custom_aabb = AABB(Vector3(-600, -50, -600), Vector3(1200, 200, 1200)); add_child(pi); _nos.pet = pi


func _solto(r: RandomNumberGenerator, x: float, z: float, a: float, b: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(a, b)), Vector3(x, -0.3, z))


func _malha(m: Mesh, mat: Material, sombra := false) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = m; i.material_override = mat
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i); return i


func _copias(n: String, l: Array[Transform3D], mat: Material, cores: Array[Color] = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = not cores.is_empty(); mm.mesh = load("res://assets/mundo/%s.res" % n); mm.instance_count = l.size()
	for i in l.size():
		mm.set_instance_transform(i, l[i])
		if not cores.is_empty(): mm.set_instance_color(i, cores[i])
	var i := MultiMeshInstance3D.new(); i.multimesh = mm; i.material_override = mat; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(i); return i


func _chao(o: Vector3, tam: Vector2, tex: String, esc: float, grao: Texture2D, y: float, cor: Color, redondo := false) -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://assets/shaders/chao.gdshader"); m.set_shader_parameter("grao", grao); m.set_shader_parameter("tinta", cor); m.set_shader_parameter("escala", esc)
	if tex != "": m.set_shader_parameter("mapa", load(tex))
	else:
		var im := Image.create(4, 4, false, Image.FORMAT_RGB8); im.fill(Color.WHITE); m.set_shader_parameter("mapa", ImageTexture.create_from_image(im))
	var malha: Mesh
	if redondo:  # disco com as coordenadas da textura do quadrado inteiro
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 64:
			for q in [Vector2.ZERO, Vector2.from_angle(TAU * i / 64), Vector2.from_angle(TAU * (i + 1) / 64)]:
				st.set_normal(Vector3.UP); st.set_uv(q * 0.5 + Vector2(0.5, 0.5)); st.add_vertex(Vector3(q.x * tam.x * 0.5, 0, q.y * tam.y * 0.5))
		malha = st.commit()
	else:
		var p := PlaneMesh.new(); p.size = tam; malha = p
	var i := _malha(malha, m); i.position = o + Vector3(0, y, 0)


func _fechar(v: bool) -> void: fechado = v


func vivo(dt: float, foco: Vector3) -> void:
	festa = maxf(0.0, festa - dt * 0.45)
	_torcida.set_shader_parameter("festa", smoothstep(0.0, 0.5, festa))
	_petalas.set_shader_parameter("centro", foco)
	_t_fech = move_toward(_t_fech, 1.0 if fechado else 0.0, dt * 2.0); _portal.set_shader_parameter("fechado", _t_fech)


## Esconde o cenário enquanto a finalização acontece no palco; o sol continua.
func palco(sim: bool) -> void:
	for q in get_children(): if q is GeometryInstance3D: q.visible = not sim
	if not sim: qualidade(_nivel)


## nível: 2 alto, 1 médio, 0 leve
func qualidade(n: int) -> void:
	_nivel = n
	sol.shadow_enabled = n > 0
	RenderingServer.directional_shadow_atlas_set_size(2048 if n > 1 else 1024, true)
	_nos.pet.visible = n > 0; _nos.pin.visible = n > 0; _nos.tor.multimesh.visible_instance_count = -1 if n > 0 else 90
