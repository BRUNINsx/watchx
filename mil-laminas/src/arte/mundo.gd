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
var _vivo_t := 0.0; var _ola := -9.0; var _prox_ola := 6.0
var _confete: ShaderMaterial; var _confete_t := 99.0; var _chaos: Array[ShaderMaterial] = []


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
	var arv := ShaderMaterial.new(); arv.shader = Corpo.DES; arv.set_shader_parameter("arvore", 0.011)
	_nos.cer = _copias("cerejeira", cer, arv); _nos.pin = _copias("pinheiro", pin, arv)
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
	_detalhes(r, cena, grao)
	_petalas = ShaderMaterial.new(); _petalas.shader = load("res://assets/shaders/petalas.gdshader")
	var pt := MultiMesh.new(); pt.transform_format = MultiMesh.TRANSFORM_3D; pt.use_colors = true; var qm := QuadMesh.new(); qm.size = Vector2(0.42, 0.28); pt.mesh = qm; pt.instance_count = 130
	for i in 130: pt.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(r.randf() * 80, r.randf() * 30, r.randf() * 80))); pt.set_instance_color(i, Color("ffc6d6") if i % 3 else Color("fff0f2"))
	var pi := MultiMeshInstance3D.new(); pi.multimesh = pt; pi.material_override = _petalas; pi.custom_aabb = AABB(Vector3(-600, -50, -600), Vector3(1200, 200, 1200)); add_child(pi); _nos.pet = pi


