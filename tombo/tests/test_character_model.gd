extends TestBase
## Modelo do voluntário, roupas, expressões e clipes de emote.

const REST := "res://art_src/character/rest_ual2.json"
const BUDGET := 18000
const SHADOW_BUDGET := 6000
const SLOTS: Array[String] = ["hair", "hat", "face", "top", "bottom", "shoes"]
# Actor.Mode; scripts de teste compilam antes dos autoloads e não podem citar a classe.
const MODE_CONTROLLED := 0
const MODE_EMOTE := 1


func _catalog() -> Node:
	return root.get_node("Catalog")


func _model(look := {}) -> Variant:
	var m: Variant = (load("res://src/character/model/character_model.gd") as GDScript).call("create", look)
	root.add_child(m)
	return m


## `shadow`: conta só o corpo de sombra, que a câmera não vê.
func _tris(m: Node3D, shadow := false) -> int:
	var n := 0
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh and mi.visible and (mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY) == shadow:
			for s in mi.mesh.get_surface_count():
				n += mi.mesh.surface_get_array_index_len(s) / 3
	return n


func t_scene_and_skeleton() -> bool:
	var m: Variant = (load("res://assets/characters/voluntario.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await process_frame
	var skel: Skeleton3D = m.skeleton()
	check(skel != null and String(skel.name) == "Skeleton3D", "cena instancia com Skeleton3D")
	var rest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REST))
	var missing := 0
	var worst := 0.0
	for bone: String in rest:
		var i := skel.find_bone(bone)
		if i < 0:
			missing += 1
			continue
		var d: Dictionary = rest[bone]
		var xf := Transform3D(Basis(Quaternion(d.r[0], d.r[1], d.r[2], d.r[3]).normalized()), Vector3(d.t[0], d.t[1], d.t[2]))
		var r := skel.get_bone_rest(i)
		worst = maxf(worst, maxf(r.origin.distance_to(xf.origin), r.basis.get_rotation_quaternion().angle_to(xf.basis.get_rotation_quaternion())))
		var parent := skel.get_bone_parent(i)
		if (skel.get_bone_name(parent) if parent >= 0 else "") != String(d.parent if d.parent else ""):
			missing += 1
	check(missing == 0, "ossos e hierarquia do UAL2 (%d fora)" % missing)
	check(worst < 0.002, "descanso igual ao do UAL2 (desvio %.5f)" % worst)
	# Frente = -Z: a ponta do pé fica à frente do tornozelo; pés no chão e 1,8 m.
	var to_root: Transform3D = m.global_transform.affine_inverse() * skel.global_transform
	var toe := to_root * skel.get_bone_global_rest(skel.find_bone("ball_l")).origin
	var ankle := to_root * skel.get_bone_global_rest(skel.find_bone("foot_l")).origin
	check(toe.z < ankle.z - 0.05, "frente do personagem é -Z")
	check(toe.x < 0.0, "esquerda do personagem é -X")
	m.free()
	return true


func t_every_combination() -> bool:
	var ids := {}
	for slot in SLOTS:
		ids[slot] = (_catalog().call("all", "cosmetics") as Array).filter(func(d: Dictionary) -> bool: return d.slot == slot).map(func(d: Dictionary) -> String: return d.id)
		check(ids[slot].size() >= 2, "opções em %s" % slot)
	var m: Variant = _model()
	var broken := 0
	var worst_shadow := 0
	var worst_look := {"hair": "careca", "hat": "sem_chapeu", "face": "sem_rosto", "top": ids.top[0], "bottom": ids.bottom[0], "shoes": ids.shoes[0]}
	# Só cabelo e chapéu dependem um do outro. Testar os pares que se tocam cobre tudo sem as
	# milhares de combinações; cada grupo guarda a mais pesada e o fim veste todas juntas.
	for group: Array in [["hair", "hat"], ["face", "hat"], ["top", "bottom"], ["bottom", "shoes"]]:
		var heaviest := {"look": worst_look.duplicate(), "tris": 0}
		for a: String in ids[group[0]]:
			for b: String in ids[group[1]]:
				var look := worst_look.duplicate()
				look[group[0]] = a
				look[group[1]] = b
				m.apply_look(look)
				for slot in SLOTS:
					var mi := m.skeleton().get_node(slot.capitalize()) as MeshInstance3D
					var wants := String(_catalog().call("get_def", "cosmetics", look[slot]).mesh) != ""
					if m.look[slot] != look[slot] or (mi.mesh != null) != wants:
						broken += 1
				worst_shadow = maxi(worst_shadow, _tris(m, true))
				if _tris(m) > heaviest.tris:
					heaviest = {"look": look, "tris": _tris(m)}
		worst_look = heaviest.look
	m.apply_look(worst_look)
	var worst := _tris(m)
	worst_shadow = maxi(worst_shadow, _tris(m, true))
	check(broken == 0, "todas as combinações vestem a peça pedida (%d erradas)" % broken)
	check(worst_shadow > 0 and worst_shadow <= SHADOW_BUDGET, "sombra no pior caso: %d triângulos (limite %d)" % [worst_shadow, SHADOW_BUDGET])
	check(worst <= BUDGET, "pior caso %d triângulos (limite %d) %s" % [worst, BUDGET, worst_look])
	m.free()
	return true


