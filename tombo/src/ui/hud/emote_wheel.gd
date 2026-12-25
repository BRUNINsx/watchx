class_name EmoteWheel
extends Control
## Roda de emotes e poses. Dedo: tocar escolhe, segurar favorita. Controle:
## segure o botão, aponte com o analógico direito e solte; gatilhos trocam de
## página. O jogo continua correndo por baixo.

signal toggled(open: bool)

const SLOTS := 8
const R_OUT := 238.0
const R_IN := 92.0
const HOLD_TIME := 0.45
const KINDS := [["fav", "Favoritos", "estrela"], ["danca", "Danças", "danca"], ["gesto", "Gestos", "gesto"], ["pose", "Poses", "pose"], ["reacao", "Reações", "reacao"]]

var game: Gameplay
var kind := "danca"
var page := 0
var highlighted := -1

var _items: Array[Dictionary] = []
var _tabs: HBoxContainer
var _tab_buttons: Dictionary = {}
var _finger := -1
var _held := 0.0
var _favorited := false
var _by_stick := false
var _title: Font
var _body: Font


func _init() -> void:
	visible = false
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_title = load(UiKit.FONT_TITLE)
	_body = load(UiKit.FONT_BODY)


func _ready() -> void:
	_tabs = UiKit.box(false, 8) as HBoxContainer
	_tabs.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_tabs.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tabs.offset_top = 22
	add_child(_tabs)
	for k: Array in KINDS:
		var b := UiKit.button(k[1], "", Vector2(0, 66))
		UiKit.with_icon(b, k[2], 28)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(show_kind.bind(k[0]))
		_tabs.add_child(b)
		_tab_buttons[k[0]] = b


func is_open() -> bool:
	return visible


func open() -> void:
	if visible or Catalog.ids("emotes").is_empty():
		return
	if not (is_instance_valid(game.player) and game.control_target == game.player):
		return
	visible = true
	highlighted = -1
	_by_stick = Controls.using_gamepad
	_finger = -1
	var start := kind
	if _list(start).is_empty():
		start = "fav" if not _list("fav").is_empty() else String(Catalog.all("emotes")[0].get("kind", "danca"))
	show_kind(start)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.1)
	toggled.emit(true)


func close() -> void:
	if visible:
		visible = false
		toggled.emit(false)


func show_kind(k: String) -> void:
	kind = k
	page = 0
	for key: String in _tab_buttons:
		var b: Button = _tab_buttons[key]
		var on := key == k
		b.visible = key == "fav" or not _list(key).is_empty()
		b.add_theme_stylebox_override("normal", UiKit.panel_box(UiKit.PAPER if on else UiKit.INK, 1.0 if on else 0.85, 14))
		b.add_theme_color_override("font_color", UiKit.INK if on else UiKit.PAPER)
		b.add_theme_color_override("icon_normal_color", UiKit.INK if on else UiKit.PAPER)
	_load_page()


func pages() -> int:
	return maxi(ceili(_list(kind).size() / float(SLOTS)), 1)


func turn_page(step: int) -> void:
	page = posmod(page + step, pages())
	_load_page()


## Toca o emote do slot. Devolve se havia um.
func pick(slot: int) -> bool:
	if slot < 0 or slot >= _items.size():
		return false
	var id := String(_items[slot].id)
	Sfx.ui()
	close()
	game.player.play_emote(id)
	return true


func toggle_favorite(slot: int) -> void:
	if slot < 0 or slot >= _items.size():
		return
	Profile.toggle_favorite(_items[slot].id)
	Controls.vibrate(25)
	queue_redraw()


