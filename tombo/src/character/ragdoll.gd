class_name Ragdoll
extends Node3D
## Ragdoll ativo: 16 corpos ligados por juntas 6DOF com limites humanos e um
## motor por junta que puxa para a pose animada. A força desses "músculos"
## (`tone`) vai de desmaiado a encolhido de propósito.

const STIFFNESS := 2.2       # torque por radiano, em múltiplos do torque máximo da junta
const DAMPING := 0.16
const QUIET_SPEED := 0.4

static var _active_list: Array[Ragdoll] = []

var actor: Actor
var bones: Array[RagdollBone] = []
var joints: Array[Generic6DOFJoint3D] = []   # joints[i] liga bones[i + 1] ao pai
var modifier: RagdollModifier
var reflex: RagdollReflex
var by_name := {}            # nome do osso -> RagdollBone
var active := false
var time := 0.0
var quiet_time := 0.0
## Rotações alvo (corpo B em relação ao A), escritas pelo modificador a cada quadro.
var targets: Array[Quaternion] = []

var _min_time := 0.8
var _knock := 0.0            # 0 consciente .. 1 apagado
var _air := 0.0
var _frozen := false
var _hit_cooldown := 0.0
var _built_scale := 0.0


func setup(a: Actor) -> void:
	actor = a
	top_level = true
	modifier = RagdollModifier.new()
	modifier.name = "RagdollModifier"
	modifier.ragdoll = self
	modifier.active = false
	actor.skeleton.add_child(modifier)
	reflex = RagdollReflex.new(self)


func _exit_tree() -> void:
	_active_list.erase(self)


## Sentar troca o ator de pai, e o motor refaz as juntas com os ossos onde
## estiverem. Fora da pose de montagem as âncoras saem erradas e a queda seguinte
## explode: os ossos voltam à montagem antes de as juntas entrarem.
func _enter_tree() -> void:
	for b in bones:
		b.transform = b.bind


# --- Montagem -------------------------------------------------------------------

func _build() -> void:
	for child: Node in get_children():
		child.free()
	bones.clear()
	joints.clear()
	targets.clear()
	global_transform = Transform3D.IDENTITY
	var skel := actor.skeleton
	var s := skel.global_basis.get_scale().x
	_built_scale = s
	by_name.clear()
	for part: Dictionary in RagdollProfile.parts():
		var idx := skel.find_bone(part.bone)
		var rest := skel.get_bone_global_rest(idx)
		var body := RagdollBone.new()
		body.name = part.bone
		body.part = part
		body.bone_idx = idx
		body.region = StringName(part.region)
		body.ragdoll = self
		body.mass = part.mass
		body.freeze = true
		body.collision_layer = 0
		body.collision_mask = 0
		_add_shape(body, part, skel, rest, s)
		add_child(body)
		body.global_transform = Transform3D(rest.basis.orthonormalized(), rest.origin * s)
		body.bind = body.transform
		bones.append(body)
		by_name[part.bone] = body
		if part.parent != "":
			_add_joint(by_name[part.parent], body, part, skel, rest, s)
	_ignore_neighbors()
	reflex.bind()
	modifier.bind()


func _add_shape(body: RagdollBone, part: Dictionary, skel: Skeleton3D, rest: Transform3D, s: float) -> void:
	var spec: Array = part.shape
	var cs := CollisionShape3D.new()
	var xf := Transform3D()   # no espaço de descanso do esqueleto
	match spec[0]:
		"capsule_x", "capsule_y":
			var cap := CapsuleShape3D.new()
			cap.radius = spec[2] * s
			cap.height = spec[3] * s
			cs.shape = cap
			xf.origin = spec[1]
			if spec[0] == "capsule_x":
				xf.basis = Basis(Vector3.BACK, PI * 0.5)
		"limb":
			var end := skel.get_bone_global_rest(skel.find_bone(spec[1])).origin
			var cap := CapsuleShape3D.new()
			cap.radius = spec[2] * s
			cap.height = (rest.origin.distance_to(end) + spec[2] * 0.8) * s
			cs.shape = cap
			xf = Transform3D(_align_y(end - rest.origin), (rest.origin + end) * 0.5)
		"tip":
			var cap := CapsuleShape3D.new()
			cap.radius = spec[2] * s
			cap.height = spec[1] * s
			cs.shape = cap
			var dir := rest.basis.y.normalized()
			xf = Transform3D(_align_y(dir), rest.origin + dir * spec[1] * 0.5)
		"box":
			var box := BoxShape3D.new()
			box.size = spec[2] * s
			cs.shape = box
			xf.origin = spec[1] + Vector3(rest.origin.x, 0, 0)
	var ortho := Transform3D(rest.basis.orthonormalized(), rest.origin)
	cs.transform = ortho.affine_inverse() * xf
	cs.transform.origin *= s
	body.add_child(cs)


