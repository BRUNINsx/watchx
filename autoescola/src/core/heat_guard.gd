class_name HeatGuard
extends Node
## Segura o aquecimento: menu e pausa andam a 30 quadros quando ninguém toca, e o
## desenho alivia quando o próprio Android avisa que o aparelho esquentou.

signal changed()

const IDLE_FPS := 30
const AWAKE := 1.5                 ## s a plena taxa depois do último toque
const POLL := 8.0                  ## s entre consultas à temperatura
const COOL_DOWN := 40.0            ## s frio antes de devolver qualidade
## Por nível: fração da resolução e teto de quadros (0 = sem teto).
const SCALE := [1.0, 0.85, 0.7]
const FPS := [0, 0, 30]

var level := 0
var _touched := 0.0
var _poll := 0.0
var _cool := 0.0
var _power: Object


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(DisplayServer.get_name() != "headless")
	# Consulta de temperatura existe do Android 10 em diante.
	if OS.get_name() == "Android" and int(OS.get_version()) >= 10 and Engine.has_singleton("AndroidRuntime"):
		var context: Variant = Engine.get_singleton("AndroidRuntime").call("getApplicationContext")
		if context:
			_power = context.getSystemService("power")


func _input(event: InputEvent) -> void:
	if not event is InputEventMouseMotion:
		_touched = AWAKE


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	_touched = maxf(_touched - real, 0.0)
	var want := frame_cap(int(Settings.get_value("gfx/fps_cap")), _is_idle())
	if Engine.max_fps != want:
		Engine.max_fps = want
	_poll -= real
	if _poll <= 0.0:
		_poll = POLL
		report(_status() if Settings.get_value("gfx/cool") else 0, POLL)


func _is_idle() -> bool:
	return _touched <= 0.0 and (Game.mode == Game.Mode.MENU or get_tree().paused)


## Teto de quadros para a escolha da pessoa, o ócio e o calor.
func frame_cap(chosen: int, idle: bool) -> int:
	var cap := chosen
	for limit: int in [IDLE_FPS if idle else 0, FPS[level]]:
		if limit > 0 and (cap <= 0 or cap > limit):
			cap = limit
	return cap


func scale() -> float:
	return SCALE[level]


## Estado térmico do Android: 0 normal, 1 leve, 2 moderado, 3 ou mais grave.
## Alivia na hora; só devolve qualidade, um degrau por vez, depois de esfriar.
func report(status: int, span: float) -> void:
	var want := 2 if status >= 3 else (1 if status == 2 else 0)
	if want >= level:
		_cool = 0.0
	else:
		_cool += span
	if want > level or _cool >= COOL_DOWN:
		level = want if want > level else level - 1
		_cool = 0.0
		changed.emit()


func _status() -> int:
	if _power == null:
		return 0
	var s: Variant = _power.call("getCurrentThermalStatus")
	return int(s) if s != null else 0
