class_name ActorAnimator
extends Node
## Monta a AnimationTree por código e oferece uma API curta: velocidade de
## locomoção, estado base e ações de clipe único com transição.

signal action_finished(clip: StringName)

const BASE_LIB := "res://assets/animations/base.res"
## Clipes a mais: danças, poses, parkour e corrida do projeto.
const EXTRA_LIBS := ["res://assets/animations/parkour.res", "res://assets/animations/emotes.res",
	"res://assets/animations/movimento.res"]

## Avanço por ciclo de passada (m): velocidade natural x duração, medidas nos clipes.
const STRIDE_WALK := 1.42
const STRIDE_JOG := 3.6
const STRIDE_SPRINT := 4.7
const STRIDE_CROUCH := 1.42
const SPEED_WALK := 1.5
const SPEED_JOG := 5.4
const SPEED_SPRINT := 9.0

var tree: AnimationTree
var _player: AnimationPlayer
var _graph: AnimationNodeBlendTree
var _slot := 0                       # ação A ou B, alternadas para cruzar uma na outra
var _action: StringName = &""
var _action_left := 0.0
var _action_loop := false
var _state := ""


func setup(skeleton: Skeleton3D) -> void:
	var host := skeleton.get_parent()
	_player = AnimationPlayer.new()
	_player.name = "Anim"
	host.add_child(_player)
	_player.root_node = NodePath("..")
	var lib: AnimationLibrary = (load(BASE_LIB) as AnimationLibrary).duplicate()
	for path: String in EXTRA_LIBS:
		if not ResourceLoader.exists(path):
			continue
		var extra: AnimationLibrary = load(path)
		for clip: StringName in extra.get_animation_list():
			if not lib.has_animation(clip):
				lib.add_animation(clip, extra.get_animation(clip))
	_player.add_animation_library("", lib)
	tree = AnimationTree.new()
	tree.name = "Tree"
	host.add_child(tree)
	tree.anim_player = NodePath("../Anim")
	tree.root_node = NodePath("..")
	# A raiz animada não desloca o corpo: quem move é a física ou o parkour.
	tree.root_motion_track = NodePath("Skeleton3D:root")
	_build_graph()
	tree.tree_root = _graph
	tree.active = true
	set_state("stand", 0.0)


func _build_graph() -> void:
	_graph = AnimationNodeBlendTree.new()
	# Passada: caminhada, trote e corrida em fase, com a cadência ditada pela velocidade.
	var space := AnimationNodeBlendSpace1D.new()
	space.min_space = 0.0
	space.max_space = SPEED_SPRINT
	space.sync_mode = AnimationNodeBlendSpace1D.SYNC_MODE_CYCLIC_CONSTANT
	space.set("cyclic_length", 1.0)
	space.add_blend_point(_clip("Walk_Loop"), SPEED_WALK, -1, &"Walk_Loop")
	space.add_blend_point(_clip("Trote_Loop"), SPEED_JOG, -1, &"Trote_Loop")
	space.add_blend_point(_clip("Corrida_Loop"), SPEED_SPRINT, -1, &"Corrida_Loop")
	_graph.add_node("gait", space)
	_graph.add_node("gait_rate", AnimationNodeTimeScale.new())
	_graph.connect_node("gait_rate", 0, "gait")
	_graph.add_node("idle", _clip("Parado_Loop"))
	_blend2("stand", "idle", "gait_rate")

	_graph.add_node("crouch_idle", _clip("Crouch_Idle_Loop"))
	_graph.add_node("crouch_walk", _clip("Crouch_Fwd_Loop"))
	_graph.add_node("crouch_rate", AnimationNodeTimeScale.new())
	_graph.connect_node("crouch_rate", 0, "crouch_walk")
	_blend2("crouch", "crouch_idle", "crouch_rate")

	_graph.add_node("air_calm", _clip("Jump_Loop"))
	_graph.add_node("air_tuck", _clip("NinjaJump_Idle_Loop"))
	_blend2("air", "air_calm", "air_tuck")

	for s: String in ["a", "b"]:
		_graph.add_node("clip_" + s, _clip("Parado_Loop"))
		_graph.add_node("act_" + s, AnimationNodeTimeScale.new())
		_graph.connect_node("act_" + s, 0, "clip_" + s)

	var base := AnimationNodeTransition.new()
	for input: String in ["stand", "crouch", "air", "act_a", "act_b"]:
		base.add_input(input)
	for i in base.get_input_count():
		# Locomoção continua de onde estava; ação sempre começa do zero.
		base.set_input_reset(i, i >= 3)
	_graph.add_node("base", base)
	for i in 5:
		_graph.connect_node("base", i, ["stand", "crouch", "air", "act_a", "act_b"][i])

	# Gestos só de tronco e braços por cima da locomoção.
	var shot := AnimationNodeOneShot.new()
	shot.filter_enabled = true
	shot.fadein_time = 0.15
	shot.fadeout_time = 0.25
	for bone: String in ["spine_02", "spine_03", "neck_01", "Head", "clavicle", "upperarm", "lowerarm", "hand",
			"index_01", "index_02", "index_03", "middle_01", "middle_02", "middle_03", "ring_01", "ring_02", "ring_03",
			"pinky_01", "pinky_02", "pinky_03", "thumb_01", "thumb_02", "thumb_03"]:
		for side: String in ([""] if bone in ["spine_02", "spine_03", "neck_01", "Head"] else ["_l", "_r"]):
			shot.set_filter_path(NodePath("Skeleton3D:" + bone + side), true)
	_graph.add_node("upper_clip", _clip("Parado_Loop"))
	_graph.add_node("upper", shot)
	_graph.connect_node("upper", 0, "base")
	_graph.connect_node("upper", 1, "upper_clip")
	_graph.connect_node("output", 0, "upper")


