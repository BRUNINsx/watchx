class_name GearGate
extends RefCounted
## O caminho da alavanca. No manual, um H: só se anda para o lado no meio, e cada
## canaleta termina numa marcha. No automático, uma linha P-R-N-D.

const ENTER := 0.3                 ## A partir daqui a alavanca está presa na canaleta.
const ENGAGE := 0.86

var pos := Vector2.ZERO            ## x -1..1 (colunas), y -1 (frente)..1 (trás).
var columns: Array = []            ## [[marcha da frente, marcha de trás], ...]; 99 = vazio
var line: Array[StringName] = []
const NONE := 99


func setup(gears: int, automatic: bool) -> void:
	columns.clear()
	line.clear()
	if automatic:
		line.assign([&"P", &"R", &"N", &"D"])
		return
	for g in range(1, gears + 1, 2):
		columns.append([g, g + 1 if g + 1 <= gears else NONE])
	if columns.is_empty():
		return                         # CVT e elétrica de duas rodas: não há alavanca.
	# Ré: embaixo da quinta quando há lugar; senão, coluna própria à direita.
	if columns[-1][1] == NONE:
		columns[-1][1] = -1
	else:
		columns.append([NONE, -1])


func column_x(i: int) -> float:
	return lerpf(-1.0, 1.0, float(i) / maxf(columns.size() - 1, 1))


func _nearest_column(x: float) -> int:
	var best := 0
	for i in columns.size():
		if absf(column_x(i) - x) < absf(column_x(best) - x):
			best = i
	return best


## Onde a alavanca fica com a marcha engatada.
func seat_of(gear: int) -> Vector2:
	for i in columns.size():
		for k in 2:
			if columns[i][k] == gear:
				return Vector2(column_x(i), -1.0 if k == 0 else 1.0)
	return Vector2.ZERO


## Move com o dedo, respeitando as paredes do H.
func push(by: Vector2) -> void:
	if columns.is_empty() and line.is_empty():
		return
	if not line.is_empty():
		pos.y = clampf(pos.y + by.y, -1.0, 1.0)
		return
	var want := pos + by
	if absf(pos.y) < ENTER and absf(want.y) < ENTER:
		pos = Vector2(clampf(want.x, -1.0, 1.0), want.y)
		return
	var c := _nearest_column(pos.x)
	pos.x = move_toward(pos.x, column_x(c), 0.25)
	var slot: int = columns[c][0 if want.y < 0.0 else 1]
	var wall := 1.0 if slot != NONE else ENTER
	pos.y = clampf(want.y, -wall, wall)


## Marcha em que a alavanca está: 0 no meio, NONE entre uma coisa e outra.
func gear() -> int:
	if absf(pos.y) < ENTER or columns.is_empty():
		return 0
	if absf(pos.y) < ENGAGE:
		return NONE
	return columns[_nearest_column(pos.x)][0 if pos.y < 0.0 else 1]


func selector() -> StringName:
	return line[clampi(roundi((pos.y + 1.0) * 1.5), 0, 3)]


func selector_y(s: StringName) -> float:
	return line.find(s) / 1.5 - 1.0
