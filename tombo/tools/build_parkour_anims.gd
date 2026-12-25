extends SceneTree
## Gera os clipes de parkour que a biblioteca CC0 não tem (pendurado, escada,
## deitado, rastejando): poses posicionadas por IK sobre o esqueleto do jogo.
##   godot --headless --path . --script res://tools/build_parkour_anims.gd

const OUT := "res://assets/animations/parkour.res"
const BASE := "res://assets/animations/base.res"
const MODEL := "res://assets/characters/voluntario.tscn"
const FPS := 15

var skel: Skeleton3D
var b := {}
var rest: Array[Quaternion] = []       # rotação global de descanso


func _initialize() -> void:
	var model: Node = (load(MODEL) as PackedScene).instantiate()
	root.add_child(model)
	# Fora da árvore o Skeleton3D não atualiza a pose global e o IK erra.
	await process_frame
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	for i in skel.get_bone_count():
		b[String(skel.get_bone_name(i))] = i
		rest.append(skel.get_bone_global_rest(i).basis.get_rotation_quaternion())
	var lib := AnimationLibrary.new()
	lib.add_animation("Hang_Idle_Loop", _bake(_hang, 2.4))
	lib.add_animation("Ladder_Loop", _bake(_ladder, 1.0))
	lib.add_animation("Prone_Idle_Loop", _bake(_prone.bind(false), 3.0))
	lib.add_animation("Prone_Crawl_Loop", _bake(_prone.bind(true), 1.2))
	print("salvo ", OUT, " ", error_string(ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)))
	quit()


func _bake(pose: Callable, length: float) -> Animation:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR
	var tracks := {}
	for n: String in b:
		if n.contains("leaf"):
			continue
		var t := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(t, NodePath("Skeleton3D:" + n))
		tracks[n] = t
	var hip := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(hip, NodePath("Skeleton3D:pelvis"))
	var frames := roundi(length * FPS)
	for f in frames + 1:
		skel.reset_bone_poses()
		pose.call(float(f % frames) / frames)
		var time := length * f / frames
		for n: String in tracks:
			anim.rotation_track_insert_key(tracks[n], time, skel.get_bone_pose_rotation(b[n]))
		anim.position_track_insert_key(hip, time, skel.get_bone_pose_position(b.pelvis))
	anim.optimize(0.004, 0.006, 3)
	return anim


# --- Poses (espaço do esqueleto: frente +Z, esquerda +X, pés na origem) ---------

func _hang(t: float) -> void:
	var sway := sin(t * TAU)
	_body(Vector3(sway * 0.02, 1.03, 0.0), -4.0, 0.0, [2.0, 3.0, 2.0], -16.0)
	for s: String in ["l", "r"]:
		var side := 1.0 if s == "l" else -1.0
		_hand(s, Vector3(0.2 * side, 1.985, 0.37), Vector3(0.0, 0.25, 1.0), Vector3(0, -1, 0.25), Vector3(side * 0.7, -1.0, -0.2), 28.0)
		var y := 0.42 if s == "l" else 0.27
		_foot(s, Vector3(0.1 * side + sway * 0.01, y, 0.17), 40.0, Vector3(side * 0.35, 0.2, 1.0))


func _ladder(t: float) -> void:
	_body(Vector3(sin(t * TAU) * 0.025, 0.98, -0.02), 6.0, sin(t * TAU) * 3.0, [2.0, 2.0, 0.0], -14.0)
	for s: String in ["l", "r"]:
		var side := 1.0 if s == "l" else -1.0
		var h := _limb(fposmod(t + (0.0 if s == "l" else 0.5), 1.0))
		_hand(s, Vector3(0.17 * side, 1.4 + h.y, 0.33 - h.x * 0.1), Vector3(0, 0.55, 1.0), Vector3(0, -1, 0.4), Vector3(side, -0.8, -0.1), 60.0)
		var f := _limb(fposmod(t + (0.5 if s == "l" else 0.0), 1.0))
		_foot(s, Vector3(0.12 * side, 0.12 + f.y, 0.2 - f.x * 0.12), 0.0, Vector3(side * 0.45, 0.0, 1.0))


