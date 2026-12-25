extends Control
## Fundação: abre o passeio livre. O UI System substitui.


func _ready() -> void:
	theme = UiKit.theme()
	var b := UiKit.button("EXPLORAR", "primary")
	b.position = Vector2(80, 80)
	b.pressed.connect(func() -> void: Game.start_free("vila_tombo"))
	add_child(b)
