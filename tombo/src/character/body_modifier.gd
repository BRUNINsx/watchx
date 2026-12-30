class_name BodyModifier
extends SkeletonModifier3D
## Ajustes procedurais sobre a animação: inclinação em curva, balanço de golpe,
## torção de andar de lado, olhar, pés no terreno, mãos em pontos do mundo.
## Também guarda a última pose para o ragdoll nascer exatamente dela.

const TRACKED := ["pelvis", "spine_01", "spine_03", "Head", "upperarm_l", "lowerarm_l", "hand_l", "upperarm_r",
	"lowerarm_r", "hand_r", "thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]
const NPC_DETAIL_DIST := 22.0

var actor: Actor
## 0..1: braços e pernas se debatem na queda longa.
var flail := 0.0
## Inclinação lateral do corpo inteiro (corrida na parede), em radianos.
var roll_target := 0.0
## Pontos no mundo para as mãos: "l"/"r" -> Vector3. Peso sobe e desce sozinho.
var hand_target := {}

var _skel: Skeleton3D
var _b := {}
var _sway := Vector3.ZERO        # inclinação atual (direção no plano, módulo = ângulo)
var _sway_v := Vector3.ZERO
var _sway_goal := Vector3.ZERO
var _accel := 0.0
var _warp := 0.0
var _warp_goal := 0.0
var _dip := 0.0
var _dip_v := 0.0
var _roll := 0.0
var _hand_w := {"l": 0.0, "r": 0.0}
var _hand_pos := {"l": Vector3.ZERO, "r": Vector3.ZERO}
var _foot_h := {"l": 0.0, "r": 0.0}
var _foot_goal := {"l": 0.0, "r": 0.0}
var _foot_n := {"l": Vector3.UP, "r": Vector3.UP}
var _feet_on := false
var _feet_w := 0.0
var _look := Vector2.ZERO
var _look_goal := Vector2.ZERO
var _time := 0.0
var _breath := 0.0
## 0 = descansado, 1 = sem fôlego. Sobe correndo e desce parado.
var effort := 0.0
## Dor que sobra depois do tombo.
var sore := SorePose.new()

var _tracked_idx: PackedInt32Array
var _pose: Array[Transform3D] = []
var _prev: Array[Transform3D] = []
var _pose_dt := 0.016


func _ready() -> void:
	_skel = get_skeleton()
	for i in _skel.get_bone_count():
		_b[String(_skel.get_bone_name(i))] = i
	for n: String in TRACKED:
		_tracked_idx.append(_b[n])
		_pose.append(_skel.get_bone_global_pose(_b[n]))
		_prev.append(_pose.back())


func reset() -> void:
	flail = 0.0
	roll_target = 0.0
	_roll = 0.0
	hand_target.clear()
	_sway = Vector3.ZERO
	_sway_v = Vector3.ZERO
	_warp = 0.0
	_warp_goal = 0.0
	_dip = 0.0
	_dip_v = 0.0


# --- Entradas -------------------------------------------------------------------

## Golpe leve: o tronco vai na direção do empurrão e volta como mola.
func kick(dv: Vector3, _at: Vector3) -> void:
	var local := actor.global_basis.inverse() * dv
	_sway_v += Vector3(-local.x, 0.0, -local.z).limit_length(6.0) * 1.1


## Agacha no pouso (m).
func dip(amount: float) -> void:
	_dip_v -= amount * 14.0


## Curva inclina para dentro; arrancada joga o tronco à frente e freada, para trás.
func lean_turn(yaw_diff: float, speed: float, accel: float) -> void:
	_accel = lerpf(_accel, clampf(accel, -24.0, 24.0), 0.2)
	var ahead := _accel * 0.011 + clampf(speed - 5.0, 0.0, 4.5) * 0.02
	_sway_goal = Vector3(clampf(yaw_diff * speed * 0.09, -0.34, 0.34), 0.0, clampf(ahead, -0.26, 0.3))


func warp_to(angle: float) -> void:
	_warp_goal = angle


func look_at_dir(world_dir: Vector3) -> void:
	var l := actor.global_basis.inverse() * world_dir
	var yaw := atan2(-l.x, -l.z)
	_look_goal = Vector2(clampf(yaw, -1.1, 1.1), clampf(asin(clampf(l.y, -1.0, 1.0)), -0.5, 0.5)) if absf(yaw) < 2.0 else Vector2.ZERO


func look_ahead() -> void:
	_look_goal = Vector2.ZERO


## Mede o chão sob cada pé. Chamar no passo de física.
func sample_feet(on: bool) -> void:
	_feet_on = on and _detailed()
	if not _feet_on:
		return
	var space := actor.get_world_3d().direct_space_state
	for s: String in ["l", "r"]:
		var foot: Transform3D = _pose[TRACKED.find("foot_" + s)]
		var p := _skel.global_transform * foot.origin
		var from := Vector3(p.x, actor.global_position.y + 0.5, p.z)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.0, Layers.SOLID, [actor.get_rid()])
		var r := space.intersect_ray(q)
		if r.is_empty() or r.normal.y < 0.6:
			_foot_goal[s] = 0.0
			_foot_n[s] = Vector3.UP
		else:
			_foot_goal[s] = clampf(r.position.y - actor.global_position.y, -0.35, 0.35)
			_foot_n[s] = r.normal


