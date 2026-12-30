extends Node
## Preferências do aparelho (gráficos, áudio, controles). Separadas do progresso.

signal changed(key: String)

const FILE := "settings.json"
const DEFAULTS := {
	"gfx/preset": "auto",          # auto | low | medium | high | ultra
	"gfx/fps_cap": 60,             # 30 | 60 | 90 | 120 | 0 (sem limite)
	"gfx/dynamic_resolution": true,
	"gfx/cool": true,
	"gfx/show_fps": false,
	"audio/master": 1.0,
	"audio/music": 0.6,
	"audio/sfx": 1.0,
	"audio/ui": 0.8,
	"controls/look_sensitivity": 1.0,
	"controls/invert_y": false,
	"controls/steer_mode": "buttons",  # buttons | stick | tilt
	"controls/opacity": 0.75,
	"controls/scale": 1.0,
	"controls/vibration": true,
	"controls/auto_vault": true,
	"controls/sprint_toggle": true,
	# Ajuste por botão: nome -> {"dx": px, "dy": px, "s": escala}
	"controls/layout": {},
	"game/camera_shake": 1.0,
	"game/seat_belt": false,
	"game/car_explosions": true,
	"game/show_damage_numbers": true,
	"game/speech": true,
}

var _values: Dictionary = {}
var _dirty := false


func _enter_tree() -> void:
	_values = DEFAULTS.duplicate(true)
	var saved := Save.read_json(FILE)
	for key: String in saved:
		if DEFAULTS.has(key) and typeof(saved[key]) in _accepted_types(DEFAULTS[key]):
			_values[key] = saved[key]


func get_value(key: String) -> Variant:
	return _values.get(key, DEFAULTS.get(key))


func set_value(key: String, value: Variant) -> void:
	if not DEFAULTS.has(key):
		push_error("Settings: chave desconhecida '%s'" % key)
		return
	if _values.get(key) == value:
		return
	_values[key] = value
	changed.emit(key)
	if not _dirty:
		_dirty = true
		_flush.call_deferred()


func reset_section(prefix: String) -> void:
	for key: String in DEFAULTS:
		if key.begins_with(prefix):
			var def: Variant = DEFAULTS[key]
			set_value(key, def.duplicate(true) if def is Dictionary else def)


func _flush() -> void:
	_dirty = false
	Save.write_json(FILE, _values)


func _accepted_types(def: Variant) -> Array:
	# JSON só tem número real: int e float se equivalem.
	if def is int or def is float:
		return [TYPE_INT, TYPE_FLOAT]
	return [typeof(def)]
