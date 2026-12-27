class_name Human
extends Node3D
## Pessoa: pedestre, aluno, instrutor, motorista ou piloto. Frente = -Z, origem
## no chão. Um desenho por pessoa; longe usa a malha leve e anima menos vezes.

const SKELETON := "res://assets/people/esqueleto.res"
const CLIPS := "res://assets/people/animacoes.res"
const NEAR := 13.0                  ## Troca para a malha cheia (m).
const BASE_SCALE := 0.965           ## O corpo original tem 1,80 m.
const AGE_SCALE := {"adulto": 1.0, "idoso": 0.96, "crianca": 0.72}
## Animação do contrato -> clipe.
const ANIMS := {
	&"idle": &"Parado_Loop", &"walk": &"Walk_Loop", &"run": &"Trote_Loop", &"talk": &"Idle_Talking_Loop",
	&"sit_drive": &"Driving_Loop", &"ride": &"Sitting_Idle_Loop", &"phone": &"Idle_TalkingPhone_Loop", &"arms_folded": &"Idle_FoldArms_Loop",
	&"sit_ground": &"Pose_Sentado", &"wave": &"Gesto_Aceno", &"stop_sign": &"Gesto_Aqui_Nao", &"startle": &"Reacao_Susto",
	&"stumble": &"Tropeco", &"get_up_back": &"Levantar_Costas", &"get_up_front": &"Levantar_Frente",
	&"brace": &"NinjaJump_Idle_Loop", &"flail": &"Swim_Idle_Loop",
}
## Metros por ciclo de passada, medidos nos clipes.
const STRIDE_WALK := 1.42
const STRIDE_RUN := 3.6

var look := {}
var age := "adulto"
var anim := &""
var skeleton: Skeleton3D
var player: AnimationPlayer
var pose: HumanPose
var body: MeshInstance3D
## Quem controla a pose por fora (ragdoll) desliga a economia de quadros.
var full_rate := false

var _near := false
var _wait := 0.0
var _every := 0.0
var _seen: VisibleOnScreenNotifier3D
var _scale := 1.0

static var _lib: AnimationLibrary
static var _headless := DisplayServer.get_name() == "headless"


static func create(with_look: Dictionary) -> Human:
	var h := Human.new()
	h._build()
	h.set_look(with_look)
	h.play(&"idle")
	return h


## Alunos, NPCs e telas de criação usam as mesmas opções (ver HumanLook).
static func random_look(rng: RandomNumberGenerator, with_age := "adulto") -> Dictionary:
	return HumanLook.random(rng, with_age)


func _build() -> void:
	var rig: Node3D = (load(SKELETON) as PackedScene).instantiate()
	add_child(rig)
	skeleton = rig.get_node("Skeleton3D")
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	body = MeshInstance3D.new()
	body.name = "Corpo"
	body.skin = PersonMesh.skin()
	skeleton.add_child(body)
	body.skeleton = NodePath("..")
	body.custom_aabb = AABB(Vector3(-0.9, -0.2, -0.9), Vector3(1.8, 2.4, 1.8))
	pose = HumanPose.new()
	pose.name = "Pose"
	pose.human = self
	skeleton.add_child(pose)
	player = AnimationPlayer.new()
	player.name = "Anim"
	add_child(player)
	player.root_node = NodePath("../Rig")
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if _lib == null:
		_lib = load(CLIPS)
	player.add_animation_library("", _lib)
	player.playback_default_blend_time = 0.22
	_seen = VisibleOnScreenNotifier3D.new()
	_seen.aabb = AABB(Vector3(-1, -0.2, -1), Vector3(2, 2.4, 2))
	add_child(_seen)


func set_look(l: Dictionary) -> void:
	look = HumanLook.full(l)
	age = look.age
	_scale = BASE_SCALE * float(AGE_SCALE.get(age, 1.0)) * clampf(float(look.height), 0.88, 1.12)
	skeleton.get_parent().scale = Vector3.ONE * _scale
	# Criança tem a cabeça grande em relação ao corpo.
	skeleton.set_bone_pose_scale(skeleton.find_bone("Head"), Vector3.ONE * (1.24 if age == "crianca" else 1.0))
	pose.stoop = 0.22 if age == "idoso" else 0.0
	_dress()
	body.set_instance_shader_parameter(&"c_pele", _color("skin"))
	body.set_instance_shader_parameter(&"c_cabelo", _color("hair_color"))
	body.set_instance_shader_parameter(&"c_cima", _color("top_color"))
	body.set_instance_shader_parameter(&"c_baixo", _color("bottom_color"))
	body.set_instance_shader_parameter(&"c_pes", _color("shoes_color"))
	body.set_instance_shader_parameter(&"c_chapeu", _color("hat_color"))
	body.set_instance_shader_parameter(&"porte", (clampf(float(look.build), 0.88, 1.18) - 1.0) * 0.11)


