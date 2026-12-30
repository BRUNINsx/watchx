class_name RagdollReflex
extends RefCounted
## O instinto do corpo mole: a cada passo decide o que uma pessoa faria (equilibrar,
## se debater, pôr as mãos na frente, proteger a cabeça, se contorcer de dor) e
## transforma isso em pose-alvo e força dos músculos. Quem move é sempre a física.

enum Act { LIMP, BALANCE, FLAIL, BRACE, GUARD, TUMBLE, HURT, TUCK, HANG }

const BRACE_TIME := 0.55       # antecedência com que as mãos procuram o chão (s)
const GUARD_SPEED := 10.0      # batida forte demais para aparar: protege a cabeça
const CLIPS := {
	Act.BALANCE: &"Parado_Loop", Act.FLAIL: &"Swim_Idle_Loop", Act.BRACE: &"Parado_Loop", Act.GUARD: &"NinjaJump_Idle_Loop",
	Act.TUMBLE: &"NinjaJump_Idle_Loop", Act.HURT: &"NinjaJump_Idle_Loop", Act.TUCK: &"NinjaJump_Idle_Loop", Act.LIMP: &"Parado_Loop",
	Act.HANG: &"Parado_Loop",
}
## Força por grupo: tronco, pescoço, braços, pernas (fração do músculo).
const TONES := {
	Act.LIMP: [0.0, 0.0, 0.0, 0.0], Act.BALANCE: [0.34, 0.45, 0.4, 0.75], Act.FLAIL: [0.22, 0.35, 0.45, 0.42],
	Act.BRACE: [0.32, 0.7, 0.75, 0.25], Act.GUARD: [0.4, 0.8, 0.7, 0.4], Act.TUMBLE: [0.14, 0.45, 0.4, 0.13],
	Act.HURT: [0.13, 0.3, 0.42, 0.1], Act.TUCK: [0.9, 0.9, 0.9, 0.9], Act.HANG: [0.4, 0.4, 0.3, 0.4],
}

var r: Ragdoll
var act: Act = Act.LIMP
var balance: RagdollBalance
var pain_region: StringName = &"coluna"
var pain_left := 0.0
var pain_worst := 0.0           # tranco mais forte deste tombo (m/s)

var _clock := 0.0
var _balancing := false
var _hands := {}               # lado -> ponto no mundo
var _tired := 0.0              # tempo no ar sem estar caindo (pendurado, carregado): cansa
var _curl := 0.0               # tronco para a frente (+) ou para trás (-), rad
var _nod := 0.0
var _group: PackedInt32Array
var _applied: PackedFloat32Array


func _init(ragdoll: Ragdoll) -> void:
	r = ragdoll
	balance = RagdollBalance.new(r)


func bind() -> void:
	_group.resize(r.joints.size())
	for i in r.joints.size():
		var region := String(r.bones[i + 1].region)
		_group[i] = 0 if region == "coluna" else (1 if region == "cabeca" else
			(2 if region.get_slice("_", 0) in ["bracos", "antebracos", "maos"] else 3))


## `dv` != ZERO: levou um empurrão em pé e vai tentar se equilibrar.
func start(dv: Vector3) -> void:
	_applied.resize(r.joints.size())
	_applied.fill(-1.0)
	pain_left = 0.0
	pain_worst = 0.0
	_clock = randf() * TAU
	_hands.clear()
	_tired = 0.0
	_curl = 0.0
	_nod = 0.0
	_balancing = dv != Vector3.ZERO
	if _balancing:
		balance.start(dv)


func is_balancing() -> bool:
	return _balancing


## Golpe forte no meio do equilíbrio derruba.
func trip() -> void:
	_balancing = false


func hurt(region: StringName, hard: float) -> void:
	if hard < 3.4:
		return
	pain_left = maxf(pain_left, clampf(hard * 0.38, 1.2, 4.0))
	if hard > pain_worst:
		pain_worst = hard
		pain_region = region


## Um passo de física. Devolve true se conseguiu ficar em pé.
func step(delta: float, speed: float, grounded: bool, knock: float) -> bool:
	_clock += delta
	if _balancing:
		match balance.step(delta) if knock < 0.4 else RagdollBalance.Result.LOST:
			RagdollBalance.Result.STANDING:
				_balancing = false
				return true
			RagdollBalance.Result.LOST:
				_balancing = false
	_hands.clear()
	act = _choose(delta, speed, grounded, knock)
	match act:
		Act.BALANCE:
			_reach_for_balance()
		Act.FLAIL:
			_windmill()
		Act.HURT:
			_writhe()
	if grounded and speed < 1.0 and act in [Act.HURT, Act.LIMP]:
		_topple()
	_drive(knock)
	return false


