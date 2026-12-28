class_name PartButton
extends TouchPart
## Botão do painel. `push` roda ao encostar; `drop`, ao tirar o dedo. `look_of` diz
## a cada quadro [pictograma, papel de placa] conforme o veículo.

var thin := false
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
	if _look[0] == "":
		return
	var paper: Array = Ui.PAPERS[_look[1]]
	# A placa é fina para não tapar a cabine; o alvo de toque é a peça inteira.
	var box := Rect2(3, size.y - 54, size.x - 6, 50) if thin else Rect2(Vector2.ZERO, size)
	plate(box, (paper[0] as Color).lerp(Ui.WHITE, 0.25) if held else paper[0], paper[1])
	picture(_look[0], box.get_center(), 34.0 if thin else minf(size.x, size.y) * 0.56, paper[1])
