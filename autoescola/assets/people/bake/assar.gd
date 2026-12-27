extends SceneTree
## Assa as peças do voluntário do projeto TOMBO (mesmo dono) para Autoescola:
## arrays leves por peça, esqueleto e só as animações usadas aqui.
## Rodar DENTRO do projeto TOMBO: godot --headless --path <tombo> --script <este> -- <autoescola>

const LAYERS := ["pele_rosto", "detalhe", "pele_corpo", "traje_camiseta", "traje_sueter", "traje_jaqueta", "traje_camisa",
	"traje_cargo", "traje_moletom", "sapato_tenis", "sapato_bota", "sapato_cano", "cabelo_curto", "cabelo_afro",
	"cabelo_comprido", "palha", "liso"]
## Índice da cor no shader: 0 nada, 1 pele, 2 cabelo, 3 cima, 4 baixo, 5 calçado, 6 chapéu, 7 branco, 8 escuro.
## prefixo -> [tinta A, tinta B, rugosidade]
const PAINT := {"rosto": [1, 2, 0.52], "pele_": [1, 1, 0.55], "hair_": [2, 2, 0.5], "top_": [3, 7, 0.85], "bottom_": [4, 7, 0.9],
	"shoes_": [5, 1, 0.7], "hat_": [6, 8, 0.8], "face_": [8, 8, 0.2]}
const HI_ERR := [0.0, 0.006, 0.014, 0.034]
const LO_ERR := [0.030, 0.07, 0.15, 0.4]
const CLIPS := {"base": ["Driving_Loop", "Sitting_Idle_Loop", "Idle_Talking_Loop", "Idle_TalkingPhone_Loop", "Walk_Loop", "Walk_Formal_Loop",
	"Idle_FoldArms_Loop", "Idle_Loop", "Hit_Knockback", "NinjaJump_Idle_Loop", "Swim_Idle_Loop"],
	"movimento": ["Trote_Loop", "Corrida_Loop", "Parado_Loop", "Levantar_Costas", "Levantar_Frente", "Tropeco", "Ocioso_1", "Ocioso_2"],
	"emotes": ["Pose_Sentado", "Gesto_Aceno", "Gesto_Aqui_Nao", "Reacao_Susto"]}

var out := {}
var skin: Skin


func _initialize() -> void:
	var to: String = OS.get_cmdline_user_args()[0]
	var scene: Node = load("res://assets/characters/voluntario.glb").instantiate()
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).begins_with("sombra_"):
			continue
		if skin == null:
			skin = mi.skin
		_part(String(mi.name), mi.mesh)
	_helmet(scene.find_children("*", "Skeleton3D", true, false)[0], skin)
	# Resource puro com metadados: não depende de script de nenhum dos dois projetos.
	var res := Resource.new()
	res.set_meta("parts", out)
	res.set_meta("skin", skin)
	print("salvar ", ResourceSaver.save(res, "user://pecas.res", ResourceSaver.FLAG_COMPRESS))
	_skeleton(scene.find_children("*", "Skeleton3D", true, false)[0])
	_clips()
	for f: String in ["pecas.res", "esqueleto.res", "animacoes.res"]:
		DirAccess.copy_absolute(ProjectSettings.globalize_path("user://" + f), to + "/assets/people/" + f)
	quit()


func _paint_of(n: String) -> Array:
	for k: String in PAINT:
		if n.begins_with(k):
			return PAINT[k]
	return [0, 0, 0.8]


