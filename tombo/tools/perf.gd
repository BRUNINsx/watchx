extends SceneTree
## Mede o custo do jogo com números que valem em qualquer máquina. Use tools/perf.sh.
##  --mode=render  draw calls, triângulos e VRAM por ponto do mapa e por preset
##  --mode=cpu     milissegundos de CPU por quadro em situações de jogo, sem tela
##  --map=arena  mede outro mapa, de todos os pontos de partida dele
##  --presets=low,medium  --only=praca,dirigindo  --dump=praca (o que está na tela)

## Proporção de um celular 20:9. A tela de medir é pequena (lavapipe é lento) e o
## limiar de LOD acompanha, então a contagem é a de uma tela de REF_WIDTH.
const SIZE := Vector2i(480, 216)
const REF_WIDTH := 2400.0
const FOV := 66.0
## nome -> grupo do ponto de partida, ou posição dos olhos.
const SPOTS := {
	"praca": "spawn_player", "morro": "spawn_ladeira_topo", "avenida": "spawn_avenida",
	"praia": Vector3(0, 2.6, 120), "demolicao": "spawn_demolicao", "telhados": "spawn_telhados",
	"martelos": "spawn_martelos", "mega_rampa": "spawn_mega_rampa", "escadaria": "spawn_escadaria_topo",
}
const SCENES := ["parado", "dirigindo", "ragdolls", "multidao", "pilha", "batida"]
const VISIBLE := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
const SHADOW := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW
const CANVAS := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS
const DRAWS := RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
const PRIMS := RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME
const OBJECTS := RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME

var opt := {}
var game: Node
var settings: Node
var quality: Node


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var p := arg.trim_prefix("--").split("=", true, 1)
		opt[p[0]] = p[1] if p.size() > 1 else ""
	seed(7)
	await process_frame
	game = root.get_node("Game")
	settings = root.get_node("Settings")
	quality = root.get_node("Quality")
	settings.set("_dirty", true)     # não grava as preferências mexidas aqui
	if opt.get("mode", "cpu") == "render":
		await _render()
	else:
		await _cpu()
	quit()


func _wanted(id: String) -> bool:
	return not opt.has("only") or id in String(opt.only).split(",")


func _start(sandbox := false) -> Variant:
	var t := Time.get_ticks_msec()
	if sandbox:
		game.call("start_sandbox", opt.get("map", "vila_tombo"))
	else:
		game.call("start_free", opt.get("map", "vila_tombo"), "compacto")
	while Time.get_ticks_msec() - t < 60000:
		await process_frame
		var gp: Variant = game.get("gameplay")
		if gp and gp.is_ready and not game.get("_busy"):
			break
	print("carregar partida: %d ms" % (Time.get_ticks_msec() - t))
	return game.get("gameplay")


# --- Desenho -------------------------------------------------------------------

