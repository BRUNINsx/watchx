class_name WiperClock
extends RefCounted
## Relógio do limpador: a borracha que se vê, a água que ela tira e o som usam a
## mesma conta. `pos` 0 = repouso, 1 = fim do curso.

const STROKE := {1: 0.62, 2: 0.42}       ## Duração de uma passada (s) por velocidade.
const REST := {1: 0.75, 2: 0.0}          ## Parada em repouso entre idas.

var pos := 0.0
var _t := 0.0                            ## Tempo dentro do ciclo ida + volta + parada.
var _mode := 0


## Devolve true quando começa uma passada (ida ou volta). Desligado no meio do
## curso, termina a volta e estaciona, como no carro.
func advance(mode: int, delta: float) -> bool:
	var began := false
	if _mode == 0:
		if mode == 0:
			return false
		_mode = mode
		_t = 0.0
		began = true
	var stroke: float = STROKE.get(_mode, 0.62)
	var was := _t
	_t += delta
	if was < stroke and _t >= stroke:
		began = true
	if _t >= stroke * 2.0 and (mode == 0 or _t >= stroke * 2.0 + float(REST.get(_mode, 0.0)) or mode != _mode):
		_t = 0.0
		_mode = mode
		began = mode != 0
	if _mode == 0:
		pos = 0.0
	elif _t < stroke:
		pos = smoothstep(0.0, 1.0, _t / stroke)
	else:
		pos = 1.0 - smoothstep(0.0, 1.0, clampf(_t / stroke - 1.0, 0.0, 1.0))
	return began


func moving() -> bool:
	return pos > 0.0
