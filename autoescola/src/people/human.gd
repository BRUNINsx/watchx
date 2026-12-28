class_name Human
extends Node3D
## Uma pessoa: NPC, instrutor, motorista ou piloto. Origem no chão, frente = -Z.
## `play` troca o movimento com transição; `sit_drive` e `ride` a põem num veículo.

const DRESSED := 16.0               ## Até aqui a malha detalhada.
const HIDDEN := 130.0
const BLEND := 0.22
const HAND_CENTER := Vector3(0, -0.075, 0)

var look: Dictionary = {}
var anim := &"idle"
var skeleton: Skeleton3D
var body := MeshInstance3D.new()
var gaze := 0.0                     ## Vira a cabeça (rad, + = esquerda).
var live := false                   ## true = atualiza todo quadro, mesmo longe.
var motion := PersonMotion.new()

var _phase := 0.0
var _speed := 0.0
var _clock := 0.0
var _mix := 1.0
var _was: Array[Quaternion] = []
var _was_hip := Vector3.ZERO
var _now: Array[Quaternion] = []
var _now_hip := Vector3.ZERO
var _owed := 0.0
var _slot := 0
var _fine := true
var _grips: Array = []              ## [primeiro osso do membro, nó, ponto no nó]
var _wheel: Node3D
static var _count := 0
## Dirigindo, a malha nova é desenhada fora do quadro e chega instantes depois. Na
## carga, na garagem e nos testes de peça ela sai na hora.
static var patient := false


static func create(with: Dictionary = {}, fine := true) -> Human:
	var h := Human.new()
	h._fine = fine
	h.skeleton = PersonFrame.skeleton()
	h.add_child(h.skeleton)
	h.skeleton.add_child(h.body)
	h.body.skin = PersonFrame.skin()
	h.body.skeleton = NodePath("..")
	h.body.custom_aabb = AABB(Vector3(-1, -0.3, -1), Vector3(2, 2.4, 2))
	_count += 1
	h._slot = _count
	h._phase = fmod(_count * 1.7, TAU)
	h._clock = _count * 0.37
	h._was.resize(PersonFrame.COUNT)
	h._now.resize(PersonFrame.COUNT)
	h.set_look(with)
	h.refresh(1.0)
	return h


static func random_look(rng: RandomNumberGenerator, age := "") -> Dictionary:
	return PersonLook.pick(rng, age)


func set_look(with: Dictionary) -> void:
	look = PersonLook.BASE.duplicate()
	look.merge(with, true)
	motion.old = look.age == "idoso"
	skeleton.scale = Vector3.ONE * float(look.tall)
	skeleton.set_bone_pose_scale(PersonFrame.HEAD, Vector3.ONE * float(look.head))
	for k: Array in [[&"tone_skin", "skin"], [&"tone_hair", "hair_color"], [&"tone_top", "top_color"], [&"tone_legs", "legs_color"], [&"tone_feet", "feet_color"]]:
		body.set_instance_shader_parameter(k[0], Color(String(look[k[1]])))
	_dress()


func set_helmet(on: bool) -> void:
	look.helmet = on
	_dress()


func _dress() -> void:
	var ready: ArrayMesh = PersonShape.mesh_soon(look, _fine, _dress) if patient else PersonShape.mesh(look, _fine)
	if ready:
		body.mesh = ready


## Pose parada: calcula uma vez e para de gastar (motoristas do trânsito).
func freeze_pose() -> void:
	refresh(1.0)
	set_process(false)


## Malha detalhada ou leve, para quem controla o nível de fora.
func set_fine(on: bool) -> void:
	if on != _fine:
		_fine = on
		_dress()


func height() -> float:
	return PersonFrame.TALL * float(look.tall)


func play(what: StringName) -> void:
	if what == anim:
		return
	_was.assign(_now)
	_was_hip = _now_hip
	_mix = 0.0
	anim = what
	if what in [&"wave", &"stagger", &"startle"]:
		_clock = 0.0


## Parado, andando ou correndo conforme a velocidade (m/s).
func walk_at(v: float) -> void:
	_speed = v / float(look.tall)
	if v < 0.08:
		if anim in [&"walk", &"run"]:
			play(&"idle")
	else:
		play(&"run" if _speed > (2.5 if anim == &"run" else 2.8) else &"walk")


func _process(dt: float) -> void:
	_owed += dt
	if not is_visible_in_tree():
		return
	var every := 1
	if not live:
		var cam := get_viewport().get_camera_3d()
		var away := cam.global_position.distance_to(global_position) if cam else 30.0
		body.visible = away < HIDDEN
		if (away < DRESSED) != _fine and absf(away - DRESSED) > 1.5:
			_fine = away < DRESSED
			_dress()
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if away < 38.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		every = 1 if away < 14.0 else (2 if away < 32.0 else (4 if away < 70.0 else 8))
		if not body.visible:
			return
	if (Engine.get_process_frames() + _slot) % every == 0:
		refresh(_owed)
		_owed = 0.0


