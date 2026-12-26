class_name CarFire
extends GPUParticles3D
## Motor em chamas: fogo (este emissor), fumaça preta, brasas e luz trêmula.
## Quem chama só mexe em `emitting` e `amount_ratio` deste nó; o resto segue.

const LIGHT := 2.4

var _smoke: GPUParticles3D
var _embers: GPUParticles3D
var _light: OmniLight3D
var _glow := 0.0


func _ready() -> void:
	_smoke = FxLibrary.build(FxLibrary.STREAMS[&"soot"], false)
	_smoke.position.y = 0.7
	add_child(_smoke)
	_embers = FxLibrary.build(FxLibrary.STREAMS[&"embers"], false)
	add_child(_embers)
	if Quality.preset != "low":
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.55, 0.2)
		_light.omni_range = 6.0
		_light.position.y = 0.9
		_light.shadow_enabled = false
		add_child(_light)


func _process(delta: float) -> void:
	for p: GPUParticles3D in [_smoke, _embers]:
		if p.emitting != emitting:
			p.emitting = emitting
		if absf(p.amount_ratio - amount_ratio) > 0.02:
			p.amount_ratio = amount_ratio
	if _light:
		_glow = lerpf(_glow, amount_ratio if emitting else 0.0, 1.0 - exp(-delta * 6.0))
		var t := Time.get_ticks_msec() * 0.001
		_light.light_energy = LIGHT * _glow * (0.75 + 0.25 * sin(t * 23.0) * sin(t * 9.7))
		_light.visible = _glow > 0.02
