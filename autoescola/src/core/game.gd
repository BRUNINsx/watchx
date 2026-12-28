extends Node
## Troca de telas e sessões. As telas ficam em src/ui e as sessões de direção em
## src/school/session.gd. Ninguém mais chama change_scene.

enum Mode { MENU, SESSION, PAUSED }

const MENU_SCENE := "res://src/ui/menu.tscn"
const FADE := 0.25

var mode := Mode.MENU
var session: Session
## Relatório da última sessão: o menu abre a tela de resultado quando não é vazio.
var last_report: Dictionary = {}
var last_config: Dictionary = {}
var _veil: ColorRect
var _wait_text: Label              ## O que está sendo carregado, sobre a tela escura.
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = 100
	_veil = ColorRect.new()
	_veil.color = Color(0.06, 0.09, 0.12)
	_veil.modulate.a = 0.0
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wait_text = Ui.label("", 30, Color.WHITE)
	_wait_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wait_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wait_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.add_child(_wait_text)
	layer.add_child(_veil)
	add_child(layer)


## cfg: {kind: aula|simulado|exame|livre, cat, vehicle, map, lesson?, route?, spot?,
##       climate (id de Climate.PRESETS), traffic 0..1, peds 0..1, sandbox?}
func start_session(cfg: Dictionary) -> void:
	if _busy:
		return
	_busy = true
	last_config = cfg.duplicate(true)
	last_report = {}
	_wait_text.text = "Carregando %s…" % Catalog.get_def("maps", cfg.get("map", "")).get("name", "")
	await _fade(1.0)
	_clear()
	session = Session.new()
	session.name = "Session"
	session.config = cfg
	get_tree().root.add_child(session)
	get_tree().current_scene = session
	await session.build()
	if cfg.kind == "exame":
		ExamJournal.new().setup(session)
	mode = Mode.SESSION
	_busy = false
	Events.session_started.emit(session)
	await _fade(0.0)
	if session:
		session.begin()


## Fim da sessão. Relatório vazio = saiu sem terminar.
func finish_session(report: Dictionary) -> void:
	if session == null or _busy:
		return
	_busy = true
	last_report = report
	_wait_text.text = ""
	Student.hold_exam({})
	if not report.is_empty():
		Student.record_session(report)
		Events.session_finished.emit(report)
	set_paused(false)
	await _fade(1.0)
	_clear()
	mode = Mode.MENU
	get_tree().root.add_child(_menu())
	_busy = false
	await _fade(0.0)


func restart_session() -> void:
	set_paused(false)
	start_session(last_config)


func goto_menu() -> void:
	if session:
		finish_session({})
		return
	_clear()
	mode = Mode.MENU
	get_tree().root.add_child(_menu())


func set_paused(on: bool) -> void:
	if session == null:
		return
	get_tree().paused = on
	mode = Mode.PAUSED if on else Mode.SESSION
	if on:
		Controls.release_all()


func _menu() -> Node:
	var m: Node = load(MENU_SCENE).instantiate()
	(func() -> void: get_tree().current_scene = m).call_deferred()
	return m


func _clear() -> void:
	Controls.release_all()
	var cur := get_tree().current_scene
	if cur:
		cur.free()
	session = null


func _fade(to: float) -> void:
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP if to > 0.5 else Control.MOUSE_FILTER_IGNORE
	if DisplayServer.get_name() == "headless":
		_veil.modulate.a = to
		await get_tree().process_frame   # Quem pediu a troca pode ser a própria sessão: ela termina o quadro antes de sair.
		return
	var t := create_tween()
	t.tween_property(_veil, "modulate:a", to, FADE)
	await t.finished


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and mode == Mode.SESSION:
		set_paused(true)
