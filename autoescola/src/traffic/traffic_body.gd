class_name TrafficBody
extends RigidBody3D
## Corpo e visual de um veículo perto do jogador. Anda como cinemático; batido
## pelo jogador, vira corpo solto com a massa certa e depois sossega.

const VISUAL := "res://src/vehicles/visual/vehicle_visual.gd"
const MASS := {&"car": 1150.0, &"moto": 210.0, &"bike": 95.0, &"bus": 11000.0, &"truck": 8000.0}
const PAINT: Array[String] = ["#e9e9e6", "#c4c7ca", "#1c1d20", "#5b6066", "#8e1f23", "#23395b", "#d9d3c3", "#4a5a4a", "#7f8c96", "#b8b1a4"]

var car: TrafficCar
var visual: Node3D
var rider: Human
var mate: Human
var kit: Node3D                     ## Pintura de serviço em uso (ServiceKit).
var vehicle_id := ""
var kind := &"car"
var knocked := false
var _shape := CollisionShape3D.new()
var _far: Node3D                    ## Modelo leve, para longe.
var _shown: Node3D
var _spin := PackedFloat32Array()
var _travel := PackedFloat32Array()
var _wheels := 0
var _radius := 0.31
var _light_key := -1


func setup(id: String, k: StringName, size: Vector3) -> void:
	vehicle_id = id
	kind = k
	mass = MASS.get(k, 1150.0)
	collision_layer = Layers.VEHICLES
	collision_mask = Layers.MASK_VEHICLE
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	angular_damp = 1.2
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, minf(size.y * 0.35, 0.9), 0)
	var mat := PhysicsMaterial.new()
	mat.friction = 0.55
	physics_material_override = mat
	var lift := 0.05 if k in [&"moto", &"bike"] else 0.12
	var box := BoxShape3D.new()
	box.size = Vector3(size.x * 0.96, size.y - lift, size.z * 0.98)
	_shape.shape = box
	_shape.position.y = lift + box.size.y * 0.5
	add_child(_shape)
	if k == &"bike":
		visual = BikeVisual.create()
	elif ResourceLoader.exists(VISUAL):
		visual = load(VISUAL).call("create", id, 1)
		if not visual.call("has_mesh"):
			visual.free()
			visual = null
		else:
			_far = load(VISUAL).call("create", id, 2)
			_far.visible = false
			add_child(_far)
	if visual == null:
		visual = _plain(size)
	add_child(visual)
	var meta: Variant = visual.get("meta")
	if meta is Dictionary and (meta as Dictionary).get("wheels", []).size() > 0:
		_wheels = (meta.wheels as Array).size()
		_radius = float(meta.wheels[0].get("radius", 0.31))
	_spin.resize(_wheels)
	_travel.resize(_wheels)
	_shown = visual


## Caixa lisa: só aparece se o modelo do veículo não estiver no projeto.
func _plain(size: Vector3) -> Node3D:
	var root := Node3D.new()
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position.y = size.y * 0.5
	root.add_child(m)
	return root


func attach(c: TrafficCar, rng: RandomNumberGenerator) -> void:
	car = c
	c.body = self
	c.user.node = self
	knocked = false
	freeze = true
	visible = true
	set_near(true)
	if visual.has_method("set_look") and kind == &"car":
		repaint(PAINT[(c.id * 7919 + 13) % PAINT.size()])
	_seat_people(rng)
	_light_key = -1
	# O corpo vem de outro canto do mapa: sem colisão até assentar, senão a física entende
	# o salto como um carro a milhares de m/s e acusa batida em quem está no caminho.
	_settling = true
	_solid()
	sync(0.0)
	reset_physics_interpolation()
	_settle(c)


func repaint(color: String) -> void:
	for v: Node3D in [visual, _far]:
		if v and v.has_method("set_look"):
			v.call("set_look", {"color": color})


func detach() -> void:
	if kit:
		kit.visible = false
		kit = null
	if car:
		car.body = null
		car.user.node = null
	car = null
	freeze = true
	knocked = false
	visible = false
	set_near(false)


