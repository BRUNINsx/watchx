class_name VehicleVisual
extends Node3D
## Malha do veículo. Inteiro, o carro usa a versão fundida (uma chamada de
## desenho para a carroceria); quando algo afrouxa, troca pelas peças separadas.
##
## Nós esperados no .glb: `intact`, `intact_glass`, `body`, `wheel`, `wheel_rear`
## (opcional), `volante`, `glass_*` e as peças de VehicleParts.DEFAULTS.

const BODY_SHADER := preload("res://src/vehicles/vehicle_body.gdshader")
const GLASS_SHADER := preload("res://src/vehicles/vehicle_glass.gdshader")
const FIXED: Array[String] = ["intact", "intact_glass", "body", "wheel", "wheel_rear", "hub", "hub_rear", "volante"]
const CASTER := 0.16                 ## Pino-mestre inclinado: a roda deita ao esterçar.
const SKID_SPEED := 1.6
const FAR := 45.0

var vehicle: Vehicle
var parts := {}                      ## nome -> {node, rest, center, size}
var panes := {}                      ## nome -> {node, center}
var body_material := ShaderMaterial.new()
var glass_material := ShaderMaterial.new()
var wheel_material := ShaderMaterial.new()

var _nodes := {}
var _wheels: Array[MeshInstance3D] = []
var _hubs: Array[MeshInstance3D] = []
var _steering: MeshInstance3D
var _steering_rest := Transform3D.IDENTITY
var _skidding := PackedByteArray([0, 0, 0, 0])
var _lamp := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])
var _wheel_offset := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])


