class_name NpcWalker
extends RefCounted
## Pernas do boneco: recebe para onde ir e preenche a intenção de movimento,
## contornando parede, evitando beirada e desistindo quando entala.

enum Pace { WALK, JOG, RUN, SPRINT }

const LOOK_TIME := 0.13
## Desvios testados, do menor para o maior (rad).
const TURNS := [0.0, 0.45, 0.9, 1.4, 1.95, 2.5]
const MAX_DROP := 1.5

var a: Actor
var active := false
## Vezes seguidas em que quis andar e não saiu do lugar.
var stuck := 0

var _want := Vector3.ZERO
var _dir := Vector3.ZERO
var _pace := Pace.WALK
var _look := 0.0
var _side := 1.0
var _still := 0.0
var _detour := 0.0


func _init(actor: Actor) -> void:
	a = actor


## Anda até `to`. Devolve true quando chegou a `stop` metros.
func toward(to: Vector3, pace: Pace, stop := 1.0) -> bool:
	var d := to - a.global_position
	d.y = 0.0
	if d.length() <= stop:
		halt()
		return true
	go(d.normalized(), pace)
	return false


func away(from: Vector3, pace: Pace) -> void:
	var d := a.global_position - from
	d.y = 0.0
	go(d.normalized() if d.length() > 0.1 else a.forward(), pace)


func go(dir: Vector3, pace: Pace) -> void:
	if not active:
		active = true
		stuck = 0
		_look = 0.0
		_still = 0.0
		_detour = 0.0
	_want = dir
	_pace = pace


func halt() -> void:
	if active:
		active = false
		a.intent.clear()


func step(delta: float) -> void:
	if not active:
		return
	_look -= delta
	_detour -= delta
	if _look <= 0.0:
		_look = LOOK_TIME
		_dir = _free_way(_want if _detour <= 0.0 else _want.rotated(Vector3.UP, 1.5 * _side))
	_watch_progress(delta)
	a.intent.move = _dir * [0.42, 0.72, 1.0, 1.0][_pace]
	a.intent.walk = _pace == Pace.WALK
	a.intent.sprint = _pace == Pace.SPRINT and _dir != Vector3.ZERO


func _watch_progress(delta: float) -> void:
	if a.mode == Actor.Mode.PARKOUR or a.locomotion.speed() > 0.45:
		_still = 0.0
		return
	_still += delta
	if _still > 0.8:
		_still = 0.0
		stuck += 1
		_side = -_side
		_detour = 0.7


func _free_way(want: Vector3) -> Vector3:
	for t: float in TURNS:
		for s: float in ([_side, -_side] if t > 0.0 else [1.0]):
			var dir := want.rotated(Vector3.UP, t * s)
			if _is_free(dir):
				if t > 0.0:
					_side = s
				return dir
	return Vector3.ZERO


func _is_free(dir: Vector3) -> bool:
	var space := a.get_world_3d().direct_space_state
	var reach := 1.0 + a.locomotion.speed() * 0.28
	# Correndo, obstáculo baixo não é parede: o parkour passa por cima.
	var chest := a.global_position + Vector3.UP * (0.45 if _pace <= Pace.JOG else 1.15)
	var q := PhysicsRayQueryParameters3D.create(chest, chest + dir * reach, Layers.SOLID, [a.get_rid()])
	var wall := space.intersect_ray(q)
	if not wall.is_empty() and wall.normal.y < 0.6:
		return false
	var foot := a.global_position + dir * minf(reach, 1.6) + Vector3.UP * 1.1
	q.from = foot
	q.to = foot + Vector3.DOWN * (1.1 + MAX_DROP)
	return not space.intersect_ray(q).is_empty()
