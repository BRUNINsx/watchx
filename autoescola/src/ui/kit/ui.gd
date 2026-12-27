class_name Ui
## Identidade visual: a sinalização viária brasileira. Cada cor tem na tela o papel
## que tem na rua, e as telas só escolhem o papel, nunca a cor.
##   verde = caminho (indicação)      azul = serviço        marrom = passeio (modo livre)
##   amarelo = atenção                vermelho = proibido   laranja = obra
## Letra: Overpass, derivada da Highway Gothic das placas.

const GREEN := Color("00694b")
const YELLOW := Color("ffc20e")
const BLUE := Color("0a4ea0")
const RED := Color("c1121f")
const BROWN := Color("6e4424")
const ORANGE := Color("d85f00")
const BLACK := Color("17191b")
const WHITE := Color("ffffff")
const GROUND := Color("dde3e0")        ## Fundo das telas: concreto claro.
const STEEL := Color("c3ccc8")         ## Traço, trilho, desligado.
const MUTED := Color("4d5753")         ## Texto secundário no claro.
const NIGHT := Color("14191c")         ## Painéis sobre o jogo.
const HAZE := Color("c6d2cd")          ## Texto secundário no escuro.

## Papel de placa -> [fundo, letra e filete].
const PAPERS := {"": [WHITE, BLACK], "go": [GREEN, WHITE], "warn": [YELLOW, BLACK], "stop": [RED, WHITE], "info": [BLUE, WHITE],
	"tour": [BROWN, WHITE], "work": [ORANGE, WHITE], "night": [NIGHT, WHITE]}

## Tamanhos em px da base 1280x720. No celular, 1 px vale perto de 0,57 dp.
const T_TITLE := 38
const T_HEAD := 29
const T_ACTION := 25
const T_BODY := 22
const T_NOTE := 19
const TOUCH := 84                      ## 48 dp.

static var _faces := {}
static var _pictures := {}


static func font(weight := 700) -> Font:
	if not _faces.has(weight):
		var face := FontVariation.new()
		face.base_font = load("res://assets/fonts/overpass-%d.woff2" % weight)
		# A Overpass assenta alta na linha: desce para o centro óptico.
		face.spacing_top = 3
		face.spacing_bottom = -3
		_faces[weight] = face
	return _faces[weight]


## Folha lisa: cartão, faixa, etiqueta.
static func sheet(color := WHITE, corner := 8, margin := 20) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	for i in 4:
		box.set_corner_radius(i, corner)
		box.set_content_margin(i, margin)
	return box


# --- Botões -------------------------------------------------------------------------

## Botão em forma de placa. `paper` é uma chave de PAPERS; o tema tem uma variação
## por papel (ver PlateTheme).
static func button(text: String, paper := "", floor_size := Vector2(180, TOUCH), tight := false) -> Button:
	var b := Button.new()
	b.theme = PlateTheme.shared()
	b.text = text
	b.custom_minimum_size = floor_size
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Deixa o gesto chegar à lista: arrastar em cima de um botão também rola.
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	paint(b, paper, tight)
	b.pressed.connect(func() -> void: Sfx.ui(&"tap"))
	return b


static func paint(b: Button, paper: String, tight := false) -> void:
	b.theme_type_variation = PlateTheme.variation(paper, tight)


## Só pictograma; `spoken` é o nome para leitor de tela.
static func icon_button(picture: String, spoken: String, paper := "", side := float(TOUCH)) -> Button:
	var b := button("", paper, Vector2(side, side))
	b.accessibility_name = spoken
	var art := icon(picture, side * 0.46, PAPERS[paper][1])
	art.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	art.name = "Art"
	b.add_child(art)
	return b


## Troca o pictograma e o papel de um `icon_button`.
static func swap(b: Button, picture: String, paper: String) -> void:
	paint(b, paper)
	var art: TextureRect = b.get_node("Art")
	art.texture = picture_of(picture)
	art.modulate = PAPERS[paper][1]


## Pictograma antes do texto.
static func mark(b: Button, picture: String, side := 32) -> Button:
	b.icon = picture_of(picture)
	b.add_theme_constant_override(&"icon_max_width", side)
	return b


# --- Texto e figuras ----------------------------------------------------------------

static func label(text: String, px := T_BODY, color := BLACK, weight := 700) -> Label:
	var look := LabelSettings.new()
	look.font = font(weight)
	look.font_size = px
	look.font_color = color
	look.line_spacing = -3.0 if weight == 900 else 1.0
	var l := Label.new()
	l.text = text
	l.label_settings = look
	return l


static func title(text: String, px := T_HEAD, color := BLACK) -> Label:
	return label(text, px, color, 900)


## Texto que ocupa a largura do pai e quebra linha.
static func para(text: String, px := T_BODY, color := BLACK, weight := 500) -> Label:
	return flow(label(text, px, color, weight))


static func flow(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return wide(l)


## Toma a largura que sobrar no pai.
static func wide(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func centered(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## Em cache porque `_draw` não segura a textura que usa.
static func picture_of(picture: String) -> Texture2D:
	if not _pictures.has(picture):
		var file := "res://assets/ui/icons/%s.svg" % picture
		if not ResourceLoader.exists(file):
			push_warning("Ui: pictograma '%s' não existe" % picture)
			file = "res://assets/ui/icons/sign.svg"
		_pictures[picture] = load(file)
	return _pictures[picture]


static func icon(picture: String, side := 32.0, color := BLACK) -> TextureRect:
	var t := TextureRect.new()
	t.texture = picture_of(picture)
	t.modulate = color
	t.custom_minimum_size = Vector2.ONE * side
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return center(t)


## Não estica dentro do pai.
static func center(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


## Pictograma numa chapinha da cor da área.
static func badge(picture: String, color: Color, side := 56.0) -> PanelContainer:
	var made := panel(sheet(color, 7, int(side * 0.17)), 0)
	made[1].add_child(icon(picture, side * 0.66, BLACK if color == YELLOW else WHITE))
	made[0].mouse_filter = Control.MOUSE_FILTER_IGNORE
	return center(made[0])


# --- Arranjo ------------------------------------------------------------------------

static func col(gap := 14) -> VBoxContainer:
	return _spaced(VBoxContainer.new(), gap)


static func row(gap := 14) -> HBoxContainer:
	return _spaced(HBoxContainer.new(), gap)


static func _spaced(b: BoxContainer, gap: int) -> BoxContainer:
	b.add_theme_constant_override(&"separation", gap)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


## Respiro em volta de `content`, na ordem esquerda, cima, direita, baixo.
static func pad(content: Control, left := 0, up := 0, right := 0, down := 0) -> MarginContainer:
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sides := {&"margin_left": left, &"margin_top": up, &"margin_right": right, &"margin_bottom": down}
	for s: StringName in sides:
		m.add_theme_constant_override(s, sides[s])
	m.add_child(content)
	return m


## Vazio que empurra os vizinhos para as pontas.
static func push(vertical := false) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set(&"size_flags_vertical" if vertical else &"size_flags_horizontal", Control.SIZE_EXPAND_FILL)
	return c


## Painel com uma coluna dentro: [painel, coluna].
static func panel(box: StyleBox, gap := 10) -> Array:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override(&"panel", box)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var c := col(gap)
	p.add_child(c)
	return [p, c]


static func clear(node: Node) -> void:
	for c: Node in node.get_children():
		node.remove_child(c)
		c.queue_free()