func setup(v: Vehicle) -> void:
	vehicle = v
	body_material.shader = BODY_SHADER
	wheel_material.shader = BODY_SHADER
	glass_material.shader = GLASS_SHADER
	var path := String(v.def.get("model", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		push_error("VehicleVisual: modelo ausente '%s'" % path)
		return
	var root: Node3D = (load(path) as PackedScene).instantiate()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var id := StringName(mi.name)
		var rest := mi.transform
		mi.owner = null
		mi.get_parent().remove_child(mi)
		add_child(mi)
		mi.transform = rest
		_nodes[id] = mi
		_register(id, mi)
	root.free()
	_make_wheels()
	apply_paint(v.setup_data.get("paint", {}))
	refresh_split(null)


func _register(id: StringName, mi: MeshInstance3D) -> void:
	var glass := String(id).contains("glass")
	mi.material_override = glass_material if glass else body_material
	mi.set_instance_shader_parameter(&"part_offset", mi.position)
	if glass:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := mi.get_aabb()
	var center := mi.transform * box.get_center()
	if glass and id != &"intact_glass":
		panes[id] = {"node": mi, "center": center}
	elif String(id) not in FIXED:
		parts[id] = {"node": mi, "rest": mi.transform, "center": center, "size": box.size}
	if id == &"volante":
		mi.material_override = wheel_material
		mi.visibility_range_end = 18.0
		_steering = mi
		_steering_rest = mi.transform


func _make_wheels() -> void:
	var front: MeshInstance3D = _nodes.get(&"wheel")
	if front == null:
		return
	var rear: MeshInstance3D = _nodes.get(&"wheel_rear", front)
	for w in vehicle.dynamics.wheels:
		_wheels.append(_copy(front if w.axle == 0 else rear, "Wheel%d" % w.index))
		var hub: MeshInstance3D = _nodes.get(&"hub_rear" if w.axle == 1 and _nodes.has(&"hub_rear") else &"hub")
		if hub:
			var disc := _copy(hub, "Hub%d" % w.index)
			disc.visibility_range_end = 26.0
			disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_hubs.append(disc)
	for id: StringName in [&"wheel", &"wheel_rear", &"hub", &"hub_rear"]:
		_show(id, false)
	_pose_wheels()


func _copy(source: MeshInstance3D, title: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = title
	mi.mesh = source.mesh
	mi.material_override = wheel_material
	add_child(mi)
	return mi


func wheel_node(i: int) -> MeshInstance3D:
	return _wheels[i] if i < _wheels.size() else null


func apply_paint(paint: Dictionary) -> void:
	var base: Dictionary = vehicle.def.get("colors", {})
	var body := Color(String(paint.get("body", base.get("body", "#c8c8c8"))))
	var rim := Color(String(paint.get("rim", base.get("rim", "#c0c0c0"))))
	var accent := Color(String(paint.get("accent", base.get("accent", "#f2f0ea"))))
	for m: ShaderMaterial in [body_material, wheel_material]:
		m.set_shader_parameter(&"paint", body)
		m.set_shader_parameter(&"rim", rim)
		m.set_shader_parameter(&"accent", accent)


## Carcaça queimada (0..1) e brasa/alerta de fogo (0..1).
func set_burn(value: float) -> void:
	for m: ShaderMaterial in [body_material, wheel_material]:
		m.set_shader_parameter(&"burn", value)


func set_heat(value: float) -> void:
	body_material.set_shader_parameter(&"heat", value)


## Escolhe entre a malha fundida e as peças separadas.
func refresh_split(state: VehicleParts) -> void:
	var broken_glass := false
	if state:
		broken_glass = _any_broken()
	var split := (state != null and state.is_split()) or not _nodes.has(&"intact")
	_show(&"intact", not split)
	_show(&"body", split)
	for id: StringName in parts:
		(parts[id].node as Node3D).visible = split and (state == null or state.states.get(id, 0) != VehicleParts.State.GONE)
	_split_glass(broken_glass or split or not _nodes.has(&"intact_glass"))


func _any_broken() -> bool:
	if vehicle.damage == null or vehicle.damage.glass == null:
		return false
	for pane: StringName in vehicle.damage.glass.states:
		if vehicle.damage.glass.states[pane] != 0:
			return true
	return false


func _split_glass(split: bool) -> void:
	_show(&"intact_glass", not split)
	for pane: StringName in panes:
		var gone: bool = vehicle.damage != null and vehicle.damage.glass != null and vehicle.damage.glass.states.get(pane, 0) == 2
		(panes[pane].node as Node3D).visible = split and not gone


func _show(id: StringName, on: bool) -> void:
	if _nodes.has(id):
		(_nodes[id] as Node3D).visible = on


## state: 0 inteiro, 1 trincado em `at` (espaço do carro), 2 sem vidro.
func set_pane(pane: StringName, state: int, at := Vector3.ZERO) -> void:
	var info: Dictionary = panes.get(pane, {})
	if info.is_empty():
		return
	var mi: MeshInstance3D = info.node
	var c: Vector3 = info.center
	var spot := c.lerp(at, 0.35) if at != Vector3.ZERO else c
	mi.set_instance_shader_parameter(&"crack", Vector4(spot.x, spot.y, spot.z, 1.0 if state == 1 else 0.0))
	_split_glass(_any_broken() or state != 0 or not (_nodes[&"intact"] as Node3D).visible)


## Amassados e faróis para o shader; rodas acompanham a lataria.
func update_damage() -> void:
	var dents := vehicle.damage.dents
	if dents.changed:
		dents.changed = false
		for m: ShaderMaterial in [body_material, glass_material]:
			m.set_shader_parameter(&"dent_count", dents.count)
			m.set_shader_parameter(&"dent_point", dents.points)
			m.set_shader_parameter(&"dent_push", dents.pushes)
		for w in vehicle.dynamics.wheels:
			_wheel_offset[w.index] = ((dents.displace(w.anchor) - w.anchor) * Vector3(0.6, 0.3, 0.8)).limit_length(0.12)
			var rest := Vector3(w.side * vehicle.spec.track * 0.5, w.radius, vehicle.spec.axle_front if w.axle == 0 else vehicle.spec.axle_rear)
			w.anchor = rest + _wheel_offset[w.index] * Vector3(1, 0, 1)
	_update_lamps(true)


func process(_delta: float) -> void:
	if not vehicle.sleeping:
		_pose_wheels()
		_skids()
		_update_lamps(false)


func _pose_wheels() -> void:
	for i in _wheels.size():
		var w := vehicle.dynamics.wheels[i]
		var kingpin := Vector3(0, cos(CASTER), sin(CASTER)) if w.axle == 0 else Vector3.UP
		var hub := Basis(kingpin, -w.steer) * Basis(Vector3.BACK, w.camber)
		var b := hub * Basis(Vector3.RIGHT, -w.angle)
		if w.side < 0.0:
			b = b * Basis(Vector3.UP, PI)
			hub = hub * Basis(Vector3.UP, PI)
		var at := w.anchor + Vector3(0, w.compression, 0)
		_wheels[i].transform = Transform3D(b, at)
		if i < _hubs.size():
			_hubs[i].transform = Transform3D(hub, at)
	if _steering and _steering.visible:
		_steering.transform = _steering_rest * Transform3D(Basis(Vector3.BACK, -vehicle.dynamics.steer_angle * 4.0), Vector3.ZERO)


func _skids() -> void:
	for w in vehicle.dynamics.wheels:
		var i := w.index
		if w.grounded and w.slide_speed > SKID_SPEED:
			_skidding[i] = 1
			var strength := clampf(w.slide_speed / 8.0, 0.15, 1.0)
			Fx.skid(vehicle.get_instance_id() * 4 + i, w.point, w.normal, vehicle.spec.wheel_width, strength)
		elif _skidding[i] == 1:
			_skidding[i] = 0
			Fx.skid(vehicle.get_instance_id() * 4 + i, w.point, w.normal, vehicle.spec.wheel_width, 0.0)


func stop_skids() -> void:
	for i in 4:
		if _skidding[i] == 1:
			_skidding[i] = 0
			Fx.skid(vehicle.get_instance_id() * 4 + i, vehicle.dynamics.wheels[i].point, Vector3.UP, 0.1, 0.0)


## 1 farol E, 2 farol D, 3 lanterna E, 4 lanterna D, 5 freio (3ª luz), 6 ré.
func _update_lamps(force: bool) -> void:
	var on := vehicle.driver != null or vehicle.throttle > 0.0
	var reverse := vehicle.dynamics.train.gear < 0
	var braking := (vehicle.throttle if reverse else vehicle.brake) > 0.05 or vehicle.handbrake > 0.1
	var broken := vehicle.damage.lamps
	var front := 1.6 if on else 0.15
	var back := (2.6 if braking else 0.5) if on or braking else 0.08
	var next := PackedFloat32Array([front * (1 - broken[0]), front * (1 - broken[1]), back * (1 - broken[2]), back * (1 - broken[3]),
		2.6 if braking else 0.0, 1.6 if reverse and on else 0.0, 0.0, 0.0])
	if force or next != _lamp:
		_lamp = next
		body_material.set_shader_parameter(&"lamp", _lamp)