# --- O que fazer --------------------------------------------------------------------

func _choose(delta: float, speed: float, grounded: bool, knock: float) -> Act:
	if _balancing:
		return Act.BALANCE
	if r.actor.intent.crouch_held:
		_curl = 0.0
		_nod = 0.0
		return Act.TUCK
	if knock > 0.85:
		return Act.LIMP
	if r.actor.carried_by:
		_curl = 0.0
		_nod = 0.0
		return Act.HANG
	var chest: RagdollBone = r.by_name["spine_03"]
	if not chest.touching and speed > 0.9:
		var hit := _impact(chest)
		if not hit.is_empty() and float(hit.time) < BRACE_TIME:
			if float(hit.speed) > GUARD_SPEED:
				_cover_head()
				return Act.GUARD
			_brace(hit.at, chest)
			return Act.BRACE
	if not grounded:
		_curl = 0.0
		_nod = 0.0
		_tired += delta if chest.linear_velocity.y > -3.0 else 0.0
		return Act.FLAIL if _tired < 1.6 else Act.HANG
	_tired = 0.0
	if speed > 1.3:
		_cover_head()
		return Act.TUMBLE
	pain_left -= delta
	if pain_left > 0.0:
		return Act.HURT
	_curl = 0.0
	_nod = 0.0
	return Act.LIMP


## Onde e quando o peito bate, seguindo o embalo e a gravidade.
func _impact(chest: RagdollBone) -> Dictionary:
	var v := chest.linear_velocity
	var from := chest.global_position
	var t := BRACE_TIME + 0.1
	var to := from + v * t + Vector3.DOWN * 4.9 * t * t
	var q := PhysicsRayQueryParameters3D.create(from, to, Layers.SOLID)
	var hit := r.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return {}
	var far: float = from.distance_to(hit.position) / maxf(from.distance_to(to), 0.01)
	return {"at": hit.position, "time": far * t, "speed": -(v + Vector3.DOWN * 9.8 * far * t).dot(hit.normal)}


# --- Poses ----------------------------------------------------------------------------

## Braços abrem e giram para o lado contrário do desequilíbrio.
func _reach_for_balance() -> void:
	var k := clampf(balance.trouble / 0.3, 0.0, 1.0)
	_curl = 0.12 * k
	_nod = 0.0
	if k < 0.12:
		return
	var chest := r.frame("spine_03")
	for s: String in ["l", "r"]:
		var side := 1.0 if s == "l" else -1.0
		var ph := _clock * 9.0 + (0.0 if s == "l" else 2.2)
		_hands[s] = chest * Vector3(side * lerpf(0.34, 0.6, k), lerpf(-0.25, 0.08, k) + sin(ph) * 0.2 * k, 0.12 + cos(ph) * 0.26 * k)


func _windmill() -> void:
	var chest := r.frame("spine_03")
	for s: String in ["l", "r"]:
		var side := 1.0 if s == "l" else -1.0
		var ph := _clock * 11.0 + (0.0 if s == "l" else PI)
		_hands[s] = chest * Vector3(side * 0.42, 0.12 + sin(ph) * 0.38, 0.05 + cos(ph) * 0.38)


## Mãos chegam ao chão antes do peito e a cabeça se afasta da batida.
func _brace(at: Vector3, chest: RagdollBone) -> void:
	var body := r.frame("spine_03")
	var way := (at - chest.global_position).normalized()
	var facing := way.dot(body.basis.z.normalized())
	var left := body.basis.x.normalized()
	left = (left - way * left.dot(way)).normalized()
	var head := body.basis.y.normalized()
	for s: String in ["l", "r"]:
		var side := 1.0 if s == "l" else -1.0
		# De frente, mãos à altura dos ombros; de costas, junto ao quadril.
		_hands[s] = at + left * side * (0.26 if facing > 0.0 else 0.38) + head * (0.12 if facing > -0.2 else -0.28)
	_curl = -0.18 if facing > 0.0 else 0.4
	_nod = -0.45 if facing > 0.0 else 0.6


func _cover_head() -> void:
	var head := r.frame("Head")
	_hands["l"] = head * Vector3(0.1, 0.12, 0.13)
	_hands["r"] = head * Vector3(-0.1, 0.16, 0.13)
	_curl = 0.45
	_nod = 0.5


