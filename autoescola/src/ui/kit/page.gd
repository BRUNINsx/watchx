class_name Page
extends Control
## Uma tela do menu. A tela descreve o conteúdo em `compose()`; cabeçalho, caminho
## de volta e troca de tela são do menu.

var menu: MainMenu
var args: Dictionary = {}


func title() -> String:
	return ""


## Cor da faixa do cabeçalho, pelo tipo de lugar.
func tone() -> Color:
	return Ui.GREEN


## Sem cabeçalho: a tela desenha o próprio (início, cadastro).
func bare() -> bool:
	return false


func compose() -> void:
	pass


## Onde o foco do controle entra. null = primeiro botão da tela.
func entry() -> Control:
	return null


## "Voltar" tocado: true se a tela resolveu sozinha.
func leaving() -> bool:
	return false


func go(id: String, with := {}) -> void:
	menu.open(id, with)


## `box` do tamanho da tela.
func whole(box: Control) -> Control:
	box.anchor_right = 1.0
	box.anchor_bottom = 1.0
	add_child(box)
	return box


## Coluna rolável. Devolve onde pôr os itens.
static func roll(parent: Control, gap := 10) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	s.scroll_deadzone = 12
	s.size_flags_horizontal = SIZE_EXPAND_FILL
	s.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(s)
	var c := Ui.col(gap)
	var room := Ui.pad(c, 8, 8, 16, 12)
	room.size_flags_horizontal = SIZE_EXPAND_FILL
	s.add_child(room)
	return c


static func card(parent: Control, gap := 8, margin := 20) -> VBoxContainer:
	var made := Ui.panel(Ui.sheet(Ui.WHITE, 8, margin), gap)
	made[0].size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(made[0])
	return made[1]


## Faixa colorada com um recado curto.
static func notice(parent: Control, text: String, picture := "aviso", paper := "warn") -> void:
	var ink: Color = Ui.PAPERS[paper][1]
	var made := Ui.panel(Ui.sheet(Ui.PAPERS[paper][0], 8, 14), 0)
	parent.add_child(made[0])
	var r := Ui.row(14)
	made[1].add_child(r)
	r.add_child(Ui.icon(picture, 34, ink))
	var l := Ui.para(text, Ui.T_NOTE + 1, ink, 700)
	l.size_flags_vertical = SIZE_SHRINK_CENTER
	r.add_child(l)


## Nada para mostrar: diz o que falta fazer e leva até lá.
static func nothing_yet(parent: Control, text: String, action := "", do := Callable()) -> void:
	var c := card(parent, 18, 28)
	c.add_child(Ui.para(text))
	if not action.is_empty():
		var b := Ui.button(action, "go", Vector2(280, Ui.TOUCH))
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		b.pressed.connect(do)
		c.add_child(b)


func cat_choice(parent: Control, current: String, ids: Array, picked: Callable) -> void:
	var c := Choice.make(ids.map(func(id: String) -> Array: return [id, id, Fmt.cat_icon(id)]), current)
	c.size_flags_horizontal = SIZE_SHRINK_BEGIN
	for id: String in ids:
		c.cell(id).custom_minimum_size.x = 118
		c.cell(id).accessibility_name = "Categoria %s" % id
	c.changed.connect(func(id: String) -> void:
		menu.cat = id
		picked.call(id))
	parent.add_child(c)