## Motorista (e às vezes um passageiro) sentados: pose fixa, sem custo por quadro.
func _seat_people(rng: RandomNumberGenerator) -> void:
	var two := kind in [&"moto", &"bike"]
	var there := car.mode != TrafficCar.Mode.PARKED
	rider = _person(rider, there, rng)
	mate = _person(mate, there and kind == &"car" and rng.randf() < 0.35, rng)
	if there:
		if two:
			rider.look.helmet = kind == &"moto" or rng.randf() < 0.6
			rider.set_look(rider.look)
			rider.ride(visual, kind)
		else:
			rider.drive(visual, 0)
		rider.freeze_pose()
	if mate and mate.visible:
		mate.drive(visual, 1)
		mate.freeze_pose()


func _person(h: Human, wanted: bool, rng: RandomNumberGenerator) -> Human:
	if not wanted:
		if h:
			h.visible = false
		return h
	var look := Human.random_look(rng, "adulto")
	look.hat = ""
	look.bag = ""
	if h == null:
		h = Human.create(look, false)
	else:
		h.set_look(look)
	h.visible = true
	return h


## Quem está dentro só é desenhado perto; de longe o vidro escuro basta.
func show_people(dist: float) -> void:
	if car.mode == TrafficCar.Mode.PARKED:
		return
	var open := kind in [&"moto", &"bike"]
	rider.set_fine(dist < 14.0)
	rider.body.visible = open or dist < 32.0
	rider.body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if open and dist < 40.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mate:
		mate.set_fine(false)
		mate.body.visible = dist < 32.0
		mate.body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Perto: modelo bom e colisão. Longe: modelo leve, só desenho.
func set_near(on: bool) -> void:
	_near = on
	_solid()
	if _far and on != (_shown == visual):
		_shown = visual if on else _far
		for h: Human in [rider, mate]:   # o boneco vai junto com o modelo que aparece
			if h and h.get_parent():
				h.reparent(_shown, false)
		visual.visible = on
		_far.visible = not on
		_light_key = -1


func is_near() -> bool:
	return _near


var _near := false
var _settling := false             ## Acabou de mudar de lugar no mapa.


func _solid() -> void:
	_shape.disabled = not _near or _settling


func _settle(c: TrafficCar) -> void:
	for i in 3:
		await get_tree().physics_frame
	if car == c:
		_settling = false
		_solid()


## Leva a pose do trânsito ao corpo.
func sync(dt: float) -> void:
	if knocked:
		return
	global_transform = car.transform()
	if _wheels > 0 and dt > 0.0:
		for i in _wheels:
			_spin[i] = fmod(_spin[i] + car.v * dt / _radius * (-1.0 if car.back else 1.0), TAU)
		_shown.call("set_wheels", clampf(_steer(), -0.6, 0.6) if is_near() else 0.0, _spin, _travel)
	elif visual is BikeVisual:
		(visual as BikeVisual).roll(car.v * dt)
	_lights()


## Ângulo da roda (+ = direita): curva da faixa mais o desvio lateral.
func _steer() -> float:
	var a := car.path.dir(car.x - car.overhang - car.wheelbase)
	var b := car.path.dir(car.x - car.overhang)
	return atan((car.d - car.dr) / car.wheelbase) - a.signed_angle_to(b, Vector3.UP) * 1.3


func _lights() -> void:
	var on := 1 if Climate.needs_headlights() or kind == &"moto" else 0
	if car.mode == TrafficCar.Mode.PARKED:
		on = 0
	var brake := car.a < -0.4 or car.v < 0.05 and car.mode == TrafficCar.Mode.DRIVE
	var key := on + (4 if brake else 0) + (8 if car.back else 0) + (car.user.signal_side + 1) * 16 + (64 if knocked else 0)
	if key != _light_key and _shown.has_method("set_lights"):
		_light_key = key
		_shown.call("set_lights", on, brake, car.back, car.user.signal_side, knocked)


## O jogador bateu: solta o corpo com a velocidade que tinha.
func knock() -> void:
	if knocked:
		return
	knocked = true
	freeze = false
	linear_velocity = car.user.vel
	sleeping = false
	_lights()


func at_rest() -> bool:
	return linear_velocity.length_squared() < 0.04 and angular_velocity.length_squared() < 0.04