func _part(n: String, mesh: Mesh) -> void:
	var p := _paint_of(n)
	# Fio e lapela têm erro medido grande: de longe ninguém nota, então afrouxa.
	var loose := 3.0 if n.begins_with("hair_") else (2.0 if n in ["top_colete", "top_jaqueta"] else 1.0)
	var hi := _empty()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var layer: int = LAYERS.find(mesh.surface_get_material(s).resource_name)
		assert(layer >= 0)
		var base: int = hi.v.size()
		var count: int = a[Mesh.ARRAY_VERTEX].size()
		hi.v.append_array(a[Mesh.ARRAY_VERTEX])
		hi.n.append_array(a[Mesh.ARRAY_NORMAL])
		hi.t.append_array(a[Mesh.ARRAY_TANGENT])
		hi.uv.append_array(a[Mesh.ARRAY_TEX_UV])
		hi.uv2.append_array(a[Mesh.ARRAY_TEX_UV2])
		hi.b.append_array(PackedInt32Array(a[Mesh.ARRAY_BONES]))
		hi.w.append_array(PackedFloat32Array(a[Mesh.ARRAY_WEIGHTS]))
		assert(a[Mesh.ARRAY_BONES].size() == count * 4)
		for i in count:
			var c: Color = a[Mesh.ARRAY_COLOR][i]
			var tint: int = p[0] if c.a > 0.75 else (p[1] if c.a > 0.25 else 0)
			var eye: bool = a[Mesh.ARRAY_TEX_UV2][i].y > 0.5
			hi.c.append(Color(c.r, c.g, c.b, 1))
			hi.k.append_array([layer, tint, int(255 * (0.12 if eye else float(p[2]))), 1 if tint == 1 else 0])
		var levels: Array = [[0.0, a[Mesh.ARRAY_INDEX]]]
		var raw := RenderingServer.mesh_get_surface(mesh.get_rid(), s)
		for l: Dictionary in raw.lods:
			var idx := PackedInt32Array()
			var bytes: PackedByteArray = l.index_data
			if count <= 65536:
				for k in bytes.size() / 2:
					idx.append(bytes.decode_u16(k * 2))
			else:
				idx = bytes.to_int32_array()
			levels.append([l.edge_length, idx])
		for e in HI_ERR.size():
			_append(hi.lods[e], _pick(levels, HI_ERR[e]), base)
		var lo_levels: Array = LO_ERR.map(func(x: float) -> PackedInt32Array: return _pick(levels, x * loose))
		if not hi.has("_lo"):
			hi["_lo"] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
		for e in LO_ERR.size():
			_append(hi._lo[e], lo_levels[e], base)
	var lo := _compact(hi, hi._lo)
	hi.erase("_lo")
	out[n] = {"hi": hi, "lo": lo}
	print(n, " hi ", hi.v.size(), "v ", hi.lods.map(func(x: PackedInt32Array) -> int: return x.size() / 3), "  lo ", lo.v.size(), "v ", lo.lods.map(func(x: PackedInt32Array) -> int: return x.size() / 3))


func _pick(levels: Array, err: float) -> PackedInt32Array:
	var best: PackedInt32Array = levels[0][1]
	for l: Array in levels:
		if l[0] <= err * 1.15:
			best = l[1]
	return best


func _append(dst: PackedInt32Array, src: PackedInt32Array, base: int) -> void:
	for i in src:
		dst.append(i + base)


