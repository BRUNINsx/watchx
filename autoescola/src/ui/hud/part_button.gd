class_name PartButton
extends TouchPart
## Botão do painel. `push` roda ao encostar; `drop`, ao tirar o dedo. `look_of` diz
## a cada quadro [pictograma, papel de placa] conforme o veículo.

var spoken := ""
var push := Callable()
var drop := Callable()
var look_of := Callable()
var _look := ["", "night"]


func began(_at: Vector2) -> void:
	if push.is_valid():
		push.call()
	Controls.vibrate(12)


func ended() -> void:
	if drop.is_valid():
		drop.call()


func sync(v: SimVehicle, _delta: float) -> void:
	var now: Array = look_of.call(v)
	if now != _look:
		_look = now
		queue_redraw()


func _draw() -> void:
	var paper: Array = Ui.PAPERS[_look[1]]
	plate(Rect2(Vector2.ZERO, size), (paper[0] as Color).lerp(Ui.WHITE, 0.25) if held else paper[0], paper[1])
	picture(_look[0], size * 0.5, minf(size.x, size.y) * 0.56, paper[1])
