class_name ToolGun
extends SandboxTool
## Mão física: pega de longe, carrega, gira, congela no ar, puxa e arremessa.
## Toque rápido trava o objeto na mão; segurar o botão solta quando o dedo sai.

const LATCH_TIME := 0.28
const NEAR := 1.6
const FAR := 45.0
const REEL := 7.0            ## m/s de aproximar/afastar
const THROW := 17.0
const PULL := 13.0
const SNAPS := [0.0, 45.0, 15.0]

var gun: PhysicsGun
var snap := 0.0              ## graus; 0 = livre

var _distance := 5.0
var _free_basis := Basis.IDENTITY   ## orientação pedida, sem encaixe
var _yaw := 0.0                     ## direção da câmera no passo anterior
var _held_since := 0.0
var _reel := 0.0
var _rotating := false
var _secondary_since := 0.0
var _secondary_down := false
var _pulling: Node3D
var _waiting: Actor                 ## personagem virando ragdoll para ser pego
var _wait_at := Vector3.ZERO
var _wait_left := 0


func _init() -> void:
	id = "gun"
	title = "Mão física"
	icon = "gun"
	hint = "Toque para pegar, toque de novo para soltar"


func cancel() -> void:
	_drop()
	_pulling = null
	_waiting = null


func primary_label() -> String:
	return "Soltar" if gun.is_holding() else "Pegar"


func secondary_label() -> String:
	return "Congelar" if gun.is_holding() else "Puxar"


func actions() -> Array[Dictionary]:
	if not gun.is_holding():
		return [{"id": "throw", "icon": "throw", "label": "Empurrar"}]
	return [
		{"id": "throw", "icon": "throw", "label": "Arremessar"},
		{"id": "far", "icon": "far", "label": "Afastar", "hold": true},
		{"id": "near", "icon": "near", "label": "Aproximar", "hold": true},
		{"id": "rotate", "icon": "rotate", "label": "Girar", "on": _rotating},
		{"id": "snap", "icon": "snap", "label": "Livre" if snap == 0.0 else "Encaixe %d°" % int(snap), "on": snap > 0.0},
	]


func action(action_id: String, pressed: bool) -> void:
	match action_id:
		"far":
			_reel = 1.0 if pressed else 0.0
		"near":
			_reel = -1.0 if pressed else 0.0
		"throw":
			if pressed:
				_throw()
		"rotate":
			if pressed:
				_rotating = not _rotating
				changed.emit()
		"snap":
			if pressed:
				snap = SNAPS[(SNAPS.find(snap) + 1) % SNAPS.size()]
				changed.emit()


func primary_pressed() -> void:
	if gun.is_holding():
		_held_since = -INF      # já estava preso: este toque é para soltar
		_drop()
	elif mode.aim.entity:
		_held_since = mode.clock
		pick(mode.aim.entity, mode.aim.collider, mode.aim.position)
	else:
		say("Nada na mira")


func primary_released() -> void:
	if (gun.is_holding() or _waiting) and mode.clock - _held_since > LATCH_TIME:
		_waiting = null
		_drop()


func secondary_pressed() -> void:
	_secondary_down = true
	_secondary_since = mode.clock
	if not gun.is_holding():
		var e := mode.aim.entity
		if e and _can_move(e):
			mode.undo.begin("Puxar", [mode.world.uid_of(e)])
			_pulling = e


## Com algo na mão: toque curto congela, segurar gira com a câmera (controle).
func secondary_released() -> void:
	_secondary_down = false
	if _pulling:
		_pulling = null
		mode.undo.commit()
	elif gun.is_holding() and mode.clock - _secondary_since <= LATCH_TIME:
		_freeze()


func aim_skip() -> Array[RID]:
	return gun.held_rids()


func marks() -> Dictionary:
	return {gun.entity: SandboxHighlight.Role.HELD} if gun.is_holding() else {}


func wants_look() -> bool:
	return gun.is_holding() and (_rotating or (_secondary_down and mode.clock - _secondary_since > LATCH_TIME))


func look(delta: Vector2) -> void:
	var cam := mode.aim.camera_basis
	_free_basis = Basis(Vector3.UP, delta.x * 1.6) * Basis(cam.x, delta.y * 1.6) * _free_basis


# --- Pegar e soltar ---------------------------------------------------------------

func pick(e: Node3D, collider: Node3D, at: Vector3) -> void:
	if not _can_move(e):
		return
	mode.undo.begin("Mão física", [mode.world.uid_of(e)])
	# Pegar descongela o conjunto inteiro, como quem puxa da parede.
	for uid: int in mode.links.group_of(mode.world.uid_of(e)):
		var member := mode.world.find(uid)
		if member and SandboxItem.is_frozen(member):
			SandboxItem.set_frozen(member, false)
	if e is Actor and not SandboxItem.is_ragdoll(e):
		_waiting = e as Actor
		_wait_at = at
		_wait_left = 20
		SandboxActors.hold_down(_waiting, at)
		return
	if e is Actor:
		SandboxActors.hold_down(e as Actor)
	_attach(e, collider as PhysicsBody3D, at)