## Miudezas que dão vida: braseiros, capim, pedrinhas, pétalas caídas, pássaros, borboletas e confete.
func _detalhes(r: RandomNumberGenerator, cena: Material, grao: Texture2D) -> void:
	var br := Malha.new(); var ferro := Color("3a2e34")
	for i in 3: var a := TAU * i / 3; br.tubo([Vector3(cos(a) * 1.0, 0, sin(a) * 1.0), Vector3(cos(a) * 0.35, 2.3, sin(a) * 0.35), Vector3(cos(a) * 0.8, 3.1, sin(a) * 0.8)], [0.13, 0.11, 0.09], ferro, 5)
	br.torno([Vector2(0.25, 2.4), Vector2(0.85, 2.7), Vector2(1.1, 3.3), Vector2(1.0, 3.35), Vector2(0.8, 3.05), Vector2(0.01, 3.0)], Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO), ferro.lightened(0.12), 12)
	for i in 5: var a := i * 1.3; br.tubo([Vector3(cos(a) * 0.5, 3.0, sin(a) * 0.5), Vector3(-cos(a) * 0.4, 3.45, -sin(a) * 0.4)], [0.13, 0.11], Color("5a3420") if i % 2 else Color("c8502a"), 5)
	var bm := br.pronta(); var fogo: Array[Transform3D] = []; var bra: Array[Transform3D] = []
	for g in [0.42, -0.42, 1.15, -1.15, 1.95, -1.95, 2.75, -2.75]: var o := Vector3(sin(g) * 59.6, 0, cos(g) * 59.6); bra.append(Transform3D(Basis.IDENTITY, o)); fogo.append(Transform3D(Basis.IDENTITY, o + Vector3(0, 3.1, 0)))
	for s in [1, -1]: var o := Vector3(s * 9.0, 0, 97.4); bra.append(Transform3D(Basis.IDENTITY, o)); fogo.append(Transform3D(Basis.IDENTITY, o + Vector3(0, 3.1, 0)))
	_nos.bra = _varios(bm, bra, cena); var fm := ShaderMaterial.new(); fm.shader = load("res://assets/shaders/chama.gdshader"); fm.set_shader_parameter("grao", grao); var fq := QuadMesh.new(); fq.size = Vector2(3.0, 4.4); fq.center_offset = Vector3(0, 1.7, 0); _nos.fogo = _varios(fq, fogo, fm)
	# capim na beira da arena, do pátio e do lado de fora
	var cm := Malha.new()
	for i in 4: var a := i * 2.4; var o := Vector3(cos(a), 0, sin(a)) * (0.10 + 0.08 * i); var h := 0.9 + 0.5 * fmod(i * 0.37, 1.0); cm.tubo([o, o * 1.6 + Vector3(0, h * 0.6, 0), o * 2.7 + Vector3(0, h, 0)], [0.07, 0.05, 0.004], [Color("5f8a3c"), Color("86b04c"), Color("c0d878")], 3)
	var cap: Array[Transform3D] = []
	for i in 260:
		var a := r.randf() * TAU; var d := r.randf_range(59.4, 60.9) if i < 70 else r.randf_range(86, 140); var x := sin(a) * d; var z := cos(a) * d
		if (absf(x) < 15 and i < 70 and z > 0) or (absf(x) < 12 and z < 0 and i >= 70) or (absf(x) < 24 and z > 60) or Vector2(x - 124, z + 4).length() < 44: continue
		cap.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * (r.randf_range(0.6, 1.1) if i < 70 else r.randf_range(1.2, 2.4))), Vector3(x, 0.0 if i < 70 else -0.35, z)))
	for i in 40: var s := 1 if i % 2 else -1; cap.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.5, 0.9)), Vector3(s * r.randf_range(19.9, 20.7), 0, r.randf_range(64, 99))))
	var gm := ShaderMaterial.new(); gm.shader = Corpo.DES; gm.set_shader_parameter("arvore", 0.0); gm.set_shader_parameter("capim", 0.16); _nos.cap = _varios(cm.pronta(false), cap, gm)
	# pedrinhas na areia e pétalas caídas no pátio
	var pm := Malha.new(); pm.esfera(Vector3(0.22, 0.13, 0.18), Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)), Color("c9b48e"), 4, 6); var ped: Array[Transform3D] = []
	for i in 90: var a := r.randf() * TAU; var d := 58.0 * sqrt(r.randf_range(0.12, 1.0)); ped.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.35, 1.15)), Vector3(sin(a) * d, 0, cos(a) * d)))
	_nos.ped = _varios(pm.pronta(false), ped, cena)
	var pl := PlaneMesh.new(); pl.size = Vector2(0.44, 0.28); var cai: Array[Transform3D] = []; var cc: Array[Color] = []
	for i in 230:
		var x := r.randf_range(8, 19.5) * (1 if i % 2 else -1); var z := r.randf_range(64.5, 98)
		if i > 180: x = r.randf_range(-34, 34); z = r.randf_range(30, 50)
		cai.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU), Vector3(x, 0.09, z))); cc.append(Color("ffc6d6") if i % 3 else Color("f7a8c0"))
	var lm := StandardMaterial3D.new(); lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; lm.vertex_color_use_as_albedo = true; _nos.cai = _varios(pl, cai, lm, cc)
	# asas: a mesma malha de duas abas serve para o bando de pássaros e para as borboletas
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [1.0, -1.0]: for v in [[0, 0, -0.45], [s, 0, -0.10], [0, 0, 0.35], [s, 0, -0.10], [s * 0.75, 0, 0.35], [0, 0, 0.35]]: st.set_normal(Vector3.UP); st.set_uv(Vector2(absf(v[0]), 0)); st.add_vertex(Vector3(v[0], v[1], v[2]))
	var asa := st.commit(); var pas: Array[Transform3D] = []; var pc: Array[Color] = []; var bor: Array[Transform3D] = []; var bc: Array[Color] = []
	for i in 14: pas.append(Transform3D(Basis.IDENTITY, Vector3(r.randf(), r.randf(), i))); pc.append(Color("f8f4ec") if i % 5 else Color("d8d0d8"))
	for i in 9: bor.append(Transform3D(Basis.IDENTITY, Vector3(r.randf(), r.randf(), i))); bc.append([Color("ffd04a"), Color("ff8ab0"), Color("8ad0ff")][i % 3])
	for q in [["pas", pas, pc, 0], ["bor", bor, bc, 1]]: var m := ShaderMaterial.new(); m.shader = load("res://assets/shaders/asas.gdshader"); m.set_shader_parameter("borboleta", q[3] == 1); var n := _varios(asa, q[1], m, q[2]); n.custom_aabb = AABB(Vector3(-300, -10, -300), Vector3(600, 200, 600)); _nos[q[0]] = n
	_confete = ShaderMaterial.new(); _confete.shader = load("res://assets/shaders/confete.gdshader"); var q2 := QuadMesh.new(); q2.size = Vector2(0.42, 0.26); var co: Array[Transform3D] = []; var kc: Array[Color] = []
	for i in 160: co.append(Transform3D(Basis.IDENTITY, Vector3(r.randf(), r.randf(), r.randf()))); kc.append(Color(["ff5a4a", "ffd23c", "5ac8f0", "8ae06a", "ff9ad0", "fff6e0"][i % 6]))
	var cf := _varios(q2, co, _confete, kc); cf.custom_aabb = AABB(Vector3(-900, -10, -900), Vector3(1800, 200, 1800)); cf.visible = false; _nos.conf = cf