func _empty() -> Dictionary:
	return {"v": PackedVector3Array(), "n": PackedVector3Array(), "t": PackedFloat32Array(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(),
		"c": PackedColorArray(), "k": PackedByteArray(), "b": PackedInt32Array(), "w": PackedFloat32Array(),
		"lods": [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]}


## Só os vértices que o nível leve usa: a GPU anima vértice, não triângulo.
func _compact(hi: Dictionary, lods: Array) -> Dictionary:
	var lo := _empty()
	var map := {}
	for e in lods.size():
		for i: int in lods[e]:
			if not map.has(i):
				map[i] = map.size()
				lo.v.append(hi.v[i])
				lo.n.append(hi.n[i])
				lo.t.append_array(hi.t.slice(i * 4, i * 4 + 4))
				lo.uv.append(hi.uv[i])
				lo.uv2.append(hi.uv2[i])
				lo.c.append(hi.c[i])
				lo.k.append_array(hi.k.slice(i * 4, i * 4 + 4))
				lo.b.append_array(hi.b.slice(i * 4, i * 4 + 4))
				lo.w.append_array(hi.w.slice(i * 4, i * 4 + 4))
			lo.lods[e].append(map[i])
	return lo


## Capacete fechado de moto: casco elíptico com queixeira e viseira escura.
func _helmet(skel: Skeleton3D, sk: Skin) -> void:
	var bind := -1
	for i in sk.get_bind_count():
		if String(sk.get_bind_name(i)) == "Head" or sk.get_bind_bone(i) == skel.find_bone("Head"):
			bind = i
	assert(bind >= 0)
	var c := Vector3(0, 1.70, 0.028)
	for level: Array in [["hi", 28, 18], ["lo", 14, 9]]:
		var p := _empty()
		var nu: int = level[1]
		var nv: int = level[2]
		for j in nv + 1:
			var th := lerpf(0.0, PI * 0.80, float(j) / nv)
			for i in nu + 1:
				var ph := TAU * i / nu
				var d := Vector3(sin(th) * sin(ph), cos(th), sin(th) * cos(ph))
				var front := maxf(d.z, 0.0)
				var r := Vector3(0.130, 0.156, 0.152)
				var q := Vector3(d.x * r.x, d.y * r.y, d.z * r.z)
				if q.y < 0.0:                      # laterais descem retas, queixeira avança
					q.y *= 1.27
					q.x *= 1.0 + 0.22 * -d.y
					q.z *= 1.0 + (0.30 if d.z > 0.0 else 0.12) * -d.y
				var visor := front > 0.45 and d.y > -0.12 and d.y < 0.50
				if visor:
					q *= 0.985
				p.v.append(c + q)
				p.n.append(Vector3(d.x / r.x, d.y / r.y, d.z / r.z).normalized())
				p.t.append_array([1.0, 0.0, 0.0, 1.0])
				p.uv.append(Vector2(0.5, 0.5))
				p.uv2.append(Vector2.ZERO)
				p.c.append(Color.WHITE)
				p.k.append_array([LAYERS.find("liso"), 8 if visor else 6, 20 if visor else 70, 0])
				p.b.append_array([bind, 0, 0, 0])
				p.w.append_array([1.0, 0.0, 0.0, 0.0])
		for j in nv:
			for i in nu:
				var a := j * (nu + 1) + i
				for e in 4:
					p.lods[e].append_array([a, a + 1, a + nu + 1, a + 1, a + nu + 2, a + nu + 1])
		if not out.has("hat_moto"):
			out["hat_moto"] = {}
		out.hat_moto[level[0]] = p


func _skeleton(src: Skeleton3D) -> void:
	var rig := Node3D.new()
	rig.name = "Rig"
	rig.rotation.y = PI
	var sk := Skeleton3D.new()
	sk.name = "Skeleton3D"
	for b in src.get_bone_count():
		sk.add_bone(src.get_bone_name(b))
	for b in src.get_bone_count():
		sk.set_bone_parent(b, src.get_bone_parent(b))
		sk.set_bone_rest(b, src.get_bone_rest(b))
	sk.reset_bone_poses()
	rig.add_child(sk)
	sk.owner = rig
	var pk := PackedScene.new()
	pk.pack(rig)
	print("esqueleto ", ResourceSaver.save(pk, "user://esqueleto.res", ResourceSaver.FLAG_COMPRESS))


## Sem dedos: ninguém vê a mão do pedestre abrir, e são 30 trilhas por pessoa.
func _clips() -> void:
	var lib := AnimationLibrary.new()
	for f: String in CLIPS:
		var from: AnimationLibrary = load("res://assets/animations/%s.res" % f)
		for n: String in CLIPS[f]:
			var a: Animation = from.get_animation(n).duplicate(true)
			var fingers := n in ["Driving_Loop"]
			for t in range(a.get_track_count() - 1, -1, -1):
				var bone := String(a.track_get_path(t)).get_slice(":", 1)
				if (not fingers and (bone.begins_with("index") or bone.begins_with("middle") or bone.begins_with("ring") or bone.begins_with("pinky") or bone.begins_with("thumb"))) \
						or a.track_get_type(t) == Animation.TYPE_SCALE_3D or bone.begins_with("ball"):
					a.remove_track(t)
			lib.add_animation(n, a)
			var hip := ""
			for t in a.get_track_count():
				if a.track_get_type(t) == Animation.TYPE_POSITION_3D:
					hip += String(a.track_get_path(t)) + " "
			print(n, " trilhas ", a.get_track_count(), " pos: ", hip)
	print("animacoes ", ResourceSaver.save(lib, "user://animacoes.res", ResourceSaver.FLAG_COMPRESS))
