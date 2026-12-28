extends Node
## Comandos de direção vindos de três lugares: tela, teclado e controle. Cada fonte
## guarda sua leitura e o jogo recebe o conjunto pronto (`steer`, `pedal`, `lean`).

signal device_changed(gamepad: bool)

## Ação -> atalhos. "K" tecla, "B" botão do controle, "+n"/"-n" eixo n do controle.
const ACTIONS := {
	"steer_left": ["K:A", "K:Left", "-0"], "steer_right": ["K:D", "K:Right", "+0"],
	"throttle": ["K:W", "K:Up", "+5"], "brake": ["K:S", "K:Down", "+4"],
	"front_brake": ["K:F", "B1"], "clutch": ["K:Shift", "B9"], "handbrake": ["K:Space", "B2"],
	"gear_up": ["K:E", "B0"], "gear_down": ["K:Q", "B3"],
	"blinker_left": ["K:Z", "B13"], "blinker_right": ["K:C", "B14"], "hazard": ["K:X"],
	"lights": ["K:L", "B11"], "wipers": ["K:K", "B12"], "horn": ["K:H", "B7"], "engine": ["K:I", "B4"],
	"camera": ["K:V", "B8"], "look_left": ["K:Comma"], "look_right": ["K:Period"], "look_back": ["K:B"],
	"cabin": ["K:Tab", "B10"],
	"pause": ["K:Escape", "K:P", "B6"],
}
## Nome de cada ação para a lista de atalhos das configurações.
const NAMES := {"steer_left": "Virar à esquerda", "steer_right": "Virar à direita", "throttle": "Acelerador", "brake": "Freio", "front_brake": "Freio dianteiro (moto)",
	"clutch": "Embreagem", "handbrake": "Freio de mão", "gear_up": "Marcha acima", "gear_down": "Marcha abaixo", "blinker_left": "Seta à esquerda", "blinker_right": "Seta à direita",
	"hazard": "Pisca-alerta", "lights": "Farol", "wipers": "Limpador", "horn": "Buzina", "engine": "Ligar ou desligar o motor", "camera": "Trocar a câmera",
	"look_left": "Olhar à esquerda", "look_right": "Olhar à direita", "look_back": "Olhar para trás", "cabin": "Arrumar a cabine (banco, cinto, espelhos, câmbio)", "pause": "Pausa"}
const PAD_NAMES := {"B0": "A", "B1": "B", "B2": "X", "B3": "Y", "B4": "Select", "B6": "Start", "B7": "L3", "B8": "R3", "B9": "LB", "B10": "RB", "B11": "Direcional para cima",
	"B12": "Direcional para baixo", "B13": "Direcional à esquerda", "B14": "Direcional à direita", "-0": "Analógico esquerdo", "+0": "Analógico esquerdo", "+4": "LT", "+5": "RT"}
const KEY_NAMES := {"Left": "Seta esquerda", "Right": "Seta direita", "Up": "Seta para cima", "Down": "Seta para baixo", "Space": "Espaço", "Comma": "Vírgula", "Period": "Ponto", "Escape": "Esc"}
const DEAD_STICK := 0.14
const HEAD_RATE := 2.3             ## rad/s com o analógico direito no fim do curso.
const HAND_RATE := 1.7             ## Teclado: curso do volante por segundo.
const FOOT_RATE := 2.4
const TILT_FULL := 5.5             ## m/s² de inclinação para o volante inteiro.
const PEDALS: Array[StringName] = [&"throttle", &"brake", &"front_brake", &"clutch"]

var using_gamepad := false
var _screen := {}                  ## O que os dedos pedem agora.
var _wheel := 0.0                  ## Volante pelas teclas ou analógico, já suavizado.
var _feet := {}
var _head := Vector2.ZERO


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for action: String in ACTIONS:
		InputMap.add_action(action, DEAD_STICK)
		for code: String in ACTIONS[action]:
			InputMap.action_add_event(action, _event(code))
	# O Godot não liga botão de controle a confirmar e voltar: sem isto, o menu só
	# anda com o direcional e nada se aperta.
	InputMap.action_add_event("ui_accept", _event("B0"))
	InputMap.action_add_event("ui_cancel", _event("B1"))


