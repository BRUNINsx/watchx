class_name SandboxPalette
extends PanelContainer
## Modo livre, "Montar exercício": o que dá para pôr à frente do carro.

const ART := {"cone": "cone", "fila": "cone", "barreira": "barreira", "carro": "carro", "moto": "moto", "pessoa": "pedestre"}

var box: Sandbox
var _grid := GridContainer.new()
var _count := Ui.label("", 19, Ui.WHITE)


static func make(s: Sandbox) -> SandboxPalette:
	var p := SandboxPalette.new()
	p.box = s
	return p


func _ready() -> void:
	add_theme_stylebox_override(&"panel", SignBox.make(Ui.ORANGE, Ui.WHITE, 12, 4, 2.5).margin(12))
	var c := Ui.col(8)
	add_child(c)
	c.add_child(_count)
	_grid.columns = 2
	c.add_child(_grid)
	for i: Dictionary in Sandbox.ITEMS:
		_add(i.label, ART.get(i.id, "mais"), _place.bind(i.id))
	_add("Desfazer", "voltar", func() -> void:
		box.undo()
		_tell())
	_add("Limpar", "lixeira", _wipe)
	_tell()


func _add(text: String, picture: String, do: Callable) -> void:
	var b := Ui.mark(Ui.button(text, "", Vector2(186, Ui.TOUCH), true), picture, 28)
	b.add_theme_font_size_override(&"font_size", 19)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(do)
	_grid.add_child(b)


func _place(id: String) -> void:
	var why := box.place(id)
	if not why.is_empty():
		Events.toast.emit(why)
	_tell()


func _wipe() -> void:
	if box.count() > 0 and await Placard.confirm(get_parent(), "Limpar tudo?", "Os objetos montados neste mapa somem.", "Limpar", "stop"):
		box.clear()
		_tell()


func _tell() -> void:
	_count.text = "%d de %d objetos" % [box.count(), Sandbox.MAX_ITEMS]
