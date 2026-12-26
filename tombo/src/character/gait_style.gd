class_name GaitStyle
extends RefCounted
## O tempero da locomoção: arrancada, freada, meia-volta, pousos, tropeço e o que
## o corpo faz parado. Só aparência: nenhum destes clipes tira o controle do
## jogador, e mexer o analógico interrompe os que não combinam com andar.

const IDLES := [&"Ocioso_1", &"Ocioso_2", &"Ocioso_3"]
const IDLE_WAIT := Vector2(6.0, 12.0)

var a: Actor
var _clip: StringName = &""
var _left := 0.0
var _moving_ok := false        # o clipe continua mesmo com o corpo andando
var _idle := 8.0
var _last_idle := -1
var _was_still := true


func _init(actor: Actor) -> void:
	a = actor


func reset() -> void:
	_clip = &""
	_left = 0.0
	_idle = randf_range(IDLE_WAIT.x, IDLE_WAIT.y)


## Verdadeiro enquanto um clipe deste módulo está no ar: a locomoção não o troca.
func playing() -> bool:
	return _clip != &"" and a.animator.current_action() == _clip


func skid() -> void:
	_play(&"Corrida_Freada", 0.08, false)


func turn_back() -> void:
	_play(&"Meia_Volta", 0.07, true)


func stumble() -> bool:
	return _play(&"Tropeco", 0.06, true)


## Pouso em pé. Devolve o tempo que o corpo leva para se recompor.
func land(fall_speed: float, moving: bool) -> void:
	if fall_speed > Locomotion.LAND_SOFT:
		if not _play(&"Pouso_Pesado", 0.05, false):
			_play(&"Jump_Land", 0.05, false, 1.3)
	elif fall_speed > 3.5 and not moving:
		_play(&"Pouso_Leve", 0.05, false)


func step(delta: float) -> void:
	var push := a.intent.move.length()
	var speed := a.locomotion.speed()
	if playing():
		_left -= delta
		if _left <= 0.0 or not a.is_on_floor() or (push > 0.2 and not _moving_ok):
			_clip = &""
	var still := speed < 0.2 and push < 0.1
	if _was_still and push > 0.6 and a.intent.sprint and a.is_on_floor() and not playing():
		_play(&"Corrida_Inicio", 0.08, true)
	_was_still = still
	if still and a.locomotion.stance == Locomotion.Stance.STAND and not a.locomotion.aiming \
			and not a.hands.is_busy() and a.mode == Actor.Mode.CONTROLLED:
		_idle -= delta
		if _idle <= 0.0:
			_fidget()
	else:
		_idle = randf_range(IDLE_WAIT.x, IDLE_WAIT.y)


func _fidget() -> void:
	var pick := randi() % IDLES.size()
	if pick == _last_idle:
		pick = (pick + 1) % IDLES.size()
	_last_idle = pick
	_play(IDLES[pick], 0.35, false)
	_idle = randf_range(IDLE_WAIT.x, IDLE_WAIT.y) + _left


func _play(clip: StringName, fade: float, moving_ok: bool, rate := 1.0) -> bool:
	if not a.animator.play_action(clip, fade, rate):
		return false
	_clip = clip
	_moving_ok = moving_ok
	# Sai um pouco antes do fim: a volta para a passada cruza com o clipe ainda vivo.
	_left = maxf(a.animator.clip_length(clip) / rate - 0.14, 0.1)
	return true
