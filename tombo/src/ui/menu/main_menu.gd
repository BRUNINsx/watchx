class_name MainMenu
extends Control
## Casca do menu: cenário 3D, cabeçalho e pilha de telas. Cada tela é um arquivo
## em `screens/`; aqui só se troca de uma para outra.

const SCREENS := {
	"home": "home_screen", "play": "play_screen", "career": "career_screen", "sandbox": "sandbox_screen",
	"garage": "garage_screen", "shop": "shop_screen", "character": "character_screen",
	"settings": "settings_screen", "stats": "stats_screen",
}
const HEADER_H := 72.0

signal screen_opened(id: String)

var stage: MenuStage
var screen: MenuScreen
var screen_id := ""

var _stack: Array[String] = []
var _safe: SafeArea
var _holder: Control
var _back: Button
var _title: Label
var _settings: Button
var _money: MoneyBadge


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage = MenuStage.new()
	stage.name = "Stage"
	add_child(stage)
	_build_shell()
	stage.show_vehicle(Profile.data.selected_vehicle)
	stage.show_actor(Profile.data.look)
	var wanted: String = Game.menu_screen
	Game.menu_screen = ""
	if SCREENS.has(wanted) and wanted != "home":
		_stack.append("home")
		open(wanted)
	else:
		open("home")


func _build_shell() -> void:
	var touch := StageTouch.new()
	touch.stage = stage
	add_child(touch)
	_safe = SafeArea.new(Vector2(28, 18))
	add_child(_safe)
	var col := UiKit.box(true, 14)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe.add_child(col)
	var header := UiKit.box(false, 16)
	header.custom_minimum_size.y = HEADER_H
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(header)
	_back = UiKit.icon_button("voltar", "Voltar", "", HEADER_H)
	_back.pressed.connect(back)
	header.add_child(_back)
	_title = UiKit.label("", UiKit.T_TITLE, UiKit.PAPER, true)
	_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_shadow(_title)
	header.add_child(_title)
	header.add_child(UiKit.spacer())
	var purse := PanelContainer.new()
	purse.add_theme_stylebox_override("panel", UiKit.panel_box(UiKit.INK, 0.85, 14))
	_money = MoneyBadge.new(34)
	purse.add_child(_money)
	header.add_child(purse)
	_settings = UiKit.icon_button("config", "Configurações", "", HEADER_H)
	_settings.pressed.connect(open.bind("settings"))
	header.add_child(_settings)
	_holder = Control.new()
	_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_holder)


func _shadow(l: Label) -> void:
	l.add_theme_color_override("font_shadow_color", Color(UiKit.INK, 0.8))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 10)


# --- Navegação ----------------------------------------------------------------

func open(id: String, args := {}) -> void:
	if not SCREENS.has(id) or id == screen_id:
		return
	if not screen_id.is_empty():
		_stack.erase(id)
		_stack.append(screen_id)
	_show(id, args)


func back() -> void:
	if Modal.current:
		Modal.current.cancel()
	elif screen and screen.back():
		pass
	elif _stack.is_empty():
		_ask_quit()
	else:
		_show(_stack.pop_back(), {})


## Remonta a tela atual (depois de comprar ou apagar o progresso).
func reload(args := {}) -> void:
	stage.show_vehicle(Profile.data.selected_vehicle)
	stage.show_actor(Profile.data.look)
	_show(screen_id, args)


func _show(id: String, args: Dictionary) -> void:
	if screen:
		_leave(screen)
	screen_id = id
	screen = (load("res://src/ui/menu/screens/%s.gd" % SCREENS[id]) as GDScript).new()
	screen.menu = self
	screen.args = args
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_holder.add_child(screen)
	stage.set_free(0.0, 0.0)
	screen.build()
	stage.view(screen.view())
	var home := id == "home"
	_back.visible = not home
	_title.text = screen.title()
	_settings.visible = id != "settings"
	screen.modulate.a = 0.0
	screen.offset_left = 28.0
	screen.offset_right = 28.0
	var t := screen.create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.tween_property(screen, "modulate:a", 1.0, 0.18)
	t.tween_property(screen, "offset_left", 0.0, 0.24)
	t.tween_property(screen, "offset_right", 0.0, 0.24)
	UiKit.focus(screen.first_focus())
	screen_opened.emit(id)


func _leave(old: MenuScreen) -> void:
	# Sai da árvore já: foco e toques vão direto para a tela nova.
	_holder.remove_child(old)
	old.queue_free()


func _ask_quit() -> void:
	if await Modal.ask(self, "Sair do jogo?", "Seu progresso já está salvo.", "Sair").closed:
		Profile.flush()
		get_tree().quit()


func _input(event: InputEvent) -> void:
	UiKit.track_navigation(event)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()


## Área livre do cenário: arrastar gira o carro ou o personagem.
class StageTouch extends Control:
	var stage: MenuStage

	func _init() -> void:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenDrag:
			stage.turn(event.relative.x * 0.008)

	func _process(_delta: float) -> void:
		stage.turn(Controls.consume_look().x * 0.6)
