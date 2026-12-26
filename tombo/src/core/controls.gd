extends Node
## Entrada unificada. Toque, teclado e controle Bluetooth alimentam as mesmas
## ações do InputMap; quem joga lê só `Input` e `Controls`.

signal device_changed(is_gamepad: bool)
## A corrida travada ligou ou desligou (o botão acende).
signal sprint_changed(on: bool)

## ação -> [teclas, botões de controle, eixos [eixo, sinal]]
const ACTIONS := {
	"move_forward": [[KEY_W, KEY_UP], [], [[JOY_AXIS_LEFT_Y, -1.0]]],
	"move_back": [[KEY_S, KEY_DOWN], [], [[JOY_AXIS_LEFT_Y, 1.0]]],
	"move_left": [[KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]]],
	"move_right": [[KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]]],
	"jump": [[KEY_SPACE], [JOY_BUTTON_A], []],
	"sprint": [[KEY_SHIFT], [JOY_BUTTON_LEFT_STICK], []],
	"walk": [[KEY_ALT], [], []],
	"crouch": [[KEY_CTRL, KEY_C], [JOY_BUTTON_B], []],
	"prone": [[KEY_Z], [], []],
	"parkour": [[KEY_F], [JOY_BUTTON_RIGHT_SHOULDER], []],
	"interact": [[KEY_E], [JOY_BUTTON_X], []],
	"grab": [[KEY_Q], [JOY_BUTTON_LEFT_SHOULDER], []],
	"ragdoll": [[KEY_G], [JOY_BUTTON_Y], []],
	"emote_wheel": [[KEY_T], [JOY_BUTTON_DPAD_UP], []],
	"veh_accel": [[KEY_W, KEY_UP], [], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]],
	"veh_brake": [[KEY_S, KEY_DOWN], [], [[JOY_AXIS_TRIGGER_LEFT, 1.0]]],
	"veh_handbrake": [[KEY_SPACE], [JOY_BUTTON_A], []],
	"veh_eject": [[KEY_G], [JOY_BUTTON_Y], []],
	"veh_horn": [[KEY_H], [JOY_BUTTON_LEFT_STICK], []],
	"camera_switch": [[KEY_V], [JOY_BUTTON_DPAD_RIGHT], []],
	"restart": [[KEY_R], [JOY_BUTTON_BACK], []],
	"pause": [[KEY_ESCAPE, KEY_P], [JOY_BUTTON_START], []],
	# Sandbox
	"tool_primary": [[KEY_X], [JOY_BUTTON_RIGHT_SHOULDER], []],
	"tool_secondary": [[KEY_B], [JOY_BUTTON_LEFT_SHOULDER], []],
	"sandbox_menu": [[KEY_TAB], [JOY_BUTTON_DPAD_LEFT], []],
	"undo": [[KEY_BACKSPACE], [JOY_BUTTON_DPAD_DOWN], []],
}

const LOOK_STICK_SPEED := 3.0      # rad/s com o analógico no fim do curso
const DEADZONE := 0.18

var using_gamepad := false
## Modo corrida: um toque liga, outro desliga. No modo "segurar" segue o botão.
var sprinting := false: set = set_sprinting
var _look := Vector2.ZERO
## Inclinação do aparelho como volante, -1..1 (só no modo "tilt").
var _tilt_steer := 0.0


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for action: String in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, DEADZONE)
		for key: Key in ACTIONS[action][0]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
		for button: JoyButton in ACTIONS[action][1]:
			var ev := InputEventJoypadButton.new()
			ev.button_index = button
			ev.device = -1
			InputMap.action_add_event(action, ev)
		for axis: Array in ACTIONS[action][2]:
			var ev := InputEventJoypadMotion.new()
			ev.axis = axis[0]
			ev.axis_value = axis[1]
			ev.device = -1
			InputMap.action_add_event(action, ev)


func _input(event: InputEvent) -> void:
	var pad := event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4)
	if pad != using_gamepad and (pad or event is InputEventScreenTouch or event is InputEventKey):
		using_gamepad = pad
		device_changed.emit(pad)


func _process(delta: float) -> void:
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > DEADZONE:
		_look += stick * LOOK_STICK_SPEED * delta
	if Settings.get_value("controls/steer_mode") == "tilt":
		_tilt_steer = clampf(Input.get_accelerometer().x / 5.0, -1.0, 1.0)
	else:
		_tilt_steer = 0.0


## Direção do analógico esquerdo: x = direita, y = trás. Comprimento 0..1.
func move_vector() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back", DEADZONE)


## Quem anda chama uma vez por passo. Devolve se é para correr.
func read_sprint() -> bool:
	if not Settings.get_value("controls/sprint_toggle"):
		sprinting = Input.is_action_pressed("sprint")
	elif Input.is_action_just_pressed("sprint"):
		sprinting = not sprinting
	return sprinting


func set_sprinting(on: bool) -> void:
	if on != sprinting:
		sprinting = on
		sprint_changed.emit(on)


## Volante: -1 esquerda, +1 direita.
func steer() -> float:
	return clampf(Input.get_axis("move_left", "move_right") + _tilt_steer, -1.0, 1.0)


## A área de toque da câmera soma aqui, em radianos.
func add_look(delta_rad: Vector2) -> void:
	_look += delta_rad


## A câmera consome uma vez por quadro.
func consume_look() -> Vector2:
	var out := _look * float(Settings.get_value("controls/look_sensitivity"))
	if Settings.get_value("controls/invert_y"):
		out.y = -out.y
	_look = Vector2.ZERO
	return out


func vibrate(ms: int) -> void:
	if Settings.get_value("controls/vibration") and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


## Solta tudo que os botões de toque estavam segurando (troca de HUD, pausa).
func release_all() -> void:
	for action: String in ACTIONS:
		Input.action_release(action)
	_look = Vector2.ZERO
