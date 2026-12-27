class_name VehicleFactory
extends RefCounted
## Monta um veículo dirigível a partir de data/vehicles.json: corpo Jolt,
## colisão, rodas, transmissão, reboque e desenho.

static func build(id: String) -> SimVehicle:
	var spec := Catalog.get_def("vehicles", id)
	if spec.is_empty():
		push_error("VehicleFactory: veículo '%s' não existe" % id)
		return null
	var meta := VehicleVisualLink.read_meta(spec.model)
	var physics: Dictionary = spec.physics
	var kind := StringName(spec.kind)
	var v: DriveBody
	match kind:
		&"moto": v = MotoBody.new()
		&"articulated": v = ArticulatedBody.new()
		_: v = DriveBody.new()
	v.name = String(id).to_pascal_case()
	v.spec = spec
	v.kind = kind
	v.transmission = StringName(spec.transmission)
	v.energy = StringName(spec.energy)
	var train: Powertrain
	if physics.has("motor"):
		train = PowerElectric.new()
	elif physics.has("converter"):
		train = PowerAuto.new()
	else:
		train = PowerClutch.new()
	train.setup(physics, v.energy)
	v.setup(VehicleParams.vehicle(spec, meta), train)
	if kind == &"moto":
		_moto_shapes(v, v.params)
	else:
		_hull(v, v.params, kind == &"car")
	if kind == &"articulated":
		var t := TrailerBody.new()
		t.name = "Reboque"
		t.couple(VehicleParams.trailer(spec, meta), v)
		_hull(t, t.params, false)
		(v as ArticulatedBody).attach(t)
	if VehicleVisualLink.available():
		var link := VehicleVisualLink.new()
		v.visual = link
		link.setup(v, meta)
		v.add_child(link)
	return v


## Casco convexo: fundo mais curto que o topo, para as pontas não rasparem na
## rampa. Carro ganha um segundo volume mais estreito para a cabine.
static func _hull(body: RigidBody3D, p: VehicleParams, car: bool) -> void:
	var x := p.size.x * 0.485
	var top := p.size.y * (0.6 if car else 1.0)
	var front := p.body_z - p.size.z * 0.5
	var rear := p.body_z + p.size.z * 0.5
	var low := p.clearance
	var high := low + (0.12 if car else 0.28)
	var first := p.wheels[0].anchor.z
	var last := p.wheels[-1].anchor.z
	if first > 0.0:
		first = front + 0.4
	var pts := PackedVector3Array()
	for s: float in [-x, x]:
		pts.append(Vector3(s, high, front))
		pts.append(Vector3(s, top, front))
		pts.append(Vector3(s, low, maxf(first, front + 0.1)))
		pts.append(Vector3(s, low, minf(last, rear - 0.1)))
		pts.append(Vector3(s, high, rear))
		pts.append(Vector3(s, top, rear))
	_shape(body, pts)
	if car:
		var half := p.size.z * 0.27
		var mid := p.body_z + p.size.z * 0.05
		var cab := PackedVector3Array()
		for s: float in [-1.0, 1.0]:
			cab.append(Vector3(s * x, top, mid - half * 1.4))
			cab.append(Vector3(s * x, top, mid + half * 1.5))
			cab.append(Vector3(s * x * 0.78, p.size.y, mid - half * 0.8))
			cab.append(Vector3(s * x * 0.78, p.size.y, mid + half))
		_shape(body, cab)


static func _moto_shapes(body: RigidBody3D, p: VehicleParams) -> void:
	var l := p.size.z * 0.46
	var pts := PackedVector3Array()
	for s: float in [-1.0, 1.0]:
		pts.append(Vector3(s * 0.08, 0.22, -0.3))
		pts.append(Vector3(s * 0.08, 0.22, 0.3))
		pts.append(Vector3(s * 0.17, 0.55, -l))
		pts.append(Vector3(s * 0.17, 0.55, l))
		pts.append(Vector3(s * 0.17, 0.85, -l * 0.6))
		pts.append(Vector3(s * 0.17, 0.85, l * 0.9))
	_shape(body, pts)
	var bar := BoxShape3D.new()
	bar.size = Vector3(p.size.x * 0.9, 0.08, 0.1)
	var c := CollisionShape3D.new()
	c.shape = bar
	c.position = Vector3(0, p.size.y - 0.12, -p.wheelbase * 0.35)
	body.add_child(c)


static func _shape(body: RigidBody3D, pts: PackedVector3Array) -> void:
	var hull := ConvexPolygonShape3D.new()
	hull.points = pts
	var c := CollisionShape3D.new()
	c.shape = hull
	body.add_child(c)
	if body.physics_material_override == null:
		var m := PhysicsMaterial.new()
		m.friction = 0.35
		m.bounce = 0.05
		body.physics_material_override = m