## Um membro na escada: 60% do ciclo preso no degrau (desce em relação ao corpo),
## 40% subindo dois degraus. x = afastamento da escada, y = altura.
func _limb(p: float) -> Vector2:
	if p < 0.6:
		return Vector2(0.0, 0.36 - 0.6 * p)
	var u := (p - 0.6) / 0.4
	return Vector2(sin(u * PI), 0.36 * smoothstep(0.0, 1.0, u))


func _prone(t: float, crawl: bool) -> void:
	var w := sin(t * TAU)
	var k := 1.0 if crawl else 0.0
	_body(Vector3(0.0, 0.13 + absf(w) * 0.015 * k, 0.0), 90.0, w * 7.0 * k, [-9.0, -13.0, -13.0], -34.0 + w * 2.0 * (1.0 - k))
	for s: String in ["l", "r"]:
		var side := 1.0 if s == "l" else -1.0
		var reach := w * side * k
		_hand(s, Vector3((0.2 if not crawl else 0.24) * side, 0.045 + maxf(cos(t * TAU) * side, 0.0) * 0.06 * k, 0.72 + reach * 0.14),
			Vector3(-0.35 * side, 0, 1.0), Vector3.DOWN, Vector3(side * 1.4, -0.4, -0.3), 12.0)
		var draw := maxf(-reach, 0.0)
		var foot := Vector3(side * (0.13 + draw * 0.22), 0.11, -0.8 + draw * 0.34)
		IKMath.two_bone(skel, b["thigh_" + s], b["calf_" + s], b["foot_" + s], foot, Vector3(side * (0.6 + draw * 2.0), -0.5, 0.2), 1.0,
			(Quaternion(Vector3.RIGHT, deg_to_rad(148.0)) * rest[b["foot_" + s]]).normalized())


# --- Ferramentas de pose ---------------------------------------------------------

## Quadril, inclinação do tronco (graus para a frente), balanço e coluna.
func _body(hip: Vector3, pitch: float, roll: float, spine: Array, head: float) -> void:
	var r := Quaternion(Vector3.RIGHT, deg_to_rad(pitch)) * Quaternion(Vector3.BACK, deg_to_rad(roll))
	skel.set_bone_global_pose(b.pelvis, Transform3D(Basis(r * rest[b.pelvis]), hip))
	for i in 3:
		IKMath.rotate_global(skel, b["spine_0%d" % (i + 1)], Quaternion(Vector3.RIGHT, deg_to_rad(spine[i])))
	IKMath.rotate_global(skel, b.neck_01, Quaternion(Vector3.RIGHT, deg_to_rad(head * 0.5)))
	IKMath.rotate_global(skel, b.Head, Quaternion(Vector3.RIGHT, deg_to_rad(head * 0.5)))


## `dir`: para onde os dedos apontam; `palm`: para onde a palma olha.
func _hand(s: String, at: Vector3, dir: Vector3, palm: Vector3, elbow: Vector3, curl: float) -> void:
	var side := 1.0 if s == "l" else -1.0
	var d := dir.normalized()
	var up := (-palm - d * (-palm).dot(d)).normalized()
	var x := d * side
	var turn := Basis(x, up, x.cross(up)).get_rotation_quaternion()
	IKMath.two_bone(skel, b["upperarm_" + s], b["lowerarm_" + s], b["hand_" + s], at, elbow, 1.0,
		(turn * rest[b["hand_" + s]]).normalized())
	var axis := turn * Vector3(0, 0, -side)
	for finger: String in ["index", "middle", "ring", "pinky"]:
		for i in 3:
			IKMath.rotate_global(skel, b["%s_0%d_%s" % [finger, i + 1, s]], Quaternion(axis, deg_to_rad(curl)))


## `toe`: graus de ponta do pé para cima.
func _foot(s: String, at: Vector3, toe: float, knee: Vector3) -> void:
	IKMath.two_bone(skel, b["thigh_" + s], b["calf_" + s], b["foot_" + s], at, knee, 1.0,
		(Quaternion(Vector3.RIGHT, deg_to_rad(-toe)) * rest[b["foot_" + s]]).normalized())
