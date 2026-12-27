class_name WiperClock
extends RefCounted
## Relógio do limpador: som e água usam o mesmo ritmo da borracha que se vê
## (VehicleVisual.WIPER_HZ). `pos` 0 = repouso, 1 = fim do curso.

const CYCLES: Array[float] = [0.75, 0.75, 1.15]   ## Idas e voltas por segundo: guardando, lento, rápido.

var pos := 0.0
var _turn := 0.0


## Devolve true quando começa uma passada (ida ou volta). Desligado no meio do
## curso, termina a volta e estaciona, como no carro.
func advance(mode: int, delta: float) -> bool:
	if mode == 0 and _turn == 0.0:
		return false
	var before := _turn
	_turn += CYCLES[clampi(mode, 0, 2)] * delta
	var began := before == 0.0 or (before < 0.5 and _turn >= 0.5)
	if _turn >= 1.0:
		began = mode != 0
		_turn = fmod(_turn, 1.0) if mode != 0 else 0.0
	pos = (1.0 - cos(_turn * TAU)) * 0.5
	return began


func moving() -> bool:
	return _turn > 0.0
