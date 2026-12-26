class_name TouchPads
extends Control
## Conjuntos de controles: a pé, no veículo e câmera livre. Só um fica à vista;
## trocar de conjunto solta tudo que o anterior segurava.

var group := ""
var controls: Dictionary = {}   # nome -> TouchControl

var _sets: Dictionary = {}      # conjunto -> Control
var _prompt := ""
var _down := false


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	for g: String in ["actor", "car", "fly"]:
		var holder := Control.new()
		holder.name = g.capitalize()
		holder.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.visible = false
		add_child(holder)
		_sets[g] = holder
		for id: String in TouchLayout.names(g):
			var c: TouchControl
			if TouchLayout.DEFS[id][7] == "stick":
				c = TouchStick.make(id, id == "steer_stick")
			else:
				c = TouchButton.make(id)
			holder.add_child(c)
			controls[id] = c
	resized.connect(arrange)
	Settings.changed.connect(func(key: String) -> void:
		if key.begins_with("controls/"):
			arrange())
	Controls.device_changed.connect(func(pad: bool) -> void: visible = not pad)
	var sprint := controls.sprint as TouchButton
	sprint.lit = Controls.sprinting
	Controls.sprint_changed.connect(sprint.set_lit)
	visible = not Controls.using_gamepad
	arrange()


func use(g: String) -> void:
	if g == group:
		return
	reset()
	group = g
	for key: String in _sets:
		(_sets[key] as Control).visible = key == g


func reset() -> void:
	for id: String in controls:
		(controls[id] as TouchControl).reset()


func arrange() -> void:
	for id: String in controls:
		(controls[id] as TouchControl).place(size)
	var mode := String(Settings.get_value("controls/steer_mode"))
	controls.steer_left.visible = mode == "buttons"
	controls.steer_right.visible = mode == "buttons"
	controls.steer_stick.visible = mode == "stick"
	_refresh_actor()


## Texto da ação por perto; vazio esconde o botão.
func set_prompt(text: String) -> void:
	_prompt = text
	(controls.interact as TouchButton).text = text
	_refresh_actor()


## Caído: só faz sentido levantar.
func set_down(down: bool) -> void:
	if down != _down:
		_down = down
		_refresh_actor()


func _refresh_actor() -> void:
	(controls.jump as TouchButton).icon_name = "levantar" if _down else "pular"
	for id: String in ["parkour", "crouch", "grab", "sprint", "ragdoll", "emote"]:
		(controls[id] as Control).visible = not _down
	(controls.interact as Control).visible = not _prompt.is_empty() and not _down
