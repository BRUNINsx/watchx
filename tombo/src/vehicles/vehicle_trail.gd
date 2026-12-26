class_name VehicleTrail
extends RefCounted
## O que a estrada deixa no carro e o que o carro deixa nela: terra que gruda na
## lataria e fumaça no escapamento.

const FULL_DIRT := 420.0             ## Metros na terra até o carro ficar coberto.
## Piso -> [quanto suja, cor].
const SOIL := {
	&"dirt": [1.0, Color(0.36, 0.25, 0.15)],
	&"sand": [0.7, Color(0.66, 0.54, 0.36)],
	&"grass": [0.45, Color(0.27, 0.24, 0.12)],
	&"snow": [0.6, Color(0.82, 0.85, 0.9)],
}
const IDLE_SMOKE := 0.35

var vehicle: Vehicle
var dirt := 0.0                      ## 0 lavado, 1 coberto.
var color := Color(0.36, 0.25, 0.15)

var _shown := -1.0
var _pipes: Array[GPUParticles3D] = []


func _init(v: Vehicle) -> void:
	vehicle = v


func process(delta: float) -> void:
	var speed := absf(vehicle.dynamics.forward_speed)
	if speed > 1.0 and dirt < 1.0:
		_soil(speed * delta)
	_smoke()


func _soil(meters: float) -> void:
	for w in vehicle.dynamics.wheels:
		if w.grounded and SOIL.has(w.surface):
			var info: Array = SOIL[w.surface]
			var gain: float = meters * float(info[0]) / (FULL_DIRT * 4.0)
			color = color.lerp(info[1], minf(gain * 6.0 / maxf(dirt, 0.05), 1.0))
			dirt = minf(dirt + gain, 1.0)
	if absf(dirt - _shown) > 0.015:
		_show()


func set_dirt(value: float) -> void:
	dirt = clampf(value, 0.0, 1.0)
	_show()


func _show() -> void:
	_shown = dirt
	for m: ShaderMaterial in [vehicle.visual.body_material, vehicle.visual.wheel_material]:
		m.set_shader_parameter(&"dirt", dirt)
		m.set_shader_parameter(&"dirt_color", color)


## Fumaça só com motorista e motor vivo; mais grossa quando acelera.
func _smoke() -> void:
	var running := vehicle.driver != null and not vehicle.exploded and vehicle.damage.engine < 1.0
	if running and _pipes.is_empty():
		for at: Array in vehicle.def.physics.get("exhaust", []):
			var p := Fx.attach(&"exhaust", vehicle, VehicleSpec.vec(at))
			if p:
				p.basis = Basis(Vector3.RIGHT, PI * 0.5)   # sopra para trás
				_pipes.append(p)
	for p in _pipes:
		if p.emitting != running:
			p.emitting = running
		if running:
			var push := vehicle.brake if vehicle.dynamics.train.gear < 0 else vehicle.throttle
			p.amount_ratio = lerpf(IDLE_SMOKE, 1.0, push)