func _render() -> void:
	root.size = SIZE
	settings.call("set_value", "gfx/dynamic_resolution", false)
	var presets := String(opt.get("presets", "medium")).split(",")
	settings.call("set_value", "gfx/preset", presets[0])
	print("%-8s %-11s %6s %9s %7s %9s %6s %6s" % ["preset", "ponto", "draws", "triang.", "sombra", "tri.somb", "TOTAL", "hud"])
	if opt.has("map") or SPOTS.keys().any(_wanted):
		await _spots(presets)
	for id: String in SCENES:
		if not _wanted(id) or (opt.has("map") and not opt.has("only")):
			continue
		var gp: Variant = await _start(id == "pilha")
		await call("_do_" + id, gp)
		await _frames(10)
		_row(presets[0], id, _info(), "")
	print("VRAM: texturas %.1f MB, malhas %.1f MB, total %.1f MB" % [
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	_materials()


func _row(preset: String, id: String, r: Dictionary, extra: String) -> void:
	print("%-8s %-11s %6d %9d %7d %9d %6d %6d  %s" % [preset, id, r.draws, r.prims, r.sdraws, r.sprims, r.draws + r.sdraws + r.canvas, r.canvas, extra])


## Oito direções por ponto; fica a mais cara.
func _spots(presets: PackedStringArray) -> void:
	var gp: Variant = await _start()
	var cam := Camera3D.new()
	cam.fov = FOV
	cam.far = 900.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	gp.add_child(cam)
	var spots := SPOTS
	if opt.has("map"):
		spots = {}
		for m: Node in gp.map.find_children("*", "Marker3D", true, false):
			for g in m.get_groups():
				if String(g).begins_with("spawn_"):
					spots[String(g).trim_prefix("spawn_")] = (m as Marker3D).global_position + Vector3.UP * 2.2
	for preset in presets:
		settings.call("set_value", "gfx/preset", preset)
		await _frames(3)
		for spot: String in spots:
			if not _wanted(spot):
				continue
			var at: Variant = spots[spot]
			var eye: Vector3 = at if at is Vector3 else (get_nodes_in_group(at)[0] as Marker3D).global_position + Vector3.UP * 2.2
			var worst := {}
			for i in 8:
				cam.global_transform = Transform3D(Basis.from_euler(Vector3(-0.12, TAU * i / 8.0, 0)), eye)
				cam.make_current()
				await _frames(1 if i else 20)
				var now := _info()
				if worst.is_empty() or now.draws + now.sdraws > worst.draws + worst.sdraws:
					worst = now
					worst.yaw = i
			_row(preset, spot, worst, "yaw=%d objetos=%d" % [worst.yaw, worst.objects])
			if opt.get("dump", "") == spot:
				cam.global_transform = Transform3D(Basis.from_euler(Vector3(-0.12, TAU * worst.yaw / 8.0, 0)), eye)
				await _frames(2)
				_dump(cam)


func _frames(n: int) -> void:
	for i in n:
		# O limiar que o jogo usaria num celular de REF_WIDTH, na escala desta tela.
		var lod: float = quality.call("lod_threshold", REF_WIDTH) if quality.has_method("lod_threshold") else float(quality.get("values").lod)
		root.mesh_lod_threshold = lod * SIZE.x / REF_WIDTH
		await RenderingServer.frame_post_draw


func _info() -> Dictionary:
	var vp := root.get_viewport_rid()
	var rs := RenderingServer
	return {
		"draws": rs.viewport_get_render_info(vp, VISIBLE, DRAWS), "prims": rs.viewport_get_render_info(vp, VISIBLE, PRIMS),
		"sdraws": rs.viewport_get_render_info(vp, SHADOW, DRAWS), "sprims": rs.viewport_get_render_info(vp, SHADOW, PRIMS),
		"objects": rs.viewport_get_render_info(vp, VISIBLE, OBJECTS), "canvas": rs.viewport_get_render_info(vp, CANVAS, DRAWS),
	}


## Quem está dentro da câmera, somado por pai, do mais caro ao mais barato.
func _dump(cam: Camera3D) -> void:
	var sums := {}
	var planes := cam.get_frustum()
	for node: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := node as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		var box := gi.global_transform * gi.get_aabb()
		var dist := cam.global_position.distance_to(box.get_center())
		if gi.visibility_range_end > 0.0 and dist > gi.visibility_range_end:
			continue
		var outside := false
		for p: Plane in planes:
			outside = outside or p.distance_to(box.get_support(-p.normal)) > 0.0
		if outside:
			continue
		var tris := 0
		var surfaces := 0
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
			var m := (gi as MeshInstance3D).mesh
			surfaces = m.get_surface_count()
			tris = _tris(m)
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
			var mm := (gi as MultiMeshInstance3D).multimesh
			surfaces = mm.mesh.get_surface_count()
			tris = _tris(mm.mesh) * mm.instance_count
		var key := "%s/%s" % [gi.get_parent().get_parent().name if gi.get_parent() is Node3D else "", gi.name]
		var s: Array = sums.get_or_add(key.rstrip("0123456789"), [0, 0, 0])
		s[0] += surfaces
		s[1] += tris
		s[2] += 1 if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else 0
	var keys := sums.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return sums[a][1] > sums[b][1])
	for k: String in keys.slice(0, 60):
		print("   %-44s superfícies %4d  triângulos(LOD0) %8d  sombra %d" % [k, sums[k][0], sums[k][1], sums[k][2]])


static func _tris(m: Mesh) -> int:
	var n := 0
	for i in m.get_surface_count():
		if m is ArrayMesh:
			var idx := (m as ArrayMesh).surface_get_array_index_len(i)
			n += (idx if idx > 0 else (m as ArrayMesh).surface_get_array_len(i)) / 3
		else:
			n += (m.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return n


func _materials() -> void:
	var mats := {}
	var shaders := {}
	for node: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := node as GeometryInstance3D
		var list: Array = [gi.material_override] if gi.material_override else []
		var mesh: Mesh = null
		if gi is MeshInstance3D:
			mesh = (gi as MeshInstance3D).mesh
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
			mesh = (gi as MultiMeshInstance3D).multimesh.mesh
		if list.is_empty() and mesh:
			for i in mesh.get_surface_count():
				list.append(mesh.surface_get_material(i))
		for m: Material in list:
			if m:
				mats[m] = true
				if m is ShaderMaterial:
					shaders[(m as ShaderMaterial).shader.resource_path] = true
				else:
					shaders["%s transp=%d sombra=%d" % [m.get_class(), m.get("transparency"), m.get("shading_mode")]] = true
	print("materiais na cena: %d   shaders: %d %s" % [mats.size(), shaders.size(), shaders.keys().map(func(s: String) -> String: return s.get_file())])


# --- CPU ------------------------------------------------------------------------

func _cpu() -> void:
	var gp: Variant
	print("%-10s %6s %6s | %6s %6s %6s | %6s %5s %6s %6s" % ["situação", "medio", "p95", "script", "jolt", "quadro", "corpos", "km/h", "nos", "objs"])
	for id: String in SCENES:
		if not _wanted(id):
			continue
		gp = await _start(id == "pilha")
		await call("_do_" + id, gp)
		await _measure(id, gp)


func _do_parado(gp: Variant) -> void:
	await _wait(1.5)


func _do_dirigindo(gp: Variant) -> void:
	_board(gp, "spawn_avenida")
	await _wait(1.0)
	Input.action_press("veh_accel")
	Input.action_press("move_left", 0.25)
	await _wait(1.0)


func _do_ragdolls(gp: Variant) -> void:
	var xf: Transform3D = gp.map.get_spawn(&"player")
	for i in 8:
		var a: Variant = gp.spawn_actor(xf.translated(Vector3(i % 4 - 1.5, 0.5, i / 4 - 2.5)))
		a.apply_look(a.model.random_look())
		a.go_ragdoll(Vector3(randf_range(-3, 3), 7, randf_range(-3, 3)), Vector3.INF, 30.0)
	await _wait(0.6)


func _do_multidao(gp: Variant) -> void:
	var xf: Transform3D = gp.map.get_spawn(&"player")
	for i in 12:
		var a: Variant = gp.spawn_actor(xf.translated(Vector3(i % 6 * 1.2 - 3.0, 0.2, -4.0 - i / 6 * 2.0)))
		a.apply_look(a.model.random_look())
	await _wait(0.6)


func _do_pilha(gp: Variant) -> void:
	var xf: Transform3D = gp.map.get_spawn(&"player")
	var ids := ["caixote", "barril", "pneu"]
	for i in 60:
		gp.spawn_prop(ids[i % ids.size()], xf.translated(Vector3((i % 4) * 0.9 - 1.4, 0.5 + (i / 12) * 1.3, (i / 4 % 3) * 0.9 - 6.0)))
	await _wait(0.5)


func _do_batida(gp: Variant) -> void:
	_board(gp, "spawn_demolicao")
	await _wait(0.5)
	var v: Variant = gp.vehicle
	v.linear_velocity = -v.global_basis.z * 26.0
	Input.action_press("veh_accel")
	await _wait(0.3)


func _board(gp: Variant, group: String) -> void:
	var xf: Transform3D = (get_nodes_in_group(group)[0] as Marker3D).global_transform
	gp.vehicle.teleport(xf)
	gp.player.enter_vehicle(gp.vehicle)


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await process_frame


## Cada volta do laço é um passo de física e um quadro. O tempo da thread principal
## vem do kernel, então outro processo na mesma máquina não infla a média.
func _measure(id: String, gp: Variant) -> void:
	var probe := Probe.new()
	probe.process_physics_priority = 1000
	root.add_child(probe)
	var total := PackedFloat32Array()
	var script := 0.0
	var jolt := 0.0
	var bodies := 0
	var fastest := 0.0
	var frames := int(opt.get("frames", "240"))
	var cpu := _thread_ms()
	var last := Time.get_ticks_usec()
	for i in frames:
		await physics_frame
		var a := Time.get_ticks_usec()
		await process_frame
		var c := Time.get_ticks_usec()
		script += probe.stamp - a
		jolt += c - probe.stamp
		total.append((c - last) / 1000.0)
		last = c
		if i % 30 == 0:
			bodies = maxi(bodies, _awake_bodies())
			last = Time.get_ticks_usec()
		fastest = maxf(fastest, gp.vehicle.speed_kmh() if is_instance_valid(gp.vehicle) else 0.0)
	cpu = _thread_ms() - cpu
	Input.action_release("veh_accel")
	Input.action_release("move_left")
	probe.queue_free()
	total.sort()
	print("%-10s %6.2f %6.2f | %6.2f %6.2f %6.2f | %6d %5d %6d %6d" % [id, cpu / frames, total[int(frames * 0.95)], script / frames / 1000.0,
		jolt / frames / 1000.0, total[frames / 2], bodies, int(fastest), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_COUNT))])


func _awake_bodies() -> int:
	var n := 0
	for node: Node in root.find_children("*", "RigidBody3D", true, false):
		var b := node as RigidBody3D
		if b.can_process() and not b.freeze and not b.sleeping:
			n += 1
	return n


static func _thread_ms() -> float:
	var f := FileAccess.open("/proc/self/schedstat", FileAccess.READ)
	return float(f.get_line().get_slice(" ", 0)) / 1000000.0 if f else Time.get_ticks_usec() / 1000.0


class Probe extends Node:
	var stamp := 0

	func _physics_process(_delta: float) -> void:
		stamp = Time.get_ticks_usec()