static func _event(code: String) -> InputEvent:
	if code.begins_with("K:"):
		var k := InputEventKey.new()
		k.physical_keycode = OS.find_keycode_from_string(code.substr(2))
		return k
	if code.begins_with("B"):
		var b := InputEventJoypadButton.new()
		b.device = -1
		b.button_index = int(code.substr(1)) as JoyButton
		return b
	var m := InputEventJoypadMotion.new()
	m.device = -1
	m.axis = int(code.substr(1)) as JoyAxis
	m.axis_value = -1.0 if code[0] == "-" else 1.0
	return m


## "Tab", "RB": o atalho escrito como está no aparelho. "" quando não existe.
static func name_of(action: String, gamepad: bool) -> String:
	var out: Array[String] = []
	for code: String in ACTIONS[action]:
		if code.begins_with("K:") != gamepad:
			var key := code.substr(2)
			out.append(PAD_NAMES[code] if gamepad else KEY_NAMES.get(key, key))
	return " ou ".join(out)


func _input(event: InputEvent) -> void:
	var pad := using_gamepad
	if event is InputEventJoypadButton:
		pad = true
	elif event is InputEventJoypadMotion:
		pad = pad or absf((event as InputEventJoypadMotion).axis_value) > 0.5
	elif event is InputEventKey or event is InputEventScreenTouch:
		pad = false
	if pad != using_gamepad:
		using_gamepad = pad
		device_changed.emit(pad)


func _physics_process(delta: float) -> void:
	var turn := Input.get_axis("steer_left", "steer_right")
	_wheel = move_toward(_wheel, turn, delta * HAND_RATE * (2.5 if using_gamepad else 1.0))
	for p in PEDALS:
		var foot := Input.get_action_strength(p)
		_feet[p] = foot if using_gamepad else move_toward(_feet.get(p, 0.0), foot, delta * FOOT_RATE)


func _process(delta: float) -> void:
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length_squared() > DEAD_STICK * DEAD_STICK:
		add_look(stick * HEAD_RATE * delta)


## Volante, pedal ou inclinação vindos da tela. Eixos: steer, lean e os de PEDALS.
func set_touch(axis: StringName, value: float) -> void:
	_screen[axis] = value


## -1 esquerda, 1 direita.
func steer() -> float:
	var sum: float = _screen.get(&"steer", 0.0) + _wheel
	if Settings.get_value("controls/steer_mode") == "tilt":
		sum += Input.get_accelerometer().x / TILT_FULL
	return clampf(sum, -1.0, 1.0)


## Curso do pedal ou manete, 0 a 1. Vale quem estiver pisando mais.
func pedal(which: StringName) -> float:
	return clampf(maxf(_screen.get(which, 0.0), _feet.get(which, 0.0)), 0.0, 1.0)


func lean() -> float:
	return _screen.get(&"lean", 0.0)


## Virar a cabeça (rad). A câmera recolhe com `consume_look`.
func add_look(by: Vector2) -> void:
	_head += by


func consume_look() -> Vector2:
	var flip := -1.0 if Settings.get_value("controls/invert_y") else 1.0
	var taken := _head * Vector2(1.0, flip) * float(Settings.get_value("controls/look_sensitivity"))
	_head = Vector2.ZERO
	return taken


func vibrate(ms: int) -> void:
	if OS.has_feature("mobile") and Settings.get_value("controls/vibration"):
		Input.vibrate_handheld(ms)


## Tira mãos e pés de tudo, para pausar ou trocar de tela.
func release_all() -> void:
	ACTIONS.keys().map(func(a: String) -> void: Input.action_release(a))
	_screen.clear()
	_feet.clear()
	_wheel = 0.0
	_head = Vector2.ZERO