# --- Pose guardada ----------------------------------------------------------------

func bone_world(idx: int) -> Transform3D:
	var i := _tracked_idx.find(idx)
	var local: Transform3D = _pose[i] if i >= 0 else _skel.get_bone_global_pose(idx)
	var xf := _skel.global_transform * local
	return Transform3D(xf.basis.orthonormalized(), xf.origin)


## Velocidade do osso em relação ao corpo, para o ragdoll herdar o embalo.
func bone_velocity(idx: int) -> Vector3:
	var i := _tracked_idx.find(idx)
	if i < 0:
		return Vector3.ZERO
	var v := (_pose[i].origin - _prev[i].origin) / _pose_dt
	return (_skel.global_basis * v).limit_length(6.0)


func nearest_region(world_point: Vector3) -> StringName:
	var best := 0
	var best_d := INF
	for i in _tracked_idx.size():
		var d := bone_world(_tracked_idx[i]).origin.distance_squared_to(world_point)
		if d < best_d:
			best_d = d
			best = i
	for part: Dictionary in RagdollProfile.parts():
		if part.bone == TRACKED[best]:
			return StringName(part.region)
	return &"coluna"


func _detailed() -> bool:
	if actor.is_player:
		return true
	var cam := actor.get_viewport().get_camera_3d()
	return cam != null and cam.global_position.distance_squared_to(actor.global_position) < NPC_DETAIL_DIST * NPC_DETAIL_DIST


# --- Aplicação ----------------------------------------------------------------------

func _process_modification_with_delta(delta: float) -> void:
	if _skel == null or actor.mode == Actor.Mode.RAGDOLL:
		return
	_time += delta
	delta = minf(delta, 0.05)
	_spring(delta)
	sore.left = maxf(sore.left - delta, 0.0)
	if _detailed():
		_apply(delta)
	_pose_dt = maxf(delta, 0.001)
	for i in _tracked_idx.size():
		_prev[i] = _pose[i]
		_pose[i] = _skel.get_bone_global_pose(_tracked_idx[i])


func _spring(delta: float) -> void:
	_sway_v += ((_sway_goal - _sway) * 160.0 - _sway_v * 15.0) * delta
	_sway = (_sway + _sway_v * delta).limit_length(0.9)
	_dip_v += (-_dip * 170.0 - _dip_v * 20.0) * delta
	_dip = clampf(_dip + _dip_v * delta, -0.4, 0.06)
	_warp = lerp_angle(_warp, _warp_goal, 1.0 - exp(-10.0 * delta))
	_roll = lerpf(_roll, roll_target, 1.0 - exp(-9.0 * delta))
	var sprinting := actor.mode == Actor.Mode.CONTROLLED and actor.locomotion.speed() > Locomotion.SPEED_RUN + 1.0
	effort = move_toward(effort, 1.0 if sprinting else 0.0, delta * (0.09 if sprinting else 0.11))
	_breath += delta * lerpf(1.6, 6.5, effort)
	_look = _look.lerp(_look_goal, 1.0 - exp(-6.0 * delta))
	_feet_w = move_toward(_feet_w, 1.0 if _feet_on else 0.0, delta * 5.0)
	for s: String in ["l", "r"]:
		_foot_h[s] = lerpf(_foot_h[s], _foot_goal[s], 1.0 - exp(-14.0 * delta))
		_hand_w[s] = move_toward(_hand_w[s], 1.0 if hand_target.has(s) else 0.0, delta * 9.0)
		if hand_target.has(s):
			_hand_pos[s] = hand_target[s]