func t_look_defaults_and_scale() -> bool:
	var m: Variant = _model({"top": "nao_existe", "height": 5.0})
	check(_catalog().call("get_def", "cosmetics", m.look.top).get("slot", "") == "top", "id inválido cai no padrão")
	check(m.body_scale() <= 1.1001, "altura limitada (%.2f)" % m.body_scale())
	m.apply_look({"height": 0.9})
	near(m.skeleton().global_basis.get_scale().x, 0.9, 0.001, "altura vira escala uniforme")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var looks := {}
	for i in 20:
		var l: Dictionary = m.random_look(rng)
		m.apply_look(l)
		looks[str(l)] = true
	check(looks.size() > 15, "random_look varia (%d de 20)" % looks.size())
	m.free()
	return true


func t_expressions_and_blink() -> bool:
	var m: Variant = _model()
	var face := m.skeleton().get_node("Rosto") as MeshInstance3D
	var seen := {}
	for e: String in ["neutro", "feliz", "susto", "dor", "tonto"]:
		m.alive = false
		m.set_expression(e)
		var key := str(face.get_instance_shader_parameter("uv_sel"))
		for i in face.get_blend_shape_count():
			key += " %.2f" % face.get_blend_shape_value(i)
		seen[key] = true
	check(seen.size() == 5, "cinco expressões diferentes (%d)" % seen.size())
	m.set_expression("neutro")
	m.alive = true
	var blink := face.find_blend_shape_by_name("piscar")
	var peak := 0.0
	for i in 600:
		m._process(1.0 / 60.0)
		peak = maxf(peak, face.get_blend_shape_value(blink))
	check(peak > 0.8, "pisca sozinho (%.2f)" % peak)
	m.free()
	return true


func _clip(id: String) -> Animation:
	for path: String in ["res://assets/animations/base.res", "res://assets/animations/emotes.res"]:
		var lib := load(path) as AnimationLibrary
		if lib.has_animation(id):
			return lib.get_animation(id)
	return null


func t_emote_clips() -> bool:
	var m: Variant = _model()
	var skel: Skeleton3D = m.skeleton()
	var player := AnimationPlayer.new()
	skel.get_parent().add_child(player)
	player.root_node = NodePath("..")
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var lib := AnimationLibrary.new()
	player.add_animation_library("", lib)
	var count := {}
	var bad: Array[String] = []
	var feet := [skel.find_bone("ball_l"), skel.find_bone("ball_r")]
	for def: Dictionary in _catalog().call("all", "emotes"):
		count[def.kind] = int(count.get(def.kind, 0)) + 1
		var a := _clip(def.clip)
		if a == null:
			bad.append("%s sem clipe" % def.id)
			continue
		if (a.loop_mode != Animation.LOOP_NONE) != bool(def.loop):
			bad.append("%s: loop do clipe difere do json" % def.id)
		for t in a.get_track_count():
			if skel.find_bone(a.track_get_path(t).get_concatenated_subnames()) < 0:
				bad.append("%s: trilha sem osso" % def.id)
				break
		lib.add_animation(def.clip, a)
		player.play(def.clip)
		var poses: Array[Array] = []
		var low := 1.0
		var drift := 0.0
		for s in 25:
			player.seek(minf(a.length * s / 24.0, a.length - 0.0001), true)
			if s in [0, 24]:
				var p: Array = [skel.get_bone_pose_position(skel.find_bone("pelvis"))]
				for i in skel.get_bone_count():
					p.append(skel.get_bone_pose_rotation(i))
				poses.append(p)
			for f: int in feet:
				low = minf(low, skel.get_bone_global_pose(f).origin.y)
			var hip := skel.get_bone_global_pose(skel.find_bone("pelvis")).origin
			drift = maxf(drift, Vector2(hip.x, hip.z).length())
		var gap := (poses[0][0] as Vector3).distance_to(poses[1][0])
		for i in range(1, poses[0].size()):
			gap = maxf(gap, (poses[0][i] as Quaternion).angle_to(poses[1][i]))
		if def.loop and gap > 0.06:
			bad.append("%s não fecha o loop (%.3f)" % [def.id, gap])
		if low < -0.03:
			bad.append("%s enterra o pé (%.3f)" % [def.id, low])
		if drift > 0.35:
			bad.append("%s sai do lugar (%.2f)" % [def.id, drift])
		lib.remove_animation(def.clip)
	for b in bad:
		printerr("  ", b)
	check(bad.is_empty(), "clipes existem, fecham o loop, sem enterrar o pé nem sair do lugar")
	check(int(count.get("danca", 0)) >= 8 and int(count.get("gesto", 0)) >= 8, "8+ danças e 8+ gestos %s" % count)
	check(int(count.get("pose", 0)) >= 12 and int(count.get("reacao", 0)) >= 4, "12+ poses e 4+ reações")
	m.free()
	return true


func t_actor_plays_emotes() -> bool:
	var g: Node3D = (load("res://tests/gym.gd") as GDScript).new()
	root.add_child(g)
	await sim(0.1)
	var a: Variant = g.call("actor", Vector3(0, 0.05, 0))
	await sim(0.4)
	a.play_emote("danca_passinho")
	await sim(4.2)
	check(a.mode == MODE_EMOTE, "dança continua em loop depois do primeiro ciclo")
	check(a.global_position.length() < 0.1, "dança no lugar")
	a.play_emote("gesto_aceno")
	await sim(3.2)
	check(a.mode == MODE_CONTROLLED, "gesto termina e devolve o controle")
	g.queue_free()
	return true