func _add_joint(a: RagdollBone, b: RagdollBone, part: Dictionary, skel: Skeleton3D, rest: Transform3D, s: float) -> void:
	var j := Generic6DOFJoint3D.new()
	j.name = "J_" + b.name
	add_child(j)
	var dir := rest.basis.y
	if part.shape[0] == "limb":
		dir = skel.get_bone_global_rest(skel.find_bone(part.shape[1])).origin - rest.origin
	j.global_transform = Transform3D(RagdollProfile.joint_basis(part, dir).orthonormalized(), rest.origin * s)
	var torque: float = part.torque
	for axis: String in ["x", "y", "z"]:
		var lim: Array = part[axis]
		# A 6DOF mede o ângulo de A em relação a B: sinal contrário ao do perfil
		# (calibrado em tests/test_character.gd, t_joint_limits_hold).
		j.call("set_flag_" + axis, Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
		j.call("set_param_" + axis, Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, deg_to_rad(-lim[1]))
		j.call("set_param_" + axis, Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, deg_to_rad(-lim[0]))
		j.call("set_flag_" + axis, Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_SPRING, true)
		j.call("set_param_" + axis, Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_STIFFNESS, torque * STIFFNESS)
		j.call("set_param_" + axis, Generic6DOFJoint3D.PARAM_ANGULAR_SPRING_DAMPING, torque * DAMPING)
		j.call("set_param_" + axis, Generic6DOFJoint3D.PARAM_ANGULAR_DRIVE_TORQUE_LIMIT, 0.0)
	j.node_a = j.get_path_to(a)
	j.node_b = j.get_path_to(b)
	joints.append(j)
	targets.append(Quaternion.IDENTITY)


## Peças que se encostam na pose normal não colidem entre si.
func _ignore_neighbors() -> void:
	var pairs := [["pelvis", "spine_03"], ["thigh_l", "thigh_r"], ["Head", "upperarm_l"], ["Head", "upperarm_r"],
		["spine_01", "thigh_l"], ["spine_01", "thigh_r"], ["spine_01", "upperarm_l"], ["spine_01", "upperarm_r"],
		["spine_01", "Head"], ["pelvis", "calf_l"], ["pelvis", "calf_r"], ["spine_03", "lowerarm_l"], ["spine_03", "lowerarm_r"]]
	for p: Array in pairs:
		(by_name[p[0]] as RagdollBone).add_collision_exception_with(by_name[p[1]])


static func _align_y(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))


# --- Ligar e desligar -------------------------------------------------------------

## `stumble`: estava em pé e tenta se equilibrar antes de cair.
func activate(v: Vector3, dv: Vector3, at: Vector3, min_time: float, stumble := false) -> void:
	var s := actor.skeleton.global_basis.get_scale().x
	if bones.is_empty() or not is_equal_approx(s, _built_scale):
		_build()
	_make_room()
	active = true
	_frozen = false
	time = 0.0
	quiet_time = 0.0
	_air = 0.0
	_min_time = min_time
	_knock = 0.0
	for b in bones:
		b.global_transform = modifier.bone_world(b.bone_idx)
		b.freeze = false
		b.sleeping = false
		b.collision_layer = Layers.RAGDOLL
		b.collision_mask = Layers.MASK_RAGDOLL
		b.linear_velocity = v + modifier.bone_velocity(b.bone_idx)
		b.angular_velocity = Vector3.ZERO
		b.wake(b.linear_velocity)
		b.reset_physics_interpolation()
	modifier.start_following()
	push(dv, at)
	reflex.start(v * 0.35 + dv if stumble else Vector3.ZERO)
	_active_list.append(self)


