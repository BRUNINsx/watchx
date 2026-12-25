class_name SandboxCatalog
extends SandboxDrawer
## Catálogo: objetos, veículos e pessoas, por categoria e com busca. Escolher
## fecha a gaveta e deixa o item na mira.

const CATEGORIES := {
	"construcao": "Construção", "rampas": "Rampas", "obstaculos": "Obstáculos", "destrutiveis": "Destrutíveis",
	"decoracao": "Decoração", "mecanismos": "Mecanismos", "veiculos": "Veículos", "pessoas": "Pessoas",
}
const COLUMNS := 4

## Sobrevivem entre aberturas da gaveta.
static var _category := ""

var _items: Array[Dictionary] = []
var _cards: Array[SandboxCard] = []
var _search: LineEdit
var _scroll: ScrollContainer
var _grid := GridContainer.new()
var _empty: Label


func _init() -> void:
	title = "Catálogo"


func _build() -> void:
	_collect()
	_search = make_field("Buscar: caixa, rampa, compacto...")
	_search.text_changed.connect(func(_t: String) -> void: _filter())
	body.add_child(_search)
	_build_tabs()
	_scroll = make_scroll()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_scroll.add_child(_grid)
	body.add_child(_scroll)
	_empty = UiKit.label("Nada com esse nome", 20, UiKit.MUTED)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_empty)
	body.add_child(_capacity())
	var current := SandboxModels.key_of((mode.tools["spawn"] as ToolSpawn).item)
	for item: Dictionary in _items:
		var card := SandboxCard.new()
		card.setup(item)
		card.lit = SandboxModels.key_of(item) == current
		card.pressed.connect(_choose.bind(item))
		_grid.add_child(card)
		_cards.append(card)
	mode.models.thumb_ready.connect(_on_thumb)
	_scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _request_visible())
	_filter()


func _exit_tree() -> void:
	mode.models.drop_queue()


func _collect() -> void:
	for def: Dictionary in Catalog.all("props"):
		if def.get("hidden", false):
			continue
		_items.append({"kind": "prop", "id": def.id, "name": def.get("name", def.id), "category": def.get("category", "construcao")})
	for def: Dictionary in Catalog.all("vehicles"):
		_items.append({"kind": "vehicle", "id": def.id, "name": def.get("name", def.id), "category": "veiculos"})
	for person: Dictionary in SandboxLooks.PEOPLE:
		_items.append({"kind": "actor", "id": person.id, "name": person.name, "category": "pessoas"})


## Só as categorias que têm conteúdo; a tabela pode trazer novas.
func _build_tabs() -> void:
	var tabs := [["", "Tudo"]]
	for key: String in CATEGORIES:
		if _items.any(func(i: Dictionary) -> bool: return i.category == key):
			tabs.append([key, CATEGORIES[key]])
	for item: Dictionary in _items:
		if not CATEGORIES.has(item.category) and not tabs.any(func(t: Array) -> bool: return t[0] == item.category):
			tabs.append([item.category, String(item.category).capitalize()])
	if not tabs.any(func(t: Array) -> bool: return t[0] == _category):
		_category = ""
	var strip := ScrollContainer.new()
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	strip.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	strip.scroll_deadzone = 12
	strip.custom_minimum_size.y = 64
	var row := make_choice(tabs, _category, func(id: String) -> void:
		_category = id
		_filter())
	for b: SandboxButton in row.get_children():
		b.fit_width(24.0)
	strip.add_child(row)
	body.add_child(strip)


func _capacity() -> Label:
	var used := mode.world.body_count()
	var limit := Quality.body_limit()
	var l := UiKit.label("%d de %d corpos em uso  ·  %d de %d personagens" % [used, limit, mode.world.count("actor"), Quality.ragdoll_limit()],
			18, UiKit.RED if used >= limit else UiKit.MUTED)
	return l


func _filter() -> void:
	var words := plain(_search.text).split(" ", false)
	var shown := 0
	for card: SandboxCard in _cards:
		var name_text := plain(card.item.name + " " + CATEGORIES.get(card.item.category, ""))
		var ok: bool = _category.is_empty() or not words.is_empty() or card.item.category == _category
		for w: String in words:
			ok = ok and w in name_text
		card.visible = ok
		shown += int(ok)
	_empty.visible = shown == 0
	_scroll.visible = shown > 0
	_scroll.scroll_vertical = 0
	_request_visible.call_deferred()


## Sem acento nem maiúscula: "vei" acha "Veículo".
static func plain(text: String) -> String:
	var out := text.to_lower()
	for pair: Array in [["áàâã", "a"], ["éê", "e"], ["í", "i"], ["óôõ", "o"], ["úü", "u"], ["ç", "c"]]:
		for ch: String in pair[0]:
			out = out.replace(ch, pair[1])
	return out


## Pede miniatura só do que está à vista.
func _request_visible() -> void:
	if not is_inside_tree():
		return
	mode.models.drop_queue()
	var window := _scroll.get_global_rect().grow(SandboxCard.SIZE.y)
	for card: SandboxCard in _cards:
		if card.visible and card.texture == null and window.intersects(card.get_global_rect()):
			var t := mode.models.thumb(card.item)
			if t:
				card.set_texture(t)


func _on_thumb(key: String, texture: Texture2D) -> void:
	for card: SandboxCard in _cards:
		if SandboxModels.key_of(card.item) == key:
			card.set_texture(texture)


func _choose(item: Dictionary) -> void:
	mode.choose_item(item)
	close()
