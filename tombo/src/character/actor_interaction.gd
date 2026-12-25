class_name ActorInteraction
extends RefCounted
## Acha o ponto de interação mais próximo, mostra o texto e executa. Também
## cuida de estar sentado: banco ou veículo.

const REACH := 1.5
const SCAN_EVERY := 6
## Quadril em relação à raiz nos clipes sentados (medido): altura e recuo.
const DIVE_SPIN := 0.8
const DIVE_MAX := 12.0
const SEAT_HIP := Vector3(0.0, 0.54, 0.32)
const SEAT_PAD := 0.1          # do assento ao centro do quadril

var a: Actor
var target: Node3D

var _query := PhysicsShapeQueryParameters3D.new()
var _tick := 0
var _prompt := ""
var _seated_time := 0.0
## Assento de móvel em uso e onde estava ao sentar.
var _chair: Node3D
var _on_chair := false
var _chair_at := Vector3.ZERO


func _init(actor: Actor) -> void:
	a = actor
	var s := SphereShape3D.new()
	s.radius = REACH
	_query.shape = s
	_query.collision_mask = Layers.INTERACT
	_query.collide_with_areas = true
	_query.collide_with_bodies = false


func step(_delta: float) -> void:
	_tick -= 1
	if _tick <= 0 and a.is_controlled():
		_tick = SCAN_EVERY
		_scan()
	if a.intent.interact_pressed and not a.hands.is_busy() and is_instance_valid(target):
		if target.has_method("bottom"):
			a.parkour.start_ladder(target)
		else:
			(target as Interactable).interact(a)
		_show("")


func _scan() -> void:
	target = null
	if a.hands.hold == ActorHands.Hold.CARRY:
		_show("Arremessar")
		return
	if a.mode != Actor.Mode.CONTROLLED or not a.is_on_floor():
		_show("")
		return
	_query.transform.origin = a.global_position + Vector3.UP * 0.9 + a.forward() * 0.35
	var best := -INF
	for r: Dictionary in a.get_world_3d().direct_space_state.intersect_shape(_query, 12):
		var area := r.collider as Area3D
		var pts := 0.0
		if area is Interactable:
			if not (area as Interactable).can_interact(a):
				continue
			pts = area.priority
		elif not area.has_method("bottom"):
			continue
		pts -= area.global_position.distance_to(a.global_position) * 0.1
		if pts > best:
			best = pts
			target = area
	if target == null:
		_show("")
	else:
		_show((target as Interactable).prompt if target is Interactable else "Subir escada")


func _show(text: String) -> void:
	if text != _prompt and a.is_player:
		_prompt = text
		Events.interact_prompt.emit(text)


# --- Sentar -------------------------------------------------------------------------

func sit_at(xf: Transform3D, chair: Node3D = null) -> void:
	_begin_seat()
	_chair = chair
	_on_chair = chair != null
	_chair_at = xf.origin
	var flat := Basis(Vector3.UP, xf.basis.get_euler().y)
	a.global_transform = Transform3D(flat, xf.origin + Vector3.UP * SEAT_PAD - flat * SEAT_HIP * float(a.look.get("height", 1.0)))
	a.reset_physics_interpolation()
	a.animator.play_action(&"Sitting_Idle_Loop", 0.3)


func enter_vehicle(v: Vehicle, seat: int) -> void:
	if a.vehicle or (seat == 0 and v.driver):
		return
	var node := v.seat_node(seat)
	if node.get_children().any(func(n: Node) -> bool: return n is Actor):
		return
	if a.mode == Actor.Mode.RAGDOLL or a.mode == Actor.Mode.RECOVERING:
		a.ragdoll.deactivate()
	_begin_seat()
	a.vehicle = v
	a.vehicle_seat = seat
	a.reparent(node, false)
	a.transform = Transform3D(Basis(), -SEAT_HIP)
	a.reset_physics_interpolation()
	a.animator.play_action(&"Driving_Loop", 0.2)
	if seat == 0:
		v.set_driver(a)
	if a.is_player and Game.is_playing():
		Game.gameplay.set_control_target(v)


func _begin_seat() -> void:
	a.hands.release()
	a.emotes.cancel()
	a.velocity = Vector3.ZERO
	a.capsule.disabled = true
	_on_chair = false
	a.locomotion.reset()
	a.set_mode(Actor.Mode.SEATED)
	_seated_time = 0.0
	target = null
	_show("Sair" if a.is_player else "")


