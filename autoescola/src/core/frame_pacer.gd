class_name FramePacer
extends Node
## Mantém o jogo fluido e o aparelho frio. A cada janela olha o quadro ruim típico
## (percentil 90) e mexe na nitidez do 3D em proporção à folga. O calor informado
## pelo Android encolhe a meta. Parado no menu, o jogo desenha a 30 por segundo.

signal scale_changed(value: float)

const SAMPLES := 48                ## Quadros por decisão.
const LOWEST := 0.6
const TARGET_FILL := 0.88          ## Quer usar até 88% do tempo de cada quadro.
const GAIN := 0.35
const DEAD := 0.05                 ## Diferença pequena não vale uma mudança.
const HEAT_CHECK := 10.0
const IDLE_AFTER := 2.0
const IDLE_RATE := 30
## Estado térmico do Android (0 a 6) -> fração da nitidez permitida.
const HEAT_CEILING := [1.0, 1.0, 0.85, 0.7, 0.6, 0.6, 0.6]

var sharpness := 1.0
var heat := 0
var _times: PackedFloat32Array = []
var _useless := 0                  ## Reduções seguidas que não ajudaram: o gargalo é a CPU.
var _last_bad := 0.0
var _untouched := 0.0
var _next_heat := 0.0
var _stamp := 0
var _thermal: Object


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_thermal = _find_thermal()
	if DisplayServer.get_name() == "headless":
		set_process(false)


func _input(_event: InputEvent) -> void:
	_untouched = 0.0


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := float(now - _stamp) * 0.001
	_stamp = now
	_untouched += ms * 0.001
	_next_heat -= ms * 0.001
	if _next_heat < 0.0:
		_next_heat = HEAT_CHECK
		set_heat(_read_heat())
	Engine.max_fps = rate_limit()
	if not Settings.get_value("gfx/dynamic_resolution") or _resting():
		return
	if ms < 200.0:                 # Travada de carregamento não conta.
		_times.append(ms)
	if _times.size() >= SAMPLES:
		judge(_times, target_ms())
		_times.clear()


func restart() -> void:
	sharpness = 1.0
	_times.clear()
	_useless = 0
	_last_bad = 0.0


## Decide a nova nitidez a partir dos tempos medidos. Separado para poder testar.
func judge(times: PackedFloat32Array, target: float) -> void:
	var sorted := times.duplicate()
	sorted.sort()
	var bad := sorted[int(sorted.size() * 0.9)]
	var miss := bad / target - 1.0
	var next := sharpness
	if miss > 0.12:
		_useless = _useless + 1 if _last_bad > 0.0 and bad > _last_bad * 0.96 else 0
		if _useless >= 3:
			next = 1.0             # Menos pontos não acelerou nada: devolve a imagem.
		elif _useless < 3:
			next = sharpness - clampf(miss * GAIN, DEAD, 0.2)
		_last_bad = bad
	elif bad <= target * 1.03 and _useless == 0:
		next = sharpness + 0.03    # Cabe no quadro: recupera aos poucos.
		_last_bad = 0.0
	next = clampf(next, LOWEST, ceiling())
	if absf(next - sharpness) >= 0.029 or next > ceiling():
		sharpness = next
		scale_changed.emit(sharpness)


func ceiling() -> float:
	return HEAT_CEILING[clampi(heat, 0, 6)]


func set_heat(value: int) -> void:
	if value == heat:
		return
	heat = value
	if sharpness > ceiling():
		sharpness = ceiling()
	scale_changed.emit(sharpness)


func rate_limit() -> int:
	var chosen := int(Settings.get_value("gfx/fps_cap"))
	if _resting() or heat >= 4:
		return IDLE_RATE
	return chosen


func target_ms() -> float:
	var screen := DisplayServer.screen_get_refresh_rate()
	var rate := screen if screen > 20.0 else 60.0
	if Engine.max_fps > 0:
		rate = minf(rate, Engine.max_fps)
	return 1000.0 / rate


func _resting() -> bool:
	return _untouched > IDLE_AFTER and (get_tree().paused or Game.mode == Game.Mode.MENU)


## PowerManager do Android 10 em diante; null em qualquer outro lugar.
func _find_thermal() -> Object:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
		return null
	if OS.get_version().to_int() < 10:
		return null
	var app: Object = Engine.get_singleton("AndroidRuntime").getApplicationContext()
	return app.getSystemService("power") if app else null


func _read_heat() -> int:
	return int(_thermal.getCurrentThermalStatus()) if _thermal and Settings.get_value("gfx/cool") else 0
