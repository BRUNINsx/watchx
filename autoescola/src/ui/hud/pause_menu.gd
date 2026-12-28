class_name PauseMenu
extends CanvasLayer
## Pausa: continuar, câmera, ajustes, recomeçar e sair.

signal resumed()

var session: Session
var _body := Control.new()
var _first: Button                 ## Por onde o foco entra.


static func open(host: Node, s: Session) -> PauseMenu:
	var p := PauseMenu.new()
	p.session = s
	p.layer = 40
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(p)
	return p


func _ready() -> void:
	Input.emulate_mouse_from_touch = true     # As réguas dos ajustes precisam.
	var back := ColorRect.new()
	back.color = Color(Ui.NIGHT, 0.82)
	back.theme = PlateTheme.shared()
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var frame := ScreenFrame.make()
	back.add_child(frame)
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_body)
	show_home()


func _exit_tree() -> void:
	Input.emulate_mouse_from_touch = false


func show_home() -> void:
	Ui.clear(_body)
	var c := Ui.col(12)
	c.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.grow_vertical = Control.GROW_DIRECTION_BOTH
	c.custom_minimum_size.x = 480
	_body.add_child(c)
	c.add_child(Ui.centered(Ui.title("Pausa", 44, Ui.WHITE)))
	_first = null
	for o: Array in [["Continuar", "tocar", "go", resume], ["Trocar a câmera", "camera", "", _camera], ["Configurações", "config", "", show_settings],
			["Recomeçar", "reiniciar", "", _restart], ["Sair", "sair", "stop", leave]]:
		var b := Ui.mark(Ui.button(o[0], o[2]), o[1])
		b.pressed.connect(o[3])
		c.add_child(b)
		_first = _first if _first else b
	if Controls.using_gamepad:
		_first.grab_focus()


func show_settings() -> void:
	Ui.clear(_body)
	var c := Ui.col(8)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.add_child(c)
	var b := Ui.mark(Ui.button("Voltar à pausa", ""), "voltar")
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(show_home)
	c.add_child(b)
	_first = b
	if Controls.using_gamepad:
		b.grab_focus()
	var p := SettingsPanel.make("controls", self, false)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.add_child(p)


func resume() -> void:
	resumed.emit()
	queue_free()


func _camera() -> void:
	session.camera.next_view()
	resume()


func _restart() -> void:
	if session.config.kind == "exame":
		# Refazer a prova oficial de graça seria um atalho: só por novo agendamento.
		await Placard.tell(self, "O exame não recomeça", "Para tentar de novo, saia e marque outra data.")
	elif await Placard.confirm(self, "Recomeçar?", "O que você fez nesta sessão não é registrado.", "Recomeçar"):
		Game.restart_session()


func leave() -> void:
	var text := "Esta sessão não será registrada."
	if session.config.kind == "exame" and session.law.enabled:
		text = "A prova para aqui: até %d pontos, conta como não concluída; acima disso, como reprovação." % Law.max_points(Student.state_id())
	elif session.config.kind == "simulado" and session.law.enabled:
		text = "O simulado termina aqui e o relatório mostra o que foi anotado."
	if await Placard.confirm(self, "Sair agora?", text, "Sair", "stop", "Ficar"):
		Game.set_paused(false)
		session.mode.quit()


## Pelo teclado, a primeira seta mostra onde o foco está.
func _input(event: InputEvent) -> void:
	if not Placard.top and get_viewport().gui_get_focus_owner() == null and MainMenu.is_nav(event):
		get_viewport().set_input_as_handled()
		_first.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		resume()
