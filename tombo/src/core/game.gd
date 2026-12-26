extends Node
## Fluxo do jogo: menu, carregamento, partida e pausa. Quem quer iniciar algo
## chama start_*; quem quer consultar a partida usa Game.gameplay.

signal pause_changed(paused: bool)

enum Mode { MENU, CAREER, SANDBOX, FREE }

const MENU_SCENE := "res://src/ui/menu/main_menu.tscn"
const GAMEPLAY_SCENE := "res://scenes/gameplay.tscn"
const FADE_TIME := 0.25

var mode: Mode = Mode.MENU
## {map, vehicle, level, scene_slot}
var session: Dictionary = {}
var gameplay: Gameplay
## Tela que o menu deve abrir ao voltar da partida ("career", "sandbox"...).
var menu_screen := ""

var _fade: ColorRect
var _loading_label: Label
var _busy := false
## Pausa pedida durante o carregamento: vale quando a partida abrir.
var _pause_later := false
## No celular, perder o foco (chamada, barra de avisos) pausa.
var pause_on_focus_loss := OS.has_feature("mobile")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = true
	get_tree().quit_on_go_back = false
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(UiKit.INK, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	_loading_label = UiKit.label("", 28, UiKit.YELLOW, true)
	_loading_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_loading_label.position = Vector2(-320, -80)
	_fade.add_child(_loading_label)


func goto_menu(screen := "") -> void:
	menu_screen = screen
	mode = Mode.MENU
	session = {}
	await _change_scene(MENU_SCENE, [])


func start_free(map_id: String, vehicle_id := "") -> void:
	await _start(Mode.FREE, {"map": map_id, "vehicle": vehicle_id})


func start_level(level_id: String) -> void:
	var def := Catalog.get_def("levels", level_id)
	if def.is_empty():
		push_error("Game: fase desconhecida '%s'" % level_id)
		return
	await _start(Mode.CAREER, {"map": def.map, "level": level_id, "vehicle": def.get("vehicle", "")})


func start_sandbox(map_id: String, scene_slot := "") -> void:
	await _start(Mode.SANDBOX, {"map": map_id, "scene_slot": scene_slot, "vehicle": ""})


func is_playing() -> bool:
	return gameplay != null and is_instance_valid(gameplay)


func set_paused(paused: bool) -> void:
	if _busy:
		_pause_later = paused
		return
	if get_tree().paused == paused or mode == Mode.MENU:
		return
	Controls.release_all()
	get_tree().paused = paused
	pause_changed.emit(paused)


func restart() -> void:
	set_paused(false)
	if is_playing():
		gameplay.restart()


func _start(new_mode: Mode, new_session: Dictionary) -> void:
	mode = new_mode
	session = new_session
	if String(session.get("vehicle", "")).is_empty():
		session["vehicle"] = Profile.data.selected_vehicle
	var map_scene := String(Catalog.get_def("maps", session.map).get("scene", ""))
	var car := String(Catalog.get_def("vehicles", session.vehicle).get("model", ""))
	await _change_scene(GAMEPLAY_SCENE, [map_scene, car, Gameplay.HUD_SCENE, CharacterModel.SCENE, ActorAnimator.BASE_LIB, PropFactory.MODELS, DebrisPool.MODELS])


func _change_scene(path: String, needed: Array) -> void:
	if _busy:
		return
	_busy = true
	get_tree().paused = false
	Engine.time_scale = 1.0
	Controls.release_all()
	Controls.sprinting = false
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	await create_tween().tween_property(_fade, "color:a", 1.0, FADE_TIME).finished
	var held := await _load_all(needed)
	get_tree().change_scene_to_file(path)
	for i in 3:
		await get_tree().process_frame
	while is_playing() and not gameplay.is_ready:
		await get_tree().process_frame
	held.clear()
	if is_playing():
		await WarmUp.run(gameplay)
	_loading_label.text = ""
	_busy = false
	if _pause_later:
		_pause_later = false
		set_paused(true)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	create_tween().tween_property(_fade, "color:a", 0.0, FADE_TIME)


## Carrega em segundo plano para a tela não congelar. Devolve quem segura os
## recursos até a cena nova pegá-los.
func _load_all(paths: Array) -> Array[Resource]:
	var held: Array[Resource] = []
	var waiting := paths.filter(func(p: String) -> bool: return ResourceLoader.exists(p))
	for p: String in waiting:
		ResourceLoader.load_threaded_request(p)
	for i in waiting.size():
		var progress: Array = [0.0]
		while ResourceLoader.load_threaded_get_status(waiting[i], progress) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_loading_label.text = "CARREGANDO  %d%%" % int((i + float(progress[0])) / waiting.size() * 100.0)
			await get_tree().process_frame
		held.append(ResourceLoader.load_threaded_get(waiting[i]))
	return held


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or (what == NOTIFICATION_APPLICATION_FOCUS_OUT and pause_on_focus_loss):
		if mode != Mode.MENU:
			set_paused(true)