func _clip(anim: StringName) -> AnimationNodeAnimation:
	var n := AnimationNodeAnimation.new()
	n.animation = anim
	return n


func _blend2(node_name: String, a: String, b: String) -> void:
	_graph.add_node(node_name, AnimationNodeBlend2.new())
	_graph.connect_node(node_name, 0, a)
	_graph.connect_node(node_name, 1, b)


# --- API ----------------------------------------------------------------------

func has_clip(clip: StringName) -> bool:
	return _player.has_animation(clip)


func clip_length(clip: StringName) -> float:
	return _player.get_animation(clip).length if has_clip(clip) else 0.0


## "stand", "crouch" ou "air".
func set_state(state: String, fade := 0.18) -> void:
	if _state == state:
		return
	_state = state
	_action = &""
	_request(state, fade)


## Toca um clipe inteiro por cima da locomoção. Clipe em loop fica até trocar de estado.
func play_action(clip: StringName, fade := 0.12, speed := 1.0, from := 0.0) -> bool:
	if not has_clip(clip):
		return false
	_slot = 1 - _slot
	var s := "a" if _slot == 0 else "b"
	var node := _graph.get_node("clip_" + s) as AnimationNodeAnimation
	node.animation = clip
	var anim := _player.get_animation(clip)
	_action_loop = anim.loop_mode != Animation.LOOP_NONE
	node.use_custom_timeline = from > 0.0 and not _action_loop
	if node.use_custom_timeline:
		node.stretch_time_scale = false
		node.start_offset = from
		node.timeline_length = anim.length - from
	tree.set("parameters/act_%s/scale" % s, speed)
	_action = clip
	_state = ""
	_action_left = (anim.length - from) / maxf(speed, 0.01)
	_request("act_" + s, fade)
	return true


func set_action_speed(speed: float) -> void:
	tree.set("parameters/act_%s/scale" % ("a" if _slot == 0 else "b"), speed)


func current_action() -> StringName:
	return _action


## Gesto de meio corpo (aceno andando).
func play_upper(clip: StringName) -> bool:
	if not has_clip(clip):
		return false
	(_graph.get_node("upper_clip") as AnimationNodeAnimation).animation = clip
	tree.set("parameters/upper/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	return true


func stop_upper() -> void:
	tree.set("parameters/upper/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


## Ajusta passada e cadência à velocidade real no chão (m/s). Negativa anda de costas.
func set_ground_speed(speed: float, crouched := false) -> void:
	var s := absf(speed)
	var dir := -1.0 if speed < 0.0 else 1.0
	if crouched:
		tree.set("parameters/crouch/blend_amount", clampf(s / 0.6, 0.0, 1.0))
		tree.set("parameters/crouch_rate/scale", dir * maxf(s, 0.3) / STRIDE_CROUCH * 2.0)
		return
	tree.set("parameters/stand/blend_amount", clampf(s / 0.9, 0.0, 1.0))
	tree.set("parameters/gait/blend_position", clampf(s, SPEED_WALK, SPEED_SPRINT))
	var stride := STRIDE_WALK
	if s > SPEED_JOG:
		stride = lerpf(STRIDE_JOG, STRIDE_SPRINT, inverse_lerp(SPEED_JOG, SPEED_SPRINT, minf(s, SPEED_SPRINT)))
	elif s > SPEED_WALK:
		stride = lerpf(STRIDE_WALK, STRIDE_JOG, inverse_lerp(SPEED_WALK, SPEED_JOG, s))
	tree.set("parameters/gait_rate/scale", dir * maxf(s, 0.4) / stride)


## 0 = salto normal, 1 = encolhido.
func set_air_tuck(amount: float) -> void:
	tree.set("parameters/air/blend_amount", amount)


func tick(delta: float) -> void:
	if _action != &"" and not _action_loop:
		_action_left -= delta
		if _action_left <= 0.0:
			var done := _action
			_action = &""
			action_finished.emit(done)


func _request(input: String, fade: float) -> void:
	(_graph.get_node("base") as AnimationNodeTransition).xfade_time = fade
	tree.set("parameters/base/transition_request", input)
