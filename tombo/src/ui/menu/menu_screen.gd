class_name MenuScreen
extends Control
## Base das telas do menu. Cada tela monta os próprios controles em `build()` e
## diz ao cenário o que enquadrar. O cabeçalho (voltar, título, saldo) é do menu.

var menu: MainMenu
var args: Dictionary = {}

var _slab: Control


func title() -> String:
	return ""


## Enquadramento do cenário 3D: home, vehicle, actor, wall, yard.
func view() -> StringName:
	return &"home"


func build() -> void:
	pass


func first_focus() -> Control:
	return UiKit.first_button(self)


## Devolve true se a tela tratou o "voltar" sozinha.
func back() -> bool:
	return false


func stage() -> MenuStage:
	return menu.stage


## Chapa lateral presa à esquerda, de cima a baixo. `bottom`: altura que a ação
## principal ocupa embaixo, para o assunto 3D subir. Devolve a coluna de conteúdo.
func side_slab(width: float, padding := 18, bottom := 0.0) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.panel_box(UiKit.INK, 0.9, padding))
	panel.anchor_bottom = 1.0
	panel.offset_right = width
	add_child(panel)
	_slab = panel
	var col := UiKit.box(true, 12) as VBoxContainer
	panel.add_child(col)
	stage().set_free(width + 24.0, 0.0, bottom)
	return col


## Lista rolável que ocupa o resto da coluna. Devolve o miolo.
func scroll_into(parent: Control, gap := 8) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.follow_focus = true
	sc.scroll_deadzone = 10
	parent.add_child(sc)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	# Folga para o anel de foco e para a barra de rolagem não tocarem o conteúdo.
	margin.add_theme_constant_override("margin_left", 4)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_bottom", 8)
	sc.add_child(margin)
	var col := UiKit.box(true, gap) as VBoxContainer
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(col)
	return col


## Coluna ancorada no canto inferior direito, para a ação principal da tela.
func action_corner(width: float) -> VBoxContainer:
	var col := UiKit.box(true, 12) as VBoxContainer
	col.alignment = BoxContainer.ALIGNMENT_END
	col.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	col.offset_left = -width
	col.offset_top = -10
	col.grow_vertical = Control.GROW_DIRECTION_BEGIN
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	return col


## Aviso para lista vazia: diz o que fazer, não só que está vazio.
func empty_note(parent: Control, text: String) -> void:
	var l := UiKit.paragraph(text, UiKit.T_BODY, UiKit.MUTED)
	parent.add_child(l)


## Compra com confirmação visual. Devolve se comprou.
func try_buy(kind: String, id: String) -> bool:
	if Profile.buy(kind, id):
		Sfx.ui("ui_buy")
		Controls.vibrate(25)
		stage().celebrate()
		return true
	Sfx.ui("ui_error")
	return false


## Texto e estado do botão de compra: diz quanto falta quando o saldo não dá.
static func price_button(price: int, verb := "Comprar") -> Button:
	var b := UiKit.button("%s por %s" % [verb, UiKit.money(price)], "primary", Vector2(260, 76))
	if Profile.money() < price:
		b.disabled = true
		b.text = "Faltam %s" % UiKit.money(price - Profile.money())
	return b