func _color(key: String) -> Color:
	return Color.from_string(String(look[key]), Color.from_string(HumanLook.DEFAULT[key], Color.WHITE))


func _dress() -> void:
	body.mesh = PersonMesh.build(HumanLook.meshes(look), _near)


func set_helmet(on: bool) -> void:
	if bool(look.helmet) != on:
		look.helmet = on
		_dress()


## Primeira pessoa: some com o corpo inteiro ou só deixa a sombra.
func shadow_only(on: bool) -> void:
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


# --- Animação ---------------------------------------------------------------------

## idle | walk | run | sit_drive | ride | talk (e os extras de ANIMS).
func play(what: StringName, speed := 1.0, blend := -1.0) -> void:
	player.speed_scale = speed
	if anim == what:
		return
	anim = what
	player.play(ANIMS.get(what, &"Parado_Loop"), blend)
	if what in [&"idle", &"talk", &"phone", &"arms_folded"] and is_inside_tree():
		player.seek(randf() * player.current_animation_length)


func clip_length(what: StringName) -> float:
	return _lib.get_animation(ANIMS[what]).length


## Passada certa para a velocidade no chão (m/s): o pé não escorrega.
func walk_at(v: float) -> void:
	if v < 0.12:
		if anim in [&"walk", &"run", &""]:
			play(&"idle")
	elif v < 2.3 * _scale:
		play(&"walk", v / _scale / STRIDE_WALK * _lib.get_animation(&"Walk_Loop").length)
	else:
		play(&"run", v / _scale / STRIDE_RUN * _lib.get_animation(&"Trote_Loop").length)


func height() -> float:
	return 1.80 * _scale


func _process(delta: float) -> void:
	_wait += delta
	if _wait < _every and not full_rate:
		return
	var cam := get_viewport().get_camera_3d()
	var dist := cam.global_position.distance_to(global_position) if cam else 99.0
	var near := dist < NEAR or full_rate and dist < NEAR * 2.0
	if near != _near:
		_near = near
		_dress()
	# Longe anima menos vezes; fora de vista, nada. No servidor de testes também não.
	_every = 0.0 if near else (0.03 if dist < 28.0 else (0.06 if dist < 55.0 else 0.12))
	if full_rate or (not _headless and _seen.is_on_screen()):
		tick(_wait)
	elif player.is_playing():
		player.advance(0.0 if _wait > 1.0 else _wait) if anim in [&"get_up_back", &"get_up_front"] else null
	_wait = 0.0


## Avança animação e ajustes já. O ragdoll chama para ter a pose do instante.
func tick(dt: float) -> void:
	player.advance(dt)
	pose.active = _near or full_rate or pose.stoop > 0.0 or not pose.grips.is_empty()
	skeleton.advance(dt)


# --- Sentado -----------------------------------------------------------------------

## Senta a pessoa com o quadril em `seat` (no espaço de `parent`, assento do meta do
## veículo). `grips` prende mãos e pés (espaço de `parent`): hand_l/r, foot_l/r.
func sit_at(parent: Node3D, seat: Vector3, riding := false, grips := {}, lean := 0.0) -> void:
	if get_parent() != parent:
		if get_parent():
			get_parent().remove_child(self)
		parent.add_child(self)
	play(&"ride" if riding else &"sit_drive", 1.0, 0.0)
	player.advance(0.0)
	var hip := skeleton.get_bone_global_pose(skeleton.find_bone("pelvis")).origin * _scale
	# O esqueleto olha para +Z dentro do Rig girado: troca o sinal de x e z.
	transform = Transform3D(Basis.IDENTITY, seat - Vector3(-hip.x, hip.y - 0.09, -hip.z))
	pose.lean = lean
	pose.grips = {}
	for k: String in grips:
		pose.grips[k] = transform.affine_inverse() * (grips[k] as Vector3)
