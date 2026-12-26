class_name SlowMotion
extends Node
## Câmera lenta curta na pancada muito forte. Rara de propósito, e só devolve o
## tempo se ele ainda for o que ela mesma pôs: o Sandbox e o reinício mandam mais.

const SCALE := 0.28
const HOLD := 0.38           ## s reais
const EASE := 0.30
const COOLDOWN := 14.0

var _mine := 1.0
var _since := -1.0
var _last := -1000.0


func active() -> bool:
	return _since >= 0.0


## `rest`: descanso desde a última. Quem zera o tremor não quer movimento extra.
func trigger(rest := COOLDOWN) -> bool:
	var now := _now()
	if active() or now - _last < rest or not is_equal_approx(Engine.time_scale, 1.0) or get_tree().paused or float(Settings.get_value("game/camera_shake")) < 0.05:
		return false
	_since = now
	_last = now
	_mine = SCALE
	Engine.time_scale = SCALE
	return true


## Devolve o tempo agora.
func cancel() -> void:
	if active() and is_equal_approx(Engine.time_scale, _mine):
		Engine.time_scale = 1.0
	_since = -1.0


## Partida nova: sem câmera lenta e sem descanso pendente.
func reset() -> void:
	cancel()
	_last = -1000.0


func _process(_delta: float) -> void:
	if not active():
		return
	if not is_equal_approx(Engine.time_scale, _mine):
		_since = -1.0
		return
	var t := _now() - _since
	if t >= HOLD + EASE or get_tree().paused:
		cancel()
		return
	_mine = SCALE if t < HOLD else lerpf(SCALE, 1.0, smoothstep(0.0, 1.0, (t - HOLD) / EASE))
	Engine.time_scale = _mine


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