func _varios(m: Mesh, l: Array[Transform3D], mat: Material, cores: Array[Color] = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = not cores.is_empty(); mm.mesh = m; mm.instance_count = l.size()
	for i in l.size():
		mm.set_instance_transform(i, l[i])
		if not cores.is_empty(): mm.set_instance_color(i, cores[i])
	var i := MultiMeshInstance3D.new(); i.multimesh = mm; i.material_override = mat; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(i); return i


## Chuva de papel picado sobre quem venceu; a torcida faz a ola junto.
func confete(p: Vector3) -> void:
	if _nivel == 0 or _confete_t < 1.2: return
	_confete_t = 0.0; _confete.set_shader_parameter("centro", Vector3(p.x, 0, p.z)); _nos.conf.visible = true; _ola = 0.0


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
	var m := ShaderMaterial.new(); m.shader = load("res://assets/shaders/chao.gdshader"); m.set_shader_parameter("grao", grao); m.set_shader_parameter("tinta", cor); m.set_shader_parameter("escala", esc); _chaos.append(m)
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
	festa = maxf(0.0, festa - dt * 0.45); _vivo_t += dt
	if _vivo_t > _prox_ola: _prox_ola = _vivo_t + randf_range(13, 24); _ola = 0.0
	if _ola >= 0.0: _ola += dt * 0.30; _torcida.set_shader_parameter("ola", _ola); if _ola > 1.35: _ola = -9.0; _torcida.set_shader_parameter("ola", -9.0)
	_confete_t += dt
	if _nos.conf.visible: _confete.set_shader_parameter("t", _confete_t); if _confete_t > 5.0: _nos.conf.visible = false
	_torcida.set_shader_parameter("festa", smoothstep(0.0, 0.5, festa))
	_petalas.set_shader_parameter("centro", foco)
	_t_fech = move_toward(_t_fech, 1.0 if fechado else 0.0, dt * 2.0); _portal.set_shader_parameter("fechado", _t_fech)


## Esconde o cenário enquanto a finalização acontece no palco; o sol continua.
func palco(sim: bool) -> void:
	for q in get_children(): if q is GeometryInstance3D: q.visible = not sim
	if not sim: qualidade(_nivel); _nos.conf.visible = _confete_t < 5.0


## nível: 2 alto, 1 médio, 0 leve
func qualidade(n: int) -> void:
	_nivel = n
	sol.shadow_enabled = n > 0
	RenderingServer.directional_shadow_atlas_set_size(2048 if n > 1 else 1024, true)
	for q in ["cap", "pas", "bor", "cai", "ped"]: _nos[q].visible = n > 0
	for m in _chaos: m.set_shader_parameter("nuvens", 0.16 if n > 0 else 0.0)
	_nos.pet.visible = n > 0; _nos.pin.visible = n > 0; _nos.tor.multimesh.visible_instance_count = -1 if n > 0 else 90
