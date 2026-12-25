class_name FlipTrick
extends RefCounted
## Mortal no ar. Gira o modelo em torno do quadril; pousar antes de completar a
## volta derruba. O risco é do jogador: nada aqui escolhe a hora por ele.

const TIME := 0.62
const PIVOT := 1.0
## A partir daqui a volta já dá para "salvar" com os pés.
const SAFE := 0.8

var _t := -1.0
var _dir := 1.0
var _turns := 0


func active() -> bool:
	return _t >= 0.0


func start(a: Actor) -> void:
	if active() and _t < SAFE:
		return
	# Para trás se o direcional pede o contrário de onde o corpo olha.
	_dir = -1.0 if a.intent.move.length() < 0.2 or a.intent.move.dot(a.forward()) < -0.2 else 1.0
	_t = maxf(_t - 1.0, 0.0)
	Sfx.play_3d("giro", a.global_position, 0.6)


func step(a: Actor, delta: float) -> void:
	if not active():
		return
	_t += delta / TIME
	if _t >= 1.0:
		_turns += 1
		_t = -1.0
		_pose(a, 0.0)
		return
	_pose(a, smoothstep(0.0, 1.0, _t) * TAU * _dir)


## Chamado no pouso. Devolve true se caiu no meio da volta.
func finish(a: Actor) -> bool:
	var failed := active() and _t < SAFE
	if _turns > 0 and not failed or (active() and not failed):
		Events.stunt.emit(a, &"flip", _turns + (1 if active() else 0))
	cancel(a)
	return failed


func cancel(a: Actor) -> void:
	_t = -1.0
	_turns = 0
	_pose(a, 0.0)


func _pose(a: Actor, angle: float) -> void:
	# Frente é -Z: inclinar para a frente é girar negativo em X.
	var b := Basis(Vector3.RIGHT, -angle)
	var pivot := Vector3(0, PIVOT, 0)
	a.model.transform = Transform3D(b, pivot - b * pivot)
