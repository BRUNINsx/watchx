class_name Placard
extends CanvasLayer
## Placa de diálogo sobre qualquer tela. `confirm` e `tell` esperam a resposta;
## quem precisa de mais (lista, perguntas) monta com `make` e ouve `answered`.

signal answered(id: Variant)

## A placa da frente. Guarda o foco e responde ao "voltar".
static var top: Placard

## O que o "voltar" responde; null = a pessoa precisa escolher um botão.
var on_back: Variant = null
var extra := Ui.col(10)
var _under: Placard
var _came_from: Control
var _buttons: Array[Button] = []
var _main := 0


## Pergunta de duas saídas. Devolve true só no botão `yes`.
static func confirm(host: Node, heading: String, text: String, yes: String, paper := "go", no := "Cancelar") -> bool:
	var p := make(heading, text, [[false, no, ""], [true, yes, paper]], 0 if paper == "stop" else 1)
	p.on_back = false
	p.show_on(host)
	return await p.answered


static func tell(host: Node, heading: String, text: String, ok := "Entendi") -> void:
	var p := make(heading, text, [[true, ok, "go"]])
	p.on_back = true
	p.show_on(host)
	await p.answered


## `options`: [[id, texto, papel], ...]. `main`: índice do que recebe o foco.
static func make(heading: String, text: String, options: Array, main := 0, width := 660.0) -> Placard:
	var p := Placard.new()
	p.layer = 60
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p._main = main
	p._compose(heading, text, options, width)
	return p


func _compose(heading: String, text: String, options: Array, width: float) -> void:
	var shade := ColorRect.new()
	shade.color = Color(Ui.NIGHT, 0.7)
	shade.theme = PlateTheme.shared()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(middle)
	var made := Ui.panel(SignBox.make(Ui.WHITE, Ui.BLACK, 16, 6, 4).margin(30), 16)
	made[0].custom_minimum_size.x = width
	middle.add_child(made[0])
	var c: VBoxContainer = made[1]
	if not heading.is_empty():
		c.add_child(Ui.flow(Ui.title(heading)))
	if not text.is_empty():
		c.add_child(Ui.para(text))
	c.add_child(extra)
	c.add_child(_answers(options, width - 60.0))


## Lado a lado quando todos os textos cabem; senão, um embaixo do outro.
func _answers(options: Array, room: float) -> Container:
	var need := 0.0
	for o: Array in options:
		need = maxf(need, Ui.font().get_string_size(o[1], HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.T_ACTION).x + 56.0)
	var beside := need * options.size() + 12.0 * (options.size() - 1) <= room
	var box: BoxContainer = Ui.row(12) if beside else Ui.col(10)
	for o: Array in options:
		var b := Ui.button(o[1], o[2], Vector2(0, Ui.TOUCH))
		Ui.wide(b)
		if not beside:
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(answer.bind(o[0]))
		box.add_child(b)
		_buttons.append(b)
	return box


func show_on(host: Node) -> void:
	extra.visible = extra.get_child_count() > 0
	_under = top
	top = self
	host.add_child(self)
	_came_from = get_viewport().gui_get_focus_owner()
	get_viewport().gui_focus_changed.connect(_hold_focus)
	if _came_from or Controls.using_gamepad:
		_buttons[_main].grab_focus()


func answer(id: Variant) -> void:
	if top != self:
		return
	top = _under
	hide()
	get_viewport().gui_focus_changed.disconnect(_hold_focus)
	if is_instance_valid(_came_from) and _came_from.is_inside_tree():
		_came_from.grab_focus()
	queue_free()
	answered.emit(id)


func go_back() -> void:
	if on_back != null:
		answer(on_back)


## O foco não passa para a tela de trás.
func _hold_focus(c: Control) -> void:
	if top == self and not is_ancestor_of(c):
		_buttons[_main].grab_focus.call_deferred()


func _input(event: InputEvent) -> void:
	if top != self:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()
	elif get_viewport().gui_get_focus_owner() == null and MainMenu.is_nav(event):
		get_viewport().set_input_as_handled()
		_buttons[_main].grab_focus()


func _exit_tree() -> void:
	if top == self:
		top = _under