func _can_move(e: Node3D) -> bool:
	if not SandboxItem.has_physics(e):
		say("Física desligada: ligue para mover com a mão")
		return false
	return true


func _attach(e: Node3D, body: PhysicsBody3D, at: Vector3) -> void:
	if body == null:
		return
	gun.grab(e, body, at)
	_distance = clampf(mode.aim.origin.distance_to(at), NEAR, FAR)
	_free_basis = gun.target_basis
	_yaw = _camera_yaw()
	_reel = 0.0
	_rotating = false
	if e is Actor:
		Events.provoked.emit(e, mode.game.player, &"grab")
	Sfx.ui("gun_grab")
	Controls.vibrate(15)
	changed.emit()


func _drop(extra := Vector3.ZERO) -> void:
	if not gun.is_holding():
		return
	var e := gun.entity
	gun.release(extra)
	if e is Actor:
		Events.provoked.emit(e, mode.game.player, &"release")
	if e is Actor and mode.links.links_of(mode.world.uid_of(e)).is_empty():
		SandboxActors.let_go(e as Actor)
	_rotating = false
	_reel = 0.0
	mode.undo.commit()
	mode.touch()
	changed.emit()


func _freeze() -> void:
	var e := gun.entity
	_drop()
	SandboxItem.set_frozen(e, true)
	Fx.burst(&"sparks", SandboxItem.transform_of(e).origin, Vector3.UP, 0.4)
	Sfx.ui("gun_freeze")
	say("%s: congelado" % SandboxItem.display_name(e))


func _throw() -> void:
	if gun.is_holding():
		_drop(mode.aim.direction * THROW)
	elif mode.aim.entity and _can_move(mode.aim.entity):
		if SandboxItem.is_frozen(mode.aim.entity):
			say("Congelado: descongele ou pegue primeiro")
			return
		apply_all("Empurrar", [mode.aim.entity], func(e: Node3D) -> void:
			SandboxItem.add_velocity(e, mode.aim.direction * THROW * 0.6 + Vector3.UP * 1.5))
	else:
		say("Nada na mira")
		return
	Sfx.ui("gun_throw")
	Controls.vibrate(25)


# --- Passo ------------------------------------------------------------------------

func tick(delta: float) -> void:
	if _waiting:
		_wait_for_ragdoll()
	if _pulling:
		_pull(delta)
	if gun.is_holding():
		_carry(delta)


func _carry(delta: float) -> void:
	_distance = clampf(_distance + (_reel + mode.reel_input()) * REEL * delta, NEAR, FAR)
	# O objeto vira junto com o jogador, mantendo a face que estava à vista.
	var yaw := _camera_yaw()
	if not wants_look():
		_free_basis = Basis(Vector3.UP, wrapf(yaw - _yaw, -PI, PI)) * _free_basis
	_yaw = yaw
	gun.target_basis = _snapped(_free_basis.orthonormalized())
	gun.target = mode.aim.origin + mode.aim.direction * _clear_distance()


## Não pede para o objeto ir para trás de uma parede.
func _clear_distance() -> float:
	var from := mode.aim.origin
	var query := PhysicsRayQueryParameters3D.create(from, from + mode.aim.direction * _distance, Layers.WORLD)
	var result := mode.game.get_world_3d().direct_space_state.intersect_ray(query)
	return maxf(from.distance_to(result.position) - 0.15, NEAR * 0.5) if result else _distance


func _snapped(b: Basis) -> Basis:
	if snap == 0.0:
		return b
	var step := deg_to_rad(snap)
	return Basis.from_euler(b.get_euler().snapped(Vector3.ONE * step))


func _camera_yaw() -> float:
	return mode.aim.camera_basis.get_euler().y


func _wait_for_ragdoll() -> void:
	_wait_left -= 1
	var bone := SandboxActors.nearest_bone(_waiting, _wait_at) if is_instance_valid(_waiting) else null
	if bone:
		var a := _waiting
		_waiting = null
		_attach(a, bone, bone.global_position)
	elif _wait_left <= 0:
		_waiting = null
		mode.undo.cancel()


## Traz até perto e aí pega sozinho.
func _pull(delta: float) -> void:
	var e := _pulling
	if not is_instance_valid(e):
		_pulling = null
		return
	if SandboxItem.is_frozen(e):
		SandboxItem.set_frozen(e, false)
	if e is Actor and not SandboxItem.is_ragdoll(e):
		(e as Actor).go_ragdoll()
		return
	var at := SandboxItem.transform_of(e).origin
	var line := mode.aim.origin + mode.aim.direction * 3.0 - at
	if line.length() < 1.6:
		_pulling = null
		mode.undo.commit()
		var body: PhysicsBody3D = SandboxActors.nearest_bone(e as Actor, at) if e is Actor else e as PhysicsBody3D
		_held_since = mode.clock
		_secondary_down = false
		pick(e, body, at)
		return
	for b: PhysicsBody3D in SandboxItem.bodies(e):
		SandboxItem.wake(b)
		var v: Vector3 = b.get("linear_velocity")
		b.set("linear_velocity", v + (line.normalized() * PULL - v) * minf(5.0 * delta, 1.0))
