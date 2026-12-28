class_name GarageStage
extends Node3D
## Palco 3D da garagem: piso, luz, o veículo e a câmera que gira em volta dele ou
## senta no banco do motorista.

const NEAR_FAR := Vector2(0.9, 2.2)      ## Distância em comprimentos do veículo.

var visual: VehicleVisual
var spec: Dictionary = {}
var inside := false
var doors := false
var engine := false
var lights := 0
var yaw := 0.7
var pitch := 0.22
var zoom := 1.45
var _cam := Camera3D.new()
var _open := 0.0
var _rpm := 0.0
var _motor: MotorSound
var _seat := Vector2.ZERO


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("aeb9b5")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dfe8ee")
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.light_energy = 0.7
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
	_floor()
	_cam.near = 0.05
	add_child(_cam)
	_cam.make_current()


## Piso de oficina com a vaga pintada.
func _floor() -> void:
	for f: Array in [[Vector2(60, 60), Color("77827e"), 0.0], [Vector2(0.12, 26), Ui.YELLOW, 0.004], [Vector2(0.12, 26), Ui.YELLOW, 0.004]]:
		var m := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = f[0]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = f[1]
		mat.roughness = 0.85
		plane.material = mat
		m.mesh = plane
		m.position = Vector3(0, f[2], 0)
		if f[2] > 0.0:
			m.position.x = 2.3 if get_child_count() % 2 == 0 else -2.3
		add_child(m)


func show_vehicle(id: String) -> void:
	set_engine(false)
	if visual:
		if visual.trailer:
			visual.trailer.queue_free()
		visual.queue_free()
	spec = Catalog.get_def("vehicles", id)
	visual = VehicleVisual.create(id, 0)
	add_child(visual)
	if visual.trailer:
		add_child(visual.trailer)
		visual.trailer.position.z = float(visual.meta.hitch[2])
	visual.set_look(Student.garage(id))
	_open = 0.0
	doors = false
	lights = 0
	_motor = null
	set_inside(false)
	_seat = Vector2.ZERO


func look_options() -> Dictionary:
	return visual.meta.get("look_options", {})


func has_doors() -> bool:
	return not (visual.meta.get("doors", []) as Array).is_empty()


func set_inside(on: bool) -> void:
	inside = on and visual.part(&"eye") != null
	var head := visual.part(&"driver_head")
	if head:
		head.visible = not inside


func cycle_lights() -> void:
	lights = (lights + 1) % 3
	visual.set_lights(lights, false, false, 0, false)


func set_engine(on: bool) -> void:
	if engine == on:
		return
	engine = on
	if on and _motor == null:
		_motor = MotorSound.new(visual, MotorSound.family_for(spec), &"Sfx" if AudioServer.get_bus_index(&"Sfx") >= 0 else &"Master")
	visual.set_panel(on, false, false, on)


func turn(by: Vector2) -> void:
	if inside:
		_seat.x = clampf(_seat.x + by.x * 0.004, -1.9, 1.9)
		_seat.y = clampf(_seat.y + by.y * 0.004, -0.9, 1.1)
	else:
		yaw = wrapf(yaw - by.x * 0.008, -PI, PI)
		pitch = clampf(pitch + by.y * 0.005, 0.03, 1.2)


func pinch(k: float) -> void:
	zoom = clampf(zoom / maxf(k, 0.1), NEAR_FAR.x, NEAR_FAR.y)


func _process(delta: float) -> void:
	if visual == null:
		return
	if absf(_open - float(doors)) > 0.001:
		_open = move_toward(_open, float(doors), delta * 1.8)
		for side: String in visual.meta.get("doors", []):
			visual.set_door(side, smoothstep(0.0, 1.0, _open))
	if _motor:
		var idle := float(spec.get("physics", {}).get("idle_rpm", 850))
		_rpm = move_toward(_rpm, idle if engine else 0.0, delta * idle * 2.0)
		_motor.run(_rpm, 0.0, -6.0 if _rpm > 60.0 else -80.0, delta)
		visual.set_needles(0.0, _rpm)
	_aim()


func _aim() -> void:
	var eye := visual.part(&"eye")
	if inside and eye:
		_cam.fov = 74.0
		_cam.global_transform = eye.global_transform
		_cam.rotate_object_local(Vector3.UP, _seat.x)
		_cam.rotate_object_local(Vector3.RIGHT, _seat.y - 0.12)
		return
	var size: Array = visual.meta.size
	var long := maxf(float(size[2]), float(size[1]) * 1.5)
	var middle := Vector3(0, float(size[1]) * 0.42, float(visual.meta.front) + float(size[2]) * 0.5)
	_cam.fov = 34.0
	_cam.h_offset = long * 0.24 * zoom / 1.45      # O painel da direita come um pedaço da tela.
	var out := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	_cam.look_at_from_position(middle + out * long * zoom * 1.25, middle)