## `blend` > 0: a pose física cede à animação nesse tempo, em vez de sumir na hora.
func deactivate(blend := 0.0) -> void:
	active = false
	if blend > 0.0:
		modifier.blend_out(blend)
	else:
		modifier.active = false
	_active_list.erase(self)
	for b in bones:
		b.freeze = true
		b.collision_layer = 0
		b.collision_mask = 0


## Gira o corpo inteiro em torno do quadril, como peça única (rad/s).
func spin(w: Vector3) -> void:
	for b in bones:
		b.linear_velocity += w.cross(b.global_position - bones[0].global_position)
		b.angular_velocity += w


## Empurra: parte no corpo todo, parte concentrada perto do ponto do golpe (gira).
func push(dv: Vector3, at := Vector3.INF) -> void:
	if dv == Vector3.ZERO or not active:
		return
	_frozen_off()
	for b in bones:
		var w := 1.0
		if at.is_finite():
			w = lerpf(0.55, 1.75, clampf(1.0 - b.global_position.distance_to(at) / 0.9, 0.0, 1.0))
		b.linear_velocity += dv * w
		b.sleeping = false
		b.wake(b.linear_velocity)
	quiet_time = 0.0


## Apaga (1) ou acorda (0) a pessoa. Nocaute e primeiros socorros usam.
func knock_out(amount: float) -> void:
	_knock = maxf(_knock, amount)


func wake_up(amount: float) -> void:
	_knock = maxf(_knock - amount, 0.0)


func is_out() -> bool:
	return _knock > 0.35


## Recomeça a contar o tempo mínimo no chão.
func hold(min_time: float) -> void:
	time = 0.0
	_min_time = min_time


## Congela na pose atual (cenas do Sandbox).
func set_frozen(on: bool) -> void:
	_frozen = on
	for b in bones:
		b.freeze = on


func _frozen_off() -> void:
	if _frozen:
		set_frozen(false)


func is_frozen() -> bool:
	return _frozen


## Passou do limite de ragdolls simultâneos: os mais antigos e parados congelam.
func _make_room() -> void:
	var limit := Quality.ragdoll_limit()
	var extra := _active_list.size() - limit + 1
	for still: bool in [true, false]:
		for r: Ragdoll in _active_list.duplicate():
			if extra <= 0:
				return
			# Quem ainda se equilibra não vira estátua: em 3 s está em pé ou no chão.
			if r.actor.is_player or r._frozen or r.actor.carried_by or r.reflex.is_balancing() or (still and r.quiet_time < 0.3):
				continue
			r.set_frozen(true)
			extra -= 1


# --- Simulação ----------------------------------------------------------------------

func step(delta: float) -> void:
	time += delta
	_hit_cooldown -= delta
	_knock = 1.0 if actor.dead else maxf(_knock - delta * 0.45, 0.0)
	var speed := average_velocity().length()
	var grounded := is_touching()
	_air = 0.0 if grounded else _air + delta
	quiet_time = quiet_time + delta if speed < QUIET_SPEED else 0.0
	# O nó do Actor acompanha o corpo: câmera, sensores e culling seguem juntos.
	var c := bones[0].global_position
	actor.global_position = c - Vector3.UP * 0.9
	actor.velocity = Vector3.ZERO
	if _frozen:
		return
	if reflex.step(delta, speed, grounded, _knock):
		actor.recovery.stand()
		return
	if actor.intent.move.length() > 0.2 and not grounded and speed < 25.0:
		for b in bones:
			b.apply_central_force(actor.intent.move * b.mass * 3.0)
	if can_recover():
		var wants := actor.intent.move.length() > 0.5 or actor.intent.wants_jump()
		if (actor.is_player and wants) or (not actor.is_player and quiet_time > 2.5):
			actor.recover()


