extends Node
## Preferências do aparelho: gráficos, som, controles e ajudas. O progresso do
## aluno mora em outro arquivo (`Student`).

signal changed(key: String)

const FILE := "preferencias.json"
const SAVE_DELAY := 0.4            ## s: arrastar um controle grava uma vez só.

## Chave -> valor de fábrica.
const DEFAULTS := {
	"gfx/preset": "auto",          # auto, low, medium, high ou ultra
	"gfx/fps_cap": 60,             # 0 = acompanha a tela
	"gfx/dynamic_resolution": true,
	"gfx/cool": true,              # poupar o aparelho quando esquenta
	"gfx/show_fps": false,
	"gfx/mirrors": true,           # espelho com imagem de verdade
	"audio/master": 1.0, "audio/sfx": 1.0, "audio/ui": 0.8, "audio/voice": 1.0,
	"audio/tts": true,             # instrutor e examinador falam
	"audio/subtitles": true,
	"controls/steer_mode": "wheel",   # wheel, buttons ou tilt
	"controls/wheel_side": "left",
	"controls/opacity": 0.8, "controls/scale": 1.0,
	"controls/look_sensitivity": 1.0, "controls/invert_y": false,
	"controls/vibration": true,
	"controls/layout": {},         # botão -> {dx, dy, s}
	"game/clutch_help": false,     # embreagem assistida; nunca vale no exame
	"game/units_rpm": true,
	"game/default_camera": "first",
	"game/keep_cabin": true,       # volta com o banco e os espelhos como a pessoa deixou
	"game/driver_height": 1.70,    # m; muda a altura do olho e onde o banco tem de ficar
}

var _mine := {}                    ## Só o que a pessoa mudou.
var _timer := Timer.new()


func _enter_tree() -> void:
	_mine = Save.read_json(FILE)
	for key: String in _mine.keys():
		if not _fits(key, _mine[key]):
			_mine.erase(key)
	_timer.one_shot = true
	_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_timer.timeout.connect(store)
	add_child(_timer)


func _notification(what: int) -> void:
	# O Android pode matar o jogo em segundo plano sem avisar de novo.
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST] and not _timer.is_stopped():
		store()


func get_value(key: String) -> Variant:
	return _mine[key] if _mine.has(key) else DEFAULTS.get(key)


func set_value(key: String, value: Variant) -> void:
	assert(DEFAULTS.has(key), "Preferência desconhecida: " + key)
	if value == get_value(key):
		return
	if value == DEFAULTS[key]:
		_mine.erase(key)
	else:
		_mine[key] = value
	_timer.start(SAVE_DELAY)
	changed.emit(key)


## Devolve ao padrão tudo que começa com `prefix` ("controls/", por exemplo).
func reset_section(prefix: String) -> void:
	for key: String in _mine.keys().filter(func(k: String) -> bool: return k.begins_with(prefix)):
		_mine.erase(key)
		changed.emit(key)
	_timer.start(SAVE_DELAY)


func store() -> void:
	_timer.stop()
	Save.write_json(FILE, _mine)


func _fits(key: String, value: Variant) -> bool:
	if not DEFAULTS.has(key):
		return false
	var number := func(x: Variant) -> bool: return x is float or x is int
	return typeof(value) == typeof(DEFAULTS[key]) or (number.call(value) and number.call(DEFAULTS[key]))