func _list(k: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if k == "fav":
		for id: String in Profile.data.favorites:
			if Catalog.has("emotes", id):
				out.append(Catalog.get_def("emotes", id))
		return out
	for def: Dictionary in Catalog.all("emotes"):
		if def.get("kind", "") == k:
			out.append(def)
	return out


func _load_page() -> void:
	_items = _list(kind).slice(page * SLOTS, (page + 1) * SLOTS)
	highlighted = -1
	queue_redraw()


# --- Entrada ------------------------------------------------------------------

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("emote_wheel"):
		if not visible:
			open()
		elif not pick(highlighted):
			close()
		return
	if not visible:
		return
	if Controls.using_gamepad:
		_stick(delta)
	if _finger >= 0 and not _favorited:
		_held += delta
		if _held >= HOLD_TIME and highlighted >= 0:
			_favorited = true
			toggle_favorite(highlighted)
		queue_redraw()


func _stick(delta: float) -> void:
	var v := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	# O analógico aponta a roda, não a câmera: desfaz o giro que ele somou.
	if v.length() > Controls.DEADZONE:
		Controls.add_look(-v * Controls.LOOK_STICK_SPEED * delta)
	if v.length() > 0.55:
		_highlight(slot_at(v.normalized() * (R_IN + 10.0)))
	if Input.is_action_just_pressed("veh_accel"):
		turn_page(1)
	elif Input.is_action_just_pressed("veh_brake"):
		turn_page(-1)
	if Input.is_action_just_released("emote_wheel") and highlighted >= 0:
		pick(highlighted)


func _highlight(slot: int) -> void:
	if slot != highlighted:
		highlighted = slot
		queue_redraw()


func center() -> Vector2:
	return Vector2(size.x * 0.5, minf(size.y * 0.5 + 44.0, size.y - R_OUT - 12.0))


## Slot no deslocamento dado a partir do centro; -1 fora do anel.
func slot_at(offset: Vector2) -> int:
	var d := offset.length()
	if d < R_IN or d > R_OUT + 20.0:
		return -1
	return posmod(roundi((offset.angle() + PI * 0.5) / (TAU / SLOTS)), SLOTS)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var off: Vector2 = event.position - center()
		if event.pressed and _finger < 0:
			_finger = event.index
			_held = 0.0
			_favorited = false
			_highlight(slot_at(off) if slot_at(off) < _items.size() else -1)
		elif not event.pressed and event.index == _finger:
			_finger = -1
			if _favorited or event.canceled:
				return
			if off.length() < R_IN:
				_tap_hub(off)
			elif slot_at(off) < 0:
				close()
			else:
				pick(highlighted)
		accept_event()
	elif event is InputEventScreenDrag and event.index == _finger:
		var s := slot_at(event.position - center())
		if s != highlighted:
			_held = 0.0
			_highlight(s if s < _items.size() else -1)
		accept_event()


## Miolo: metade esquerda volta a página, direita avança; página única fecha.
func _tap_hub(off: Vector2) -> void:
	if pages() > 1:
		turn_page(-1 if off.x < 0.0 else 1)
	else:
		close()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_RIGHT_STICK:
			toggle_favorite(highlighted)
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


# --- Desenho ------------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(UiKit.INK, 0.45))
	var c := center()
	for i in SLOTS:
		_draw_slot(c, i)
	_draw_hub(c)
	var tip := "Segure para favoritar" if not Controls.using_gamepad else "Solte para fazer. R3 favorita, LT e RT trocam a página"
	draw_string_outline(_body, Vector2(0, c.y + R_OUT + 8.0), "", HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, 6, UiKit.INK)
	draw_string_outline(_body, Vector2(c.x + R_OUT + 24.0, c.y + 6.0), tip, HORIZONTAL_ALIGNMENT_LEFT, size.x - c.x - R_OUT - 40.0, 18, 6, Color(UiKit.INK, 0.8))
	draw_string(_body, Vector2(c.x + R_OUT + 24.0, c.y + 6.0), tip, HORIZONTAL_ALIGNMENT_LEFT, size.x - c.x - R_OUT - 40.0, 18, UiKit.PAPER)


func _draw_slot(c: Vector2, i: int) -> void:
	var filled := i < _items.size()
	var on := i == highlighted and filled
	var mid := -PI * 0.5 + TAU / SLOTS * i
	var half := TAU / SLOTS * 0.5 - 0.018
	var r_out := R_OUT + (10.0 if on else 0.0)
	var pts := PackedVector2Array()
	for s in 11:
		pts.append(c + Vector2.from_angle(lerpf(mid - half, mid + half, s / 10.0)) * r_out)
	for s in 11:
		pts.append(c + Vector2.from_angle(lerpf(mid + half, mid - half, s / 10.0)) * R_IN)
	draw_colored_polygon(pts, UiKit.YELLOW if on else Color(UiKit.INK, 0.9 if filled else 0.55))
	if not filled:
		return
	var def := _items[i]
	var ink := UiKit.INK if on else UiKit.PAPER
	var at := c + Vector2.from_angle(mid) * (R_IN + R_OUT) * 0.5
	var icon_name := String(def.get("icon", ""))
	if icon_name.is_empty() or not ResourceLoader.exists(UiKit.ICON_PATH % icon_name):
		icon_name = String(def.get("kind", "emotes"))
	draw_texture_rect(UiKit.tex(icon_name), Rect2(at - Vector2(22, 38), Vector2(44, 44)), false, ink)
	var text := String(def.get("name", def.id))
	var px := 23
	while px > 15 and _title.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, 116, px).y > px * 2.7:
		px -= 1
	draw_multiline_string(_title, at + Vector2(-58, 26), text, HORIZONTAL_ALIGNMENT_CENTER, 116, px, 2, ink)
	if (Profile.data.favorites as Array).has(def.id):
		draw_texture_rect(UiKit.tex("estrela"), Rect2(c + Vector2.from_angle(mid) * (R_OUT - 22.0) - Vector2(11, 11), Vector2(22, 22)), false, UiKit.INK if on else UiKit.YELLOW)
	if on and _finger >= 0 and _held > 0.12 and not _favorited:
		draw_arc(c, r_out + 7.0, mid - half, lerpf(mid - half, mid + half, minf(_held / HOLD_TIME, 1.0)), 16, UiKit.PAPER, 7.0, true)


func _draw_hub(c: Vector2) -> void:
	draw_circle(c, R_IN - 8.0, Color(UiKit.INK, 0.94), true, -1.0, true)
	draw_arc(c, R_IN - 14.0, 0, TAU, 40, Color(UiKit.PAPER, 0.5), 3.0, true)
	if _items.is_empty():
		draw_multiline_string(_body, c + Vector2(-64, -22), "Segure um emote para guardar aqui", HORIZONTAL_ALIGNMENT_CENTER, 128, 18, 3, UiKit.PAPER)
		return
	if pages() > 1:
		draw_texture_rect(UiKit.tex("voltar"), Rect2(c + Vector2(-66, -18), Vector2(36, 36)), false, UiKit.PAPER)
		draw_texture_rect(UiKit.tex("avancar"), Rect2(c + Vector2(30, -18), Vector2(36, 36)), false, UiKit.PAPER)
		draw_string(_title, c + Vector2(-40, 11), "%d/%d" % [page + 1, pages()], HORIZONTAL_ALIGNMENT_CENTER, 80, 30, UiKit.PAPER)
	else:
		draw_texture_rect(UiKit.tex("fechar"), Rect2(c - Vector2(20, 20), Vector2(40, 40)), false, UiKit.PAPER)