## Força da junta `i`, em fração do músculo.
func set_muscle(i: int, k: float) -> void:
	var limit: float = bones[i + 1].part.torque * k
	joints[i].set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_DRIVE_TORQUE_LIMIT, limit)
	joints[i].set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_DRIVE_TORQUE_LIMIT, limit)
	joints[i].set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_DRIVE_TORQUE_LIMIT, limit)


## Um osso levou um tranco de `dv` m/s.
func on_bone_hit(b: RagdollBone, dv: Vector3, at: Vector3, normal: Vector3, other: Object) -> void:
	var hard := dv.length()
	var along := absf(b.global_basis.y.dot(dv.normalized()))
	actor.damage.hit(b.region, hard, along)
	if b.region == &"cabeca":
		_knock = maxf(_knock, clampf((hard - 4.0) / 6.0, 0.0, 1.0))
	reflex.hurt(b.region, hard)
	if hard < 2.2 or (_hit_cooldown > 0.0 and hard < 7.0):
		return
	_hit_cooldown = 0.07
	if hard > 4.0:
		actor.express("tonto" if _knock > 0.5 else "dor", 2.5 if _knock > 0.5 else 1.4)
	var info := Impact.make(Impact.Kind.BODY, at, hard, hard * b.mass * 3.0, actor, other as Node3D)
	info.normal = normal
	info.material = &"flesh"
	info.tag = b.region
	Events.impact.emit(info)
	if other is Prop:
		(other as Prop).take_hit(0.5 * 20.0 * hard * hard, at, -dv.normalized())


# --- Consultas ----------------------------------------------------------------------

## Lugar e orientação de um osso com o descanso descontado: X = esquerda, Y = cima, Z = frente.
func frame(bone: String) -> Transform3D:
	var b: RagdollBone = by_name[bone]
	return Transform3D(b.global_basis * b.bind.basis.inverse(), b.global_position)


## Para onde o quadril aponta, no plano.
func facing() -> Vector3:
	var f := frame("pelvis").basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.2 else actor.forward()


func scale_factor() -> float:
	return _built_scale


func center() -> Vector3:
	return bones[0].global_position if not bones.is_empty() else actor.global_position


func center_interpolated() -> Vector3:
	return bones[2].get_global_transform_interpolated().origin if bones.size() > 2 else actor.global_position


func average_velocity() -> Vector3:
	if bones.is_empty():
		return Vector3.ZERO
	return (bones[0].linear_velocity * 2.0 + bones[2].linear_velocity * 2.0 + bones[3].linear_velocity) / 5.0


func is_touching() -> bool:
	for b in bones:
		if b.touching or b.sleeping:
			return true
	return false


func is_quiet() -> bool:
	return _frozen or quiet_time > 0.6


func can_recover() -> bool:
	return active and not actor.dead and not _frozen and actor.carried_by == null and not reflex.is_balancing() and time > _min_time and _knock < 0.35 and is_touching() \
		and average_velocity().length() < 1.6


func serialize() -> Array:
	var out := []
	for b in bones:
		var q := b.global_basis.get_rotation_quaternion()
		var p := b.global_position
		out.append([p.x, p.y, p.z, q.x, q.y, q.z, q.w])
	return [_frozen, out]


func apply_state(state: Array) -> void:
	var list: Array = state[1]
	for i in mini(list.size(), bones.size()):
		var d: Array = list[i]
		bones[i].global_transform = Transform3D(Basis(Quaternion(d[3], d[4], d[5], d[6]).normalized()), Vector3(d[0], d[1], d[2]))
		bones[i].linear_velocity = Vector3.ZERO
		bones[i].wake(Vector3.ZERO)
		bones[i].reset_physics_interpolation()
	set_frozen(bool(state[0]))