func step_seated(delta: float) -> void:
	_seated_time += delta
	if a.vehicle == null and (_chair_gone() or a.hit_sensor.check(delta)):
		if a.mode == Actor.Mode.SEATED:
			a.go_ragdoll(Vector3.UP)
		return
	if _seated_time < 0.3:
		return
	if a.vehicle:
		if not is_instance_valid(a.vehicle):
			a.vehicle = null
			leave_seat()
		elif a.is_player and a.is_controlled() and Input.is_action_just_pressed("veh_eject"):
			exit_vehicle(a.vehicle.linear_velocity + a.vehicle.global_basis.y * 9.0)
		elif a.intent.interact_pressed:
			exit_vehicle()
	elif a.intent.interact_pressed or a.intent.wants_jump() or a.intent.move.length() > 0.5:
		a.intent.consume_jump()
		var out := a.global_position + a.forward() * 0.55 + Vector3.UP * 0.1
		leave_seat()
		a.global_position = out
		a.reset_physics_interpolation()


## O móvel foi arrancado, tombou ou quebrou debaixo de quem estava sentado.
func _chair_gone() -> bool:
	if not _on_chair:
		return false
	return not is_instance_valid(_chair) or not _chair.is_inside_tree() \
		or _chair.global_basis.y.y < 0.8 or _chair.global_position.distance_to(_chair_at) > 0.3


## Desfaz o vínculo com o assento sem decidir para onde o corpo vai.
## `tilt`: mantém a inclinação do banco (o ragdoll nasce na pose em que estava).
func leave_seat(tilt := false) -> void:
	var v := a.vehicle
	a.vehicle = null
	if v and is_instance_valid(v):
		if v.driver == a:
			v.set_driver(null)
		var xf := a.global_transform
		a.reparent(Game.gameplay.world if Game.is_playing() else v.get_parent(), true)
		var basis := xf.basis.orthonormalized() if tilt else Basis(Vector3.UP, xf.basis.get_euler().y)
		# Gira em torno do quadril: em torno do pé, a cabeça furava o teto.
		a.global_transform = Transform3D(basis, xf * SEAT_HIP - basis * SEAT_HIP)
	a.capsule.disabled = false
	a.animator.set_state("stand", 0.2)
	a.set_mode(Actor.Mode.CONTROLLED)
	_show("")


func exit_vehicle(launch := Vector3.ZERO) -> void:
	var v := a.vehicle
	if v == null:
		if a.mode == Actor.Mode.SEATED:
			leave_seat()
			if launch != Vector3.ZERO:
				a.go_ragdoll(launch)
		return
	var v_vel := v.linear_velocity
	var out := v.exit_transform(a.vehicle_seat)
	leave_seat(launch != Vector3.ZERO)
	if a.is_player and Game.is_playing():
		Game.gameplay.set_control_target(a)
	if launch != Vector3.ZERO:
		_launch(v, launch)
		return
	a.global_transform = Transform3D(Basis(Vector3.UP, out.basis.get_euler().y), out.origin)
	a.reset_physics_interpolation()
	a.velocity = v_vel
	if v_vel.length() > 5.0:
		a.go_ragdoll(Vector3.UP * 0.5)      # pulou com o carro andando


## Sai pelo para-brisa: por um instante o corpo ignora o próprio carro.
func _launch(v: Vehicle, launch: Vector3) -> void:
	a.velocity = launch
	a.go_ragdoll(Vector3.ZERO, Vector3.INF, 1.2)
	for b in a.ragdoll.bones:
		b.add_collision_exception_with(v)
	# Mergulha de cabeça pelo vidro; ereto, o topo da cabeça furava o teto.
	var flat := Vector3(launch.x, 0.0, launch.z)
	if flat.length() > launch.y:
		a.ragdoll.spin(Vector3.UP.cross(flat.normalized()) * minf(flat.length() * DIVE_SPIN, DIVE_MAX))
	# Por id: o carro ou o corpo pode sumir antes do prazo.
	_touch_again(a.get_tree(), a.ragdoll.get_instance_id(), v.get_instance_id())


## Volta a colidir com o carro osso a osso, só quem já saiu de dentro dele: ligar
## a colisão com o corpo atravessado na lataria o cospe a centenas de m/s.
static func _touch_again(tree: SceneTree, rag_id: int, car_id: int, wait := 0.45) -> void:
	tree.create_timer(wait, false, true).timeout.connect(func() -> void:
		var rag := instance_from_id(rag_id) as Ragdoll
		var car := instance_from_id(car_id) as Vehicle
		if rag == null or car == null:
			return
		var half := car.spec.size * 0.5 + Vector3.ONE * 0.15
		var inside := 0
		for b in rag.bones:
			var p := (car.to_local(b.global_position) - Vector3.UP * car.spec.size.y * 0.5).abs()
			if rag.active and p.x < half.x and p.y < half.y and p.z < half.z:
				inside += 1
			else:
				b.remove_collision_exception_with(car)
		if inside > 0:
			_touch_again(tree, rag_id, car_id, 0.2))
