extends Node
## Entrada unificada: toque, teclado e controle Bluetooth. O HUD escreve os eixos
## com `set_touch`; o resto do jogo só lê. Botões são ações do InputMap (o botão
## de toque chama Input.action_press/release).

signal device_changed(gamepad: bool)

## nome -> [teclas, botões do controle, eixos do controle]
const ACTIONS := {
	"steer_left": [[KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]]],
	"steer_right": [[KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]]],
	"throttle": [[KEY_W, KEY_UP], [], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]],
	"brake": [[KEY_S, KEY_DOWN], [], [[JOY_AXIS_TRIGGER_LEFT, 1.0]]],
	"front_brake": [[KEY_F], [JOY_BUTTON_B], []],
	"clutch": [[KEY_SHIFT], [JOY_BUTTON_LEFT_SHOULDER], []],
	"handbrake": [[KEY_SPACE], [JOY_BUTTON_X], []],
	"gear_up": [[KEY_E], [JOY_BUTTON_A], []],
	"gear_down": [[KEY_Q], [JOY_BUTTON_Y], []],
	"blinker_left": [[KEY_Z], [JOY_BUTTON_DPAD_LEFT], []],
	"blinker_right": [[KEY_C], [JOY_BUTTON_DPAD_RIGHT], []],
	"hazard": [[KEY_X], [], []],
	"lights": [[KEY_L], [JOY_BUTTON_DPAD_UP], []],
	"wipers": [[KEY_K], [JOY_BUTTON_DPAD_DOWN], []],
	"horn": [[KEY_H], [JOY_BUTTON_LEFT_STICK], []],
	"engine": [[KEY_I], [JOY_BUTTON_BACK], []],
	"camera": [[KEY_V], [JOY_BUTTON_RIGHT_STICK], []],
	"look_left": [[KEY_COMMA], [], []],
	"look_right": [[KEY_PERIOD], [], []],
	"look_back": [[KEY_B], [JOY_BUTTON_RIGHT_SHOULDER], []],
	"pause": [[KEY_ESCAPE, KEY_P], [JOY_BUTTON_START], []],
}
const DEADZONE := 0.12
const LOOK_STICK_SPEED := 2.4
const KEY_STEER_RATE := 1.6        ## Volante do teclado: fração do curso por segundo.
const KEY_PEDAL_RATE := 2.2

var using_gamepad := false
## Eixos que o toque escreve: steer (-1..1), throttle, brake, front_brake, clutch, lean.
var _touch := {&"steer": 0.0, &"throttle": 0.0, &"brake": 0.0, &"front_brake": 0.0, &"clutch": 0.0, &"lean": 0.0}
var _smooth := {&"steer": 0.0, &"throttle": 0.0, &"brake": 0.0, &"front_brake": 0.0, &"clutch": 0.0}
var _look := Vector2.ZERO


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


## Tecla é tudo ou nada: o curso do volante e dos pedais é suavizado aqui.
func _physics_process(delta: float) -> void:
	_smooth.steer = move_toward(_smooth.steer, Input.get_axis("steer_left", "steer_right"), KEY_STEER_RATE * delta * (2.0 if using_gamepad else 1.0))
	for a: StringName in [&"throttle", &"brake", &"front_brake", &"clutch"]:
		var want := Input.get_action_strength(a)
		_smooth[a] = want if using_gamepad else move_toward(_smooth[a], want, KEY_PEDAL_RATE * delta)


func _process(delta: float) -> void:
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > DEADZONE:
		_look += stick * LOOK_STICK_SPEED * delta


## O HUD chama a cada mudança do volante ou pedal de toque.
func set_touch(axis: StringName, value: float) -> void:
	_touch[axis] = value


func steer() -> float:
	var tilt := 0.0
	if Settings.get_value("controls/steer_mode") == "tilt":
		tilt = clampf(Input.get_accelerometer().x / 6.0, -1.0, 1.0)
	return clampf(_touch.steer + _smooth.steer + tilt, -1.0, 1.0)


## throttle | brake | front_brake | clutch, 0..1.
func pedal(axis: StringName) -> float:
	return clampf(maxf(_touch[axis], _smooth[axis]), 0.0, 1.0)


func lean() -> float:
	return _touch.lean


## Arrastar a tela soma aqui, em radianos.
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


## Solta tudo (pausa, troca de tela).
func release_all() -> void:
	for action: String in ACTIONS:
		Input.action_release(action)
	for a: StringName in _touch:
		_touch[a] = 0.0
	for a: StringName in _smooth:
		_smooth[a] = 0.0
	_look = Vector2.ZERO
