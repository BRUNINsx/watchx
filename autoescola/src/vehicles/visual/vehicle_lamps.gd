class_name VehicleLamps
extends RefCounted
## Luzes de um veículo: junta o estado num só inteiro e só mexe nas malhas quando ele muda.

signal ticked(on: bool)

enum { PARK = 1, LOW = 2, HIGH = 4, BRAKE = 8, REVERSE = 16, LEFT = 32, RIGHT = 64, KEY = 128,
	BELT = 256, HANDBRAKE = 512, ENGINE = 1024, BATTERY = 2048, OIL = 4096, FUEL = 8192 }
const HALF := 60.0 / 90.0 * 0.5      ## Meio ciclo da seta: 90 por minuto.

var on := false                      ## Fase acesa da seta.
var _meshes: Array[MeshInstance3D] = []
var _panel: int = KEY
var _road := 0
var _blink := 0
var _hazard := false
var _clock := 0.0
var _shown := -1
var _head_at := Vector3.ZERO
var _host: Node3D
var _spots: Array[SpotLight3D] = []


## `head_at` = farol direito (x = 0: um só, moto). `host` nulo: sem refletor de verdade.
func setup(meshes: Array[MeshInstance3D], host: Node3D, head_at: Vector3) -> void:
	_meshes = meshes
	_host = host
	_head_at = head_at
	refresh()


func blinking() -> bool:
	return _blink != 0 or _hazard


func set_road(head: int, brake: bool, reverse: bool, blink: int, hazard: bool) -> void:
	_road = (PARK | LOW if head > 0 else 0) | (HIGH if head > 1 else 0) | (BRAKE if brake else 0) | (REVERSE if reverse else 0)
	if blink != _blink or hazard != _hazard:
		_blink = blink
		_hazard = hazard
		_clock = 0.0
		_flash(blinking())
	refresh()


## Bits do painel: KEY | BELT | HANDBRAKE | ENGINE | BATTERY | OIL | FUEL.
func set_panel(bits: int) -> void:
	_panel = bits
	refresh()


func advance(delta: float) -> void:
	_clock += delta
	if _clock >= HALF:
		_clock = fmod(_clock, HALF)
		_flash(not on)
		refresh()


func _flash(value: bool) -> void:
	if value != on:
		on = value
		ticked.emit(on)


func refresh() -> void:
	var bits := _panel | _road
	if on:
		bits |= (LEFT if _blink < 0 or _hazard else 0) | (RIGHT if _blink > 0 or _hazard else 0)
	if bits == _shown:
		return
	_shown = bits
	for mi in _meshes:
		mi.set_instance_shader_parameter(&"lamps", bits)
	if _host:
		_beam(bits & LOW != 0, bits & HIGH != 0)


## No máximo dois refletores, criados na primeira vez que o jogador acende o farol.
func _beam(low: bool, high: bool) -> void:
	if low and _spots.is_empty():
		var count := 1 if is_zero_approx(_head_at.x) else 2
		for i in count:
			var l := SpotLight3D.new()
			l.position = _head_at * Vector3(1.0 if i == 0 else -1.0, 1, 1)
			l.light_color = Color(1.0, 0.94, 0.84)
			l.spot_attenuation = 0.8
			_host.add_child(l)
			_spots.append(l)
	for l in _spots:
		l.visible = low
		l.rotation.x = deg_to_rad(-0.5 if high else -4.0)
		l.spot_range = 95.0 if high else 50.0
		l.spot_angle = 24.0 if high else 34.0
		l.light_energy = (16.0 if high else 9.0) * (1.6 if _spots.size() == 1 else 1.0)
