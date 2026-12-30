class_name VehicleSeats
extends Node3D
## Ocupantes: assentos, portas de entrada, saída segura e arremesso.

const BELT_THRESHOLD := 24.0        ## m/s de variação que vence até o cinto.
const EJECT_THRESHOLD := 10.3       ## ~37 km/h contra um muro.
const EXIT_RADIUS := 0.3
const EXIT_HEIGHT := 1.7

var vehicle: Vehicle
var doors: Array[Interactable] = []

var _nodes: Array[Node3D] = []
var _timer := 0.0
var _capsule := CapsuleShape3D.new()


func setup(v: Vehicle) -> void:
	vehicle = v
	_capsule.radius = EXIT_RADIUS
	_capsule.height = EXIT_HEIGHT
	var p: Dictionary = v.def.get("physics", {})
	for s: Variant in p.get("seats", [[-0.35, 0.5, 0.0]]):
		var n := Marker3D.new()
		n.position = VehicleSpec.vec(s)
		n.rotation.x = deg_to_rad(float(p.get("recline", 0.0)))
		n.child_entered_tree.connect(_fit.bind(n, float(p.get("fit", 9.0))))
		add_child(n)
		_nodes.append(n)
	var door := VehicleSpec.vec(p.get("door", [-1.3, 0.8, 0.0]))
	for side in [1.0, -1.0]:
		var it := Interactable.attach(self, "Entrar", 0.95, Vector3(door.x * side, door.y, door.z))
		it.used.connect(_on_used)
		doors.append(it)


## Teto baixo e passageiro alto: encolhe uns centímetros quem não caberia, em vez
## de deixar o cabelo atravessar a lataria. `fit` = maior altura que cabe.
func _fit(who: Node, seat: Node3D, fit: float) -> void:
	if who is Actor:
		var tall := clampf(float((who as Actor).look.get("height", 1.0)), 0.9, 1.1)
		seat.scale = Vector3.ONE * minf(1.0, fit / tall)


## Todo mundo sentado, motorista e carona.
func occupants() -> Array[Actor]:
	var out: Array[Actor] = []
	for n in _nodes:
		for c in n.get_children():
			if c is Actor:
				out.append(c)
	if vehicle.driver and not vehicle.driver in out:
		out.append(vehicle.driver)
	return out


func count() -> int:
	return _nodes.size()


func node(index: int) -> Node3D:
	return _nodes[clampi(index, 0, _nodes.size() - 1)]


func _physics_process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.4
		refresh()


## Carro ocupado não oferece "Entrar"; de rodas para cima, oferece desvirar.
func refresh() -> void:
	var tipped := vehicle.is_inside_tree() and vehicle.global_basis.y.y < 0.35
	for d in doors:
		d.enabled = not vehicle.exploded and not vehicle.explosion.is_burning() and vehicle.driver == null and vehicle.linear_velocity.length_squared() < 9.0
		d.prompt = "Desvirar" if tipped else "Entrar"


func _on_used(actor: Actor) -> void:
	if vehicle.global_basis.y.y < 0.35:
		vehicle.flip_upright()
	elif vehicle.driver == null:
		vehicle.damage.parts.swing_door(&"door_l")
		actor.enter_vehicle(vehicle)


## Primeira posição livre em volta do carro: porta do motorista, a outra,
## atrás, na frente e, em último caso, em cima.
func exit_transform(index: int) -> Transform3D:
	var hx := vehicle.spec.size.x * 0.5 + EXIT_RADIUS + 0.15
	var hz := vehicle.spec.size.z * 0.5 + EXIT_RADIUS + 0.2
	var seat := node(index).position
	var first := -1.0 if seat.x <= 0.0 else 1.0
	var flat := Vector3(-vehicle.global_basis.z.x, 0, -vehicle.global_basis.z.z)
	if flat.length_squared() < 0.02:
		flat = Vector3.FORWARD
	var frame := Transform3D(Basis.looking_at(flat.normalized(), Vector3.UP), vehicle.global_transform * vehicle.spec.com)
	var space := vehicle.get_world_3d().direct_space_state
	for offset: Vector3 in [Vector3(first * hx, 0, seat.z), Vector3(-first * hx, 0, seat.z), Vector3(0, 0, hz), Vector3(0, 0, -hz)]:
		var spot: Variant = _free_spot(space, frame, offset)
		if spot != null:
			return Transform3D(frame.basis, spot)
	var top := vehicle.spec.size.y - vehicle.spec.com.y + 0.4
	return Transform3D(frame.basis, frame.origin + Vector3.UP * maxf(top, 1.0))


func _free_spot(space: PhysicsDirectSpaceState3D, frame: Transform3D, offset: Vector3) -> Variant:
	var above := frame * (offset + Vector3.UP * 0.9)
	var ray := PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * 4.0, Layers.WORLD | Layers.PROPS, [vehicle.get_rid()])
	var hit := space.intersect_ray(ray)
	var feet: Vector3 = hit.position if not hit.is_empty() else above + Vector3.DOWN * 1.2
	# Não atravessa parede: linha livre do banco até o ponto.
	var line := PhysicsRayQueryParameters3D.create(frame.origin + Vector3.UP * 0.3, above, Layers.WORLD, [vehicle.get_rid()])
	if not space.intersect_ray(line).is_empty():
		return null
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _capsule
	q.transform = Transform3D(Basis(), feet + Vector3.UP * (EXIT_HEIGHT * 0.5 + 0.06))
	q.collision_mask = Layers.SOLID
	return feet if space.intersect_shape(q, 1).is_empty() else null


## A batida decide se o motorista sai pelo para-brisa. `dv` = variação de
## velocidade do carro no espaço dele; `before` = velocidade antes do impacto.
func check_ejection(dv: Vector3, before: Vector3) -> void:
	if occupants().is_empty():
		return
	var limit := BELT_THRESHOLD if Settings.get_value("game/seat_belt") else EJECT_THRESHOLD
	# Pancada por trás empurra contra o banco; de lado, a porta segura mais.
	var force := maxf(dv.z, 0.0) + absf(dv.x) * 0.7 + absf(dv.y) * 0.45 + maxf(-dv.z, 0.0) * 0.35
	if force < limit:
		return
	var up := vehicle.global_basis.y
	var launch := before * 0.94 + up * clampf(before.length() * 0.16, 1.8, 6.0)
	eject.call_deferred(launch, dv)


func eject(launch: Vector3, dv: Vector3) -> void:
	var riders := occupants()
	if riders.is_empty():
		return
	var pane := &"glass_front"
	if absf(dv.x) > absf(dv.z) * 1.4:
		pane = &"glass_l" if dv.x > 0.0 else &"glass_r"
	vehicle.damage.glass.shatter(pane, launch)
	for who in riders:
		who.exit_vehicle(launch)


## Explosão: todo mundo voa, com ou sem cinto.
func throw_out(center: Vector3) -> void:
	for who in occupants():
		var out := who.global_position - center
		out.y = 0.0
		var side := out.normalized() if out.length_squared() > 0.01 else vehicle.global_basis.x
		who.exit_vehicle(Explosion.capped(vehicle.linear_velocity * 0.7 + Vector3.UP * randf_range(10.0, 13.0) + side * randf_range(5.0, 8.0)))
	if vehicle.driver:
		vehicle.set_driver(null)
