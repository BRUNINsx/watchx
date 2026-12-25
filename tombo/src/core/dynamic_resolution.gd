class_name DynamicResolution
extends RefCounted
## Decide quanto da resolução de desenho usar. Só desce quando quadros se perdem
## por culpa da GPU; sobe devagar e recua se a subida custou quadros. Conta pura,
## sem tocar no motor: quem aplica é o Quality.

const FLOOR := 0.65
const DOWN := 0.12
const UP := 0.06
const WINDOW := 0.75               ## s por decisão
const WAIT_MAX := 60.0
## Pausa depois de concluir que o gargalo não é a GPU.
const CPU_REST := 20.0

var factor := 1.0

var _time := 0.0
var _frames := 0
var _frame_ms := 0.0
var _gpu_ms := 0.0
var _calm := 0.0                    # s seguidos com folga
var _wait := 4.0                    # folga pedida antes de subir
var _rest := 0.0
var _since_up := 999.0
var _drops := 0                     # descidas seguidas sem melhora
var _before := 0.0                  # tempo de quadro antes da última descida


func reset() -> void:
	factor = 1.0
	_wait = 4.0
	_calm = 0.0
	_rest = 0.0
	_drops = 0
	_since_up = 999.0
	_clear()


## Um quadro. `gpu_ms` 0 = o aparelho não mede. Devolve se `factor` mudou.
func add(frame_ms: float, gpu_ms: float, budget_ms: float) -> bool:
	if frame_ms > 250.0:            # carregando ou voltando do segundo plano
		_clear()
		return false
	_time += frame_ms / 1000.0
	_frames += 1
	_frame_ms += frame_ms
	_gpu_ms += gpu_ms
	if _time < WINDOW:
		return false
	var frame := _frame_ms / _frames
	var gpu := _gpu_ms / _frames
	var span := _time
	_clear()
	return _decide(frame, gpu, budget_ms, span)


func _decide(frame: float, gpu: float, budget: float, span: float) -> bool:
	_since_up += span
	if _rest > 0.0:
		_rest -= span
		return false
	var known := gpu > 0.0
	var late := frame > budget * 1.1
	if late and (not known or gpu > budget * 0.7):
		_calm = 0.0
		if _since_up < 5.0:
			_wait = minf(_wait * 2.0, WAIT_MAX)
		if not known and _before > 0.0 and frame > _before * 0.95:
			_drops += 1
			if _drops >= 2:          # menos pixels não ajudou: é a CPU
				_drops = 0
				_before = 0.0
				_rest = CPU_REST
				return _change(1.0)
		else:
			_drops = 0
		_before = frame
		return _change(factor - DOWN)
	if late or (known and gpu > budget * 0.7):
		_calm = 0.0
		return false
	_calm += span
	_drops = 0
	_before = 0.0
	if factor < 1.0 and _calm >= _wait:
		_calm = 0.0
		_since_up = 0.0
		return _change(factor + UP)
	return false


func _change(value: float) -> bool:
	var next := clampf(snappedf(value, 0.01), FLOOR, 1.0)
	if is_equal_approx(next, factor):
		return false
	factor = next
	return true


func _clear() -> void:
	_time = 0.0
	_frames = 0
	_frame_ms = 0.0
	_gpu_ms = 0.0