## Segura onde dói e se encolhe em ondas que vão acabando.
func _writhe() -> void:
	_hands = PainSpot.hands(pain_region, r.frame, true)
	var fade := clampf(pain_left / 1.5, 0.0, 1.0)
	_curl = (0.3 + 0.3 * sin(_clock * 2.6)) * fade
	_nod = (0.15 + 0.3 * sin(_clock * 1.9 + 1.0)) * fade


## Corpo mole sentado se dobra ao meio e fica: pessoa nenhuma para assim. Deita de lado.
func _topple() -> void:
	var up := r.frame("pelvis").basis.y
	if up.y < 0.35:
		return
	var chest: RagdollBone = r.by_name["spine_03"]
	var side := r.frame("pelvis").basis.x
	side.y = 0.0
	var back := -r.facing()
	var way := (side.normalized() * (1.0 if chest.global_position.dot(side) >= r.center().dot(side) else -1.0) + back * 0.8).normalized()
	chest.apply_central_force(way * chest.mass * 9.0)


# --- Músculos ---------------------------------------------------------------------------

func _drive(knock: float) -> void:
	var clip: StringName = CLIPS[act]
	var anim := r.actor.animator
	if anim.current_action() != clip:
		anim.play_action(clip, 0.2, 2.2 if act == Act.FLAIL else 1.0)
	var tone: Array = TONES[act]
	var will := maxf(1.0 - knock, 0.0)
	for i in r.joints.size():
		var k: float = tone[_group[i]] * will
		if act == Act.HURT and _group[i] == 3:
			# Uma perna de cada vez encolhe e estica.
			k *= 0.4 + 1.3 * maxf(sin(_clock * 2.2 + (0.0 if String(r.bones[i + 1].part.side) == "l" else 2.4)), 0.0)
		if absf(k - _applied[i]) > 0.03 or (k == 0.0 and _applied[i] != 0.0):
			_applied[i] = k
			r.set_muscle(i, k)
		if k > 0.02:
			r.joints[i].set_angular_target_rotation(r.targets[i])


## Chamado com o esqueleto na pose do clipe, antes de os alvos serem lidos.
func pose(skel: Skeleton3D) -> void:
	if act in [Act.TUCK, Act.LIMP, Act.HANG]:
		return
	if absf(_curl) > 0.01:
		for n: String in ["spine_01", "spine_02", "spine_03"]:
			IKMath.rotate_global(skel, skel.find_bone(n), Quaternion(Vector3.RIGHT, _curl / 3.0))
	if absf(_nod) > 0.01:
		IKMath.rotate_global(skel, skel.find_bone("Head"), Quaternion(Vector3.RIGHT, _nod))
	for s: String in _hands:
		var at := _to_pose(skel, "spine_03", _hands[s])
		var side := 1.0 if s == "l" else -1.0
		IKMath.two_bone(skel, skel.find_bone("upperarm_" + s), skel.find_bone("lowerarm_" + s), skel.find_bone("hand_" + s),
			at, Vector3(side, -0.7, -0.35))
	if act == Act.FLAIL:
		# Pedala no ar procurando apoio.
		for s: String in ["l", "r"]:
			var ph := _clock * 8.0 + (0.0 if s == "l" else PI)
			var hip := skel.get_bone_global_pose(skel.find_bone("thigh_" + s)).origin
			var at := hip + Vector3(0.05 if s == "l" else -0.05, -0.62 + 0.14 * sin(ph), 0.08 + 0.34 * cos(ph))
			IKMath.two_bone(skel, skel.find_bone("thigh_" + s), skel.find_bone("calf_" + s), skel.find_bone("foot_" + s),
				at, Vector3(0.0, 0.0, 1.0))
	if act == Act.BALANCE:
		for s: String in ["l", "r"]:
			var at := _to_pose(skel, "pelvis", balance.foot_goal(s))
			IKMath.two_bone(skel, skel.find_bone("thigh_" + s), skel.find_bone("calf_" + s), skel.find_bone("foot_" + s),
				at, Vector3(0.1 if s == "l" else -0.1, 0.0, 1.0))


## Ponto do mundo no espaço da pose animada, preso ao osso físico `bone`: o alvo
## vale mesmo com o corpo de ponta-cabeça.
func _to_pose(skel: Skeleton3D, bone: String, world: Vector3) -> Vector3:
	var b: RagdollBone = r.by_name[bone]
	var anim := skel.get_bone_global_pose(b.bone_idx)
	return anim.origin + anim.basis.orthonormalized() * (b.global_transform.affine_inverse() * world) / r.scale_factor()
