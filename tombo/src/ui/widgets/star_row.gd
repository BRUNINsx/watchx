class_name StarRow
extends HBoxContainer
## Três estrelas. `reveal` carimba uma por vez (tela de resultado).

var _icons: Array[TextureRect] = []
var _count := 0
var _empty := Color(UiKit.PAPER, 0.35)


func _init(side := 28.0, count := 0, on_paper := false, gap := 4) -> void:
	add_theme_constant_override("separation", gap)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 3:
		var t := UiKit.icon("estrela_vazia", side, _empty)
		_icons.append(t)
		add_child(t)
	set_count(count, on_paper)


func set_count(count: int, on_paper := false) -> void:
	_count = count
	_empty = Color(UiKit.INK if on_paper else UiKit.PAPER, 0.35)
	for i in 3:
		var on := i < count
		_icons[i].texture = UiKit.tex("estrela" if on else "estrela_vazia")
		_icons[i].modulate = (UiKit.INK if on_paper else UiKit.YELLOW) if on else _empty


## Mesma contagem, cores para fundo claro ou escuro.
func set_on_paper(on: bool) -> void:
	set_count(_count, on)


func reveal(count: int, step := 0.32) -> void:
	for i in mini(count, 3):
		var t := _icons[i]
		var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale()
		tw.tween_interval(step * i)
		tw.tween_callback(func() -> void:
			t.texture = UiKit.tex("estrela")
			t.modulate = UiKit.YELLOW
			t.offset_transform_enabled = true
			t.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
			t.offset_transform_scale = Vector2.ONE * 2.2
			t.offset_transform_rotation = -0.5
			Sfx.ui("ui_star"))
		tw.tween_property(t, "offset_transform_scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(t, "offset_transform_rotation", 0.0, 0.18)