## Calcula a pose e passa aos ossos.
func refresh(dt: float) -> void:
	_clock += dt
	if anim in [&"walk", &"run"]:
		_phase = fmod(_phase + _speed * dt / motion.stride(_speed) * TAU, TAU)
	motion.gaze = lerpf(motion.gaze, gaze, minf(dt * 5.0, 1.0)) if absf(motion.gaze - gaze) > 0.01 else gaze
	motion.shape(anim, _phase, _speed, _clock)
	_mix = minf(_mix + dt / BLEND, 1.0)
	var t := smoothstep(0.0, 1.0, _mix)
	_now_hip = _was_hip.lerp(motion.hip, t)
	for i in PersonFrame.COUNT:
		_now[i] = _was[i].slerp(motion.rot[i], t) if t < 1.0 else motion.rot[i]
		skeleton.set_bone_pose_rotation(i, _now[i])
	skeleton.set_bone_pose_position(0, _now_hip)
	for g: Array in _grips:
		_hold(g)


# --- Em veículos --------------------------------------------------------------------

## Leva a mão ou o pé até um ponto de um nó (volante, guidão, pedaleira).
func grip(limb: int, node: Node3D, at: Vector3) -> void:
	_grips.append([limb, node, at])


func release() -> void:
	_grips.clear()


func _hold(g: Array) -> void:
	var node: Node3D = g[1]
	if not is_instance_valid(node) or not node.is_inside_tree() or not is_inside_tree():
		return
	var limb: int = g[0]
	var arm := limb in [PersonFrame.ARM_L, PersonFrame.ARM_R]
	var target := skeleton.global_transform.affine_inverse() * (node.global_transform * (g[2] as Vector3))
	var base := skeleton.get_bone_global_pose(PersonFrame.PARENT[limb])
	var to := base.affine_inverse() * target - (PersonFrame.JOINT[limb] - PersonFrame.JOINT[PersonFrame.PARENT[limb]])
	var side := -1.0 if limb in [PersonFrame.ARM_L, PersonFrame.LEG_L] else 1.0
	var pair: Array[Quaternion]
	if arm:
		to -= to.normalized() * absf(HAND_CENTER.y)
		pair = PersonFrame.reach(to, PersonFrame.UPPER, PersonFrame.FORE, 1.0, Vector3(side * 0.55, -1.0, 0.25))
	else:
		pair = PersonFrame.reach(to, PersonFrame.THIGH, PersonFrame.SHIN, -1.0, Vector3(side * 0.18, 0.6, -1.0))
		skeleton.set_bone_pose_rotation(limb + 2, (base.basis.get_rotation_quaternion() * pair[0] * pair[1]).inverse())
	skeleton.set_bone_pose_rotation(limb, pair[0])
	skeleton.set_bone_pose_rotation(limb + 1, pair[1])


func _sit(visual: Node3D, seat: Vector3, what: StringName) -> void:
	if get_parent() != visual:
		if get_parent():
			get_parent().remove_child(self)
		visual.add_child(self)
	transform = Transform3D(Basis.IDENTITY, seat)
	release()
	play(what)
	_mix = 1.0
	_owed = 0.1


## Ao volante de um carro. `seat`: 0 motorista, 1 instrutor (este sem volante).
func drive(visual: Node3D, seat := 0) -> void:
	var m: Dictionary = visual.get("meta") if visual.get("meta") is Dictionary else {}
	var seats: Array = m.get("seats", [])
	var at := _vec(seats[seat]) if seat < seats.size() else Vector3(-0.36, 0.5, 0.2)
	_sit(visual, at, &"sit_drive")
	var wheel: Node3D = visual.call("part", &"wheel") if visual.has_method("part") else null
	if wheel and seat == 0:
		grip(PersonFrame.ARM_L, wheel, Vector3(-0.17, 0.04, 0.02))
		grip(PersonFrame.ARM_R, wheel, Vector3(0.17, 0.04, 0.02))
	for side: float in [-1.0, 1.0]:
		grip(PersonFrame.LEG_L if side < 0.0 else PersonFrame.LEG_R, visual, at + Vector3(0.10 * side, -0.30, -0.74))


## Piloto de moto ou ciclista: mãos no guidão, pés nas pedaleiras.
func ride(visual: Node3D, kind: StringName) -> void:
	var bike := kind == &"bike"
	var m: Dictionary = visual.get("meta") if visual.get("meta") is Dictionary else {}
	var seats: Array = m.get("seats", [])
	var seat := _vec(seats[0]) if seats.size() > 0 else (Vector3(0, 0.95, 0.27) if bike else Vector3(0, 0.79, 0.2))
	_sit(visual, seat, &"ride")
	var bar: Node3D = visual.call("part", &"fork") if visual.has_method("part") else null
	for side: float in [-1.0, 1.0]:
		var hand := Vector3(0.24 * side, 1.02, -0.26) if bike else _vec(m.get("grip", [0.34, seat.y + 0.22, seat.z - 0.60])) * Vector3(side, 1, 1)
		var foot := Vector3(0.12 * side, 0.30 + 0.12 * side, 0.02) if bike else _vec(m.get("peg", [0.19, 0.30, seat.z + 0.02])) * Vector3(side, 1, 1)
		var arm := PersonFrame.ARM_L if side < 0.0 else PersonFrame.ARM_R
		if bar:                      # acompanha o guidão quando ele gira
			grip(arm, bar, (bar.get_meta(&"rest", bar.transform) as Transform3D).affine_inverse() * hand)
		else:
			grip(arm, visual, hand)
		grip(PersonFrame.LEG_L if side < 0.0 else PersonFrame.LEG_R, visual, foot + Vector3(0, PersonFrame.SOLE, 0))


static func _vec(a: Variant) -> Vector3:
	return a if a is Vector3 else Vector3(a[0], a[1], a[2])