func _apply(delta: float) -> void:
	var pelvis: int = _b.pelvis
	IKMath.settle_shoulders(_skel)
	# Pés: guarda onde a animação os quer antes de mexer no quadril.
	var foot_l := _skel.get_bone_global_pose(_b.foot_l)
	var foot_r := _skel.get_bone_global_pose(_b.foot_r)
	var plant := _feet_w > 0.01 or _dip < -0.01
	if absf(_roll) > 0.01:
		_turn(pelvis, Vector3.BACK, _roll)
	if absf(_warp) > 0.02:
		_turn(pelvis, Vector3.UP, _warp)
		for n: String in ["spine_01", "spine_02", "spine_03"]:
			_turn(_b[n], Vector3.UP, -_warp / 3.0)
		plant = false
	if _sway.length() > 0.004:
		var axis := Vector3.UP.cross(_sway).normalized()
		_turn(pelvis, axis, _sway.length() * 0.35)
		for n: String in ["spine_01", "spine_02", "spine_03"]:
			_turn(_b[n], axis, _sway.length() * 0.28)
		_turn(_b.neck_01, axis, -_sway.length() * 0.3)
	if effort > 0.08 and actor.mode == Actor.Mode.CONTROLLED and actor.locomotion.speed() < 2.0:
		# Ofegante: tronco curvado, peito e ombros sobem e descem.
		var puff := effort * (0.5 + 0.5 * sin(_breath))
		_turn(_b.spine_01, Vector3.RIGHT, 0.16 * effort)
		_turn(_b.spine_03, Vector3.RIGHT, -0.09 * puff)
		_turn(_b.neck_01, Vector3.RIGHT, -0.10 * effort + 0.05 * puff)
		_turn(_b.clavicle_l, Vector3.BACK, 0.10 * puff)
		_turn(_b.clavicle_r, Vector3.BACK, -0.10 * puff)
	sore.apply(self, _skel, delta)
	if plant:
		var drop := minf(minf(_foot_h.l, _foot_h.r), 0.0) * _feet_w + _dip
		_move_hip(Vector3.UP * drop)
		_plant_foot("l", foot_l)
		_plant_foot("r", foot_r)
	if _look.length() > 0.02 and actor.mode != Actor.Mode.EMOTE:
		_turn(_b.neck_01, Vector3.UP, _look.x * 0.35)
		_turn(_b.Head, Vector3.UP, _look.x * 0.45)
		_turn(_b.Head, Vector3.RIGHT, -_look.y * 0.6)
	if flail > 0.02:
		_flail()
	for s: String in ["l", "r"]:
		if _hand_w[s] > 0.01:
			var t: Vector3 = _skel.get_global_transform_interpolated().affine_inverse() * (_hand_pos[s] as Vector3)
			var pole := Vector3(0.6 if s == "l" else -0.6, -1.0, -0.3)
			IKMath.two_bone(_skel, _b["upperarm_" + s], _b["lowerarm_" + s], _b["hand_" + s], t, pole, _hand_w[s])


func _plant_foot(s: String, anim: Transform3D) -> void:
	var lift: float = _foot_h[s] * _feet_w
	var n: Vector3 = _skel.global_basis.inverse() * (_foot_n[s] as Vector3)
	var tilt := Quaternion(Vector3.UP, Vector3.UP.slerp(n.normalized(), _feet_w))
	var knee := Vector3(0.12 if s == "l" else -0.12, 0.0, 1.0)
	IKMath.two_bone(_skel, _b["thigh_" + s], _b["calf_" + s], _b["foot_" + s], anim.origin + Vector3.UP * lift,
		knee, 1.0, tilt * anim.basis.get_rotation_quaternion())


func _flail() -> void:
	for s: String in ["l", "r"]:
		var side := 1.0 if s == "l" else -1.0
		var ph := _time * 12.0 + (0.0 if s == "l" else PI)
		_turn(_b["upperarm_" + s], Vector3.RIGHT, sin(ph) * 1.0 * flail)
		_turn(_b["upperarm_" + s], Vector3.BACK, side * (0.7 + 0.35 * cos(ph)) * flail)
		_turn(_b["thigh_" + s], Vector3.RIGHT, sin(ph * 0.8 + PI) * 0.65 * flail)


func _move_hip(offset: Vector3) -> void:
	# A posição do quadril é dada no espaço da raiz, que tem rotação própria.
	var root := _skel.get_bone_global_pose(0).basis.get_rotation_quaternion()
	_skel.set_bone_pose_position(_b.pelvis, _skel.get_bone_pose_position(_b.pelvis) + root.inverse() * offset)


func _turn(bone: int, axis: Vector3, angle: float) -> void:
	IKMath.rotate_global(_skel, bone, Quaternion(axis, angle))
