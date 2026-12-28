class_name MainMenu
extends Control
## Casca do menu: fundo, faixa do cabeçalho e a tela da vez. O caminho percorrido é
## uma lista de paradas {id, args}; a última é a que está na tela.

const PAGES := {
	"signup": "signup", "home": "home", "school": "school", "calendar": "calendar", "documents": "documents",
	"lessons": "lessons", "theory": "theory", "reader": "theory_reader", "library": "infraction_library", "quiz": "quiz",
	"practice": "practice", "report": "report", "history": "history", "free": "free_mode", "garage": "garage",
	"settings": "settings", "about": "about",
}
const BAND := 100.0

signal opened(id: String)

var page: Page
var trail: Array[Dictionary] = []
var cat := ""                      ## Categoria que o aluno está olhando.
var ground := ColorRect.new()
var _band := ColorRect.new()
var _frame := ScreenFrame.make()
var _head := Ui.row(16)
var _title := Ui.title("", Ui.T_TITLE, Ui.WHITE)
var _day := Ui.label("", Ui.T_BODY, Ui.WHITE)
var _slot := Control.new()
## A navegação por foco só aparece para quem usa teclas ou controle.
var _keys := false


func _ready() -> void:
	# As réguas do Godot só ouvem o mouse; na direção o HUD desliga de novo.
	Input.emulate_mouse_from_touch = true
	theme = PlateTheme.shared()
	cat = NextStep.current_cat()
	_shell()
	if not Student.created():
		restart("signup")
		return
	restart("home")
	if Game.last_report.is_empty():
		Game.last_report = Student.settle_exam()   # Prova que o aparelho interrompeu.
	if not Game.last_report.is_empty():
		open("report", {"report": Game.last_report})
		Game.last_report = {}


func _shell() -> void:
	for bg: ColorRect in [ground, _band]:
		bg.mouse_filter = MOUSE_FILTER_IGNORE
		bg.anchor_right = 1.0
		add_child(bg)
	ground.color = Ui.GROUND
	ground.anchor_bottom = 1.0
	add_child(_frame)
	_head.anchor_right = 1.0
	_head.offset_bottom = Ui.TOUCH
	_frame.add_child(_head)
	var b := Ui.icon_button("voltar", "Voltar")
	b.pressed.connect(back)
	_head.add_child(b)
	_title.clip_text = true
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	for c: Control in [_title, Ui.icon("calendario", 30, Ui.WHITE), _day]:
		c.size_flags_vertical = SIZE_SHRINK_CENTER
		_head.add_child(c)
	_slot.mouse_filter = MOUSE_FILTER_IGNORE
	_slot.anchor_right = 1.0
	_slot.anchor_bottom = 1.0
	_frame.add_child(_slot)
	Events.student_changed.connect(_stamp_day)
	_stamp_day()


func _stamp_day() -> void:
	_day.text = Fmt.day(int(Student.d.day))


# --- Caminho ------------------------------------------------------------------------

func here() -> String:
	return "" if trail.is_empty() else String(trail[-1].id)


## Anda até `id`. Quem já estava no caminho não se repete: volta-se a ele.
func open(id: String, args := {}) -> void:
	for i in trail.size():
		if trail[i].id == id:
			trail.resize(i)
			break
	trail.append({"id": id, "args": args.duplicate()})   # A tela escreve neles; os atalhos são constantes.
	_mount()


func back() -> void:
	if Placard.top:
		Placard.top.go_back()
	elif page.leaving():
		return
	elif trail.size() > 1:
		trail.pop_back()
		_mount()
	elif await Placard.confirm(self, "Sair do jogo?", "O progresso já está salvo.", "Sair"):
		get_tree().quit()


func home() -> void:
	restart("home")


## Esquece o caminho e começa de `id`.
func restart(id: String) -> void:
	trail.clear()
	open(id)


## Remonta a tela da vez com os dados de agora. `args` null mantém os mesmos.
func refresh(args: Variant = null) -> void:
	if args != null:
		trail[-1].args = (args as Dictionary).duplicate()
	_mount()


func _mount() -> void:
	Ui.clear(_slot)
	page = load("res://src/ui/screens/%s.gd" % PAGES[here()]).new()
	page.menu = self
	page.args = trail[-1].args
	page.mouse_filter = MOUSE_FILTER_IGNORE
	page.anchor_right = 1.0
	page.anchor_bottom = 1.0
	var bare := page.bare()
	_head.visible = not bare
	_band.visible = not bare
	_band.color = page.tone()
	_band.offset_bottom = _frame.offset_top + BAND - 8.0
	_slot.offset_top = 0.0 if bare else BAND - 8.0
	_slot.add_child(page)
	page.compose()
	_title.text = page.title()
	if _keys or Controls.using_gamepad:
		_enter_focus.call_deferred()
	opened.emit(here())


## Começa uma sessão de direção.
func start(cfg: Dictionary) -> void:
	if SessionSetup.has_map(cfg.map):
		Game.start_session.call_deferred(cfg)   # O menu some no meio: sai antes daqui.
	else:
		Placard.tell(self, "Mapa não encontrado", "O arquivo do mapa %s não está nesta instalação." % Catalog.get_def("maps", cfg.map).get("name", cfg.map))


# --- Teclado e controle -------------------------------------------------------------

static func is_nav(event: InputEvent) -> bool:
	return [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"ui_focus_next"].any(func(a: StringName) -> bool: return event.is_action_pressed(a))


func _enter_focus() -> void:
	if Placard.top or not is_instance_valid(page):
		return
	var c := page.entry()
	if c == null:
		c = page.find_next_valid_focus()
	if c and c.is_visible_in_tree():
		c.grab_focus()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		_keys = false
	elif is_nav(event):
		_keys = true
		if get_viewport().gui_get_focus_owner() == null and not Placard.top:
			get_viewport().set_input_as_handled()
			_enter_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		back()
	elif event.is_action_pressed("ui_down", true) or event.is_action_pressed("ui_up", true):
		_scroll_text(1 if event.is_action_pressed("ui_down", true) else -1)


## A seta que não achou outro botão rola o texto: há páginas só de leitura.
func _scroll_text(way: int) -> void:
	for s: ScrollContainer in page.find_children("*", "ScrollContainer", true, false):
		var bar := s.get_v_scroll_bar()
		if s.is_visible_in_tree() and bar.max_value > bar.page:
			s.scroll_vertical += way * 120
			get_viewport().set_input_as_handled()
			return


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()
