class_name EarRing
extends AudioStreamPlayer
## Ouvido depois do estouro: o SFX passa por um filtro grave que reabre aos
## poucos, com um zumbido fino por cima. Filtro desligado fora disso.

const CLOSED_HZ := 520.0
const OPEN_HZ := 16000.0
const REST := 2.5                ## s entre dois zumbidos: cadeia de carros não vira tortura

var _low := AudioEffectLowPassFilter.new()
var _bus := -1
var _slot := 0
var _left := 0.0
var _length := 1.0
var _rest := 0.0


func _ready() -> void:
	bus = AudioBuses.EAR
	_low.db = AudioEffectFilter.FILTER_12DB
	_bus = AudioServer.get_bus_index(&"SFX")
	_slot = AudioServer.get_bus_effect_count(_bus)
	AudioServer.add_bus_effect(_bus, _low)
	_open()


func trigger(strength: float) -> void:
	if _rest > 0.0:
		return
	var k := clampf(strength, 0.0, 1.0)
	_length = lerpf(1.0, 3.0, k)
	_left = _length
	_rest = _length + REST
	var def := Sfx.library.get_def("zumbido")
	stream = Sfx.library.stream_at(def, 0)
	volume_db = linear_to_db(maxf(float(def.volume) * (0.25 + 0.6 * k), 0.001))
	play()
	AudioServer.set_bus_effect_enabled(_bus, _slot, true)
	set_process(true)


## Reinício ou aquecimento de efeitos: ouvido limpo na hora.
func cancel() -> void:
	stop()
	_left = 0.0
	_rest = 0.0
	_open()


func is_muffled() -> bool:
	return _left > 0.0


func _process(delta: float) -> void:
	_rest -= delta
	if _left > 0.0:
		_left -= delta
		# O primeiro instante deixa passar o próprio estouro.
		var closed := clampf(_left / _length, 0.0, 1.0) * smoothstep(0.0, 0.12, _length - _left)
		_low.cutoff_hz = OPEN_HZ * pow(CLOSED_HZ / OPEN_HZ, closed)
		if _left <= 0.0:
			AudioServer.set_bus_effect_enabled(_bus, _slot, false)
	elif _rest <= 0.0:
		set_process(false)


func _open() -> void:
	_low.cutoff_hz = OPEN_HZ
	AudioServer.set_bus_effect_enabled(_bus, _slot, false)
	set_process(false)


func _exit_tree() -> void:
	_open()
