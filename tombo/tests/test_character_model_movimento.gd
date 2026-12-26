extends TestBase
## Clipes de assets/animations/movimento.res: duração, encaixe das pontas e pé no chão.

const LIB := "res://assets/animations/movimento.res"
const BASE := "res://assets/animations/base.res"
## clipe -> [duração mínima, máxima, pose em que começa, pose em que termina]
const CLIPS := {
	"Trote_Loop": [0.6, 0.75, "", ""], "Corrida_Loop": [0.45, 0.6, "", ""],
	"Corrida_Inicio": [0.3, 0.4, "Parado_Loop", "Corrida_Loop"], "Corrida_Freada": [0.4, 0.5, "Corrida_Loop", "Parado_Loop"],
	"Meia_Volta": [0.35, 0.5, "Trote_Loop", "Trote_Loop"], "Tropeco": [0.55, 0.7, "Trote_Loop", "Trote_Loop"],
	"Ocioso_1": [3.0, 5.0, "Parado_Loop", "Parado_Loop"], "Ocioso_2": [3.0, 5.0, "Parado_Loop", "Parado_Loop"], "Ocioso_3": [3.0, 5.0, "Parado_Loop", "Parado_Loop"],
	"Pouso_Leve": [0.25, 0.35, "", "Parado_Loop"], "Pouso_Pesado": [0.6, 0.8, "", "Parado_Loop"],
	"Levantar_Frente": [1.0, 1.6, "", "Parado_Loop"], "Levantar_Costas": [1.0, 1.6, "", "Parado_Loop"],
}
## clipe -> [velocidade no chão m/s, passada em metros por ciclo]
const GAITS := {"Trote_Loop": [5.4, 3.6], "Corrida_Loop": [9.0, 4.7]}

var _skel: Skeleton3D
var _player: AnimationPlayer


func _rig() -> Node3D:
	var m: Node3D = (load("res://src/character/model/character_model.gd") as GDScript).call("create", {})
	root.add_child(m)
	_skel = m.call("skeleton")
	_player = AnimationPlayer.new()
	_skel.get_parent().add_child(_player)
	_player.root_node = NodePath("..")
	_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var lib := (load(BASE) as AnimationLibrary).duplicate()
	var mov := load(LIB) as AnimationLibrary
	for clip in mov.get_animation_list():
		lib.add_animation(clip, mov.get_animation(clip))
	_player.add_animation_library("", lib)
	return m


## Posições dos ossos principais no instante t.
func _pose(clip: String, t: float) -> Array[Vector3]:
	_player.play(clip)
	_player.seek(t, true)
	var out: Array[Vector3] = []
	for b: String in ["pelvis", "Head", "hand_l", "hand_r", "calf_l", "calf_r", "ball_l", "ball_r"]:
		out.append(_skel.get_bone_global_pose(_skel.find_bone(b)).origin)
	return out


func _gap(a: Array[Vector3], b: Array[Vector3]) -> float:
	var worst := 0.0
	for i in a.size():
		worst = maxf(worst, a[i].distance_to(b[i]))
	return worst


func t_clips_and_ends() -> bool:
	var m := _rig()
	var bad: Array[String] = []
	for clip: String in CLIPS:
		if not _player.has_animation(clip):
			bad.append(clip + " não existe")
			continue
		var want: Array = CLIPS[clip]
		var a := _player.get_animation(clip)
		if a.length < want[0] or a.length > want[1]:
			bad.append("%s dura %.2f s" % [clip, a.length])
		if (a.loop_mode != Animation.LOOP_NONE) != clip.ends_with("_Loop"):
			bad.append(clip + ": modo de loop")
		var last := a.length - 0.0001
		if want[2] != "" and _gap(_pose(clip, 0.0), _pose(want[2], 0.0)) > 0.03:
			bad.append("%s não começa em %s" % [clip, want[2]])
		if want[3] != "" and _gap(_pose(clip, last), _pose(want[3], 0.0)) > 0.03:
			bad.append("%s não termina em %s" % [clip, want[3]])
		if clip.ends_with("_Loop") and _gap(_pose(clip, 0.0), _pose(clip, last)) > 0.03:
			bad.append(clip + " não fecha")
		for t in a.get_track_count():
			if String(a.track_get_path(t)) == "Skeleton3D:root" and a.track_get_type(t) == Animation.TYPE_POSITION_3D:
				bad.append(clip + " desloca a raiz")
	check(bad.is_empty(), "clipes de movimento: duração, pontas e loop %s" % [bad])
	m.free()
	return true


func t_nothing_under_ground() -> bool:
	var m := _rig()
	var bad: Array[String] = []
	for clip: String in CLIPS:
		var L := _player.get_animation(clip).length
		for i in 25:
			_player.play(clip)
			_player.seek(L * i / 24.0, true)
			for b: String in ["ball_l", "ball_r", "foot_l", "foot_r", "hand_l", "hand_r", "calf_l", "calf_r", "Head", "pelvis"]:
				var y := _skel.get_bone_global_pose(_skel.find_bone(b)).origin.y
				if y < (0.005 if b.begins_with("ball") else 0.045 if b.begins_with("calf") else 0.02):
					bad.append("%s %s %.3f em %.0f%%" % [clip, b, y, i / 0.24])
	check(bad.is_empty(), "nenhum osso entra no chão %s" % [bad])
	m.free()
	return true


## No apoio a bola do pé recua na velocidade do chão: a soma do deslize fica em centímetros.
func t_feet_do_not_slide() -> bool:
	var m := _rig()
	for clip: String in GAITS:
		var speed: float = GAITS[clip][0]
		var L := _player.get_animation(clip).length
		check(absf(L * speed - GAITS[clip][1]) < 0.05, "%s: passada de %.2f m por ciclo" % [clip, L * speed])
		for side: String in ["ball_l", "ball_r"]:
			var bone := _skel.find_bone(side)
			var slip := 0.0
			var contact := 0
			var last := Vector3.ZERO
			for i in 241:
				_player.play(clip)
				_player.seek(minf(L * i / 240.0, L - 0.0001), true)
				var p := _skel.get_bone_global_pose(bone).origin
				if i > 0 and p.y < 0.02 and last.y < 0.02:
					contact += 1
					slip += (last.z - p.z) - speed * L / 240.0
				last = p
			check(contact > 30 and absf(slip) < 0.04, "%s %s: desliza %.1f cm em %d%% do ciclo no chão" % [clip, side, slip * 100, contact / 2.4])
	m.free()
	return true
