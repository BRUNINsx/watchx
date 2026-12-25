extends TestBase
## Mecanismos precisam funcionar soltos no Sandbox, sem mapa.

var factory: GDScript
var arena: Node3D


func _arena() -> void:
	factory = load("res://src/world/prop_factory.gd")
	if arena:
		arena.free()
	arena = Node3D.new()
	root.add_child(arena)
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 2, 200)
	cs.shape = box
	floor_body.add_child(cs)
	arena.add_child(floor_body)
	floor_body.position.y = -1.0


func _prop(id: String, pos: Vector3) -> RigidBody3D:
	var p: RigidBody3D = factory.call("create", id)
	arena.add_child(p)
	p.call("teleport", Transform3D(Basis(), pos))
	return p


func t_trampoline() -> bool:
	_arena()
	_prop("trampolim", Vector3.ZERO)
	var ball := _prop("melancia", Vector3(0, 3.0, 0))
	ball.health = 1000.0
	var top := 0.0
	var touched := false
	for i in 300:
		await physics_frame
		touched = touched or ball.linear_velocity.y > 2.0
		if touched:
			top = maxf(top, ball.global_position.y)
	check(top > 2.5, "trampolim devolve a queda (subiu a %.2f m)" % top)
	return true


func t_fan() -> bool:
	_arena()
	_prop("ventilador", Vector3.ZERO)
	var box := _prop("caixa_papelao", Vector3(0, 0, -2.0))
	var off := _prop("ventilador", Vector3(20, 0, 0))
	off.mechanism.active = false
	var still := _prop("caixa_papelao", Vector3(20, 0, -2.0))
	await sim(2.0)
	check(box.global_position.z < -4.0, "ventilador empurra a caixa (z=%.1f)" % box.global_position.z)
	near(still.global_position.z, -2.0, 0.05, "desligado não empurra")
	return true


func t_hammers() -> bool:
	_arena()
	_prop("martelo", Vector3.ZERO)
	var box := _prop("caixote", Vector3(-2.6, 0.0, 0.0))
	box.health = 1000.0
	_prop("pendulo", Vector3(20, 0, 0))
	var ball := _prop("barril", Vector3(20, 0, 0))
	var peak := 0.0
	for i in 300:
		await physics_frame
		peak = maxf(peak, ball.linear_velocity.length())
	check(box.global_position.distance_to(Vector3(-2.6, 0, 0)) > 1.5, "martelo giratório arremessa (%.1f m)" % box.global_position.distance_to(Vector3(-2.6, 0, 0)))
	check(peak > 4.0, "marreta de pêndulo arremessa (%.1f m/s)" % peak)
	return true


func t_conveyor() -> bool:
	_arena()
	_prop("esteira", Vector3.ZERO)
	var box := _prop("caixa_papelao", Vector3(0, 0.45, 1.6))
	await sim(1.0)
	check(box.global_position.z < 0.2, "esteira carrega para -Z (z=%.2f)" % box.global_position.z)
	return true


func t_platforms() -> bool:
	_arena()
	_prop("plataforma_movel", Vector3.ZERO)
	var rider := _prop("caixote", Vector3(-2, 0.45, 0))
	_prop("elevador", Vector3(20, 0, 0))
	var up := _prop("caixote", Vector3(20, 0.45, 0))
	await sim(3.5)
	check(rider.global_position.x > 1.4, "plataforma leva a carga (x=%.2f)" % rider.global_position.x)
	check(up.global_position.y > 3.8, "elevador sobe a carga (y=%.2f)" % up.global_position.y)
	return true


func t_cannon() -> bool:
	_arena()
	var gun := _prop("canhao", Vector3.ZERO)
	var muzzle: Vector3 = gun.mechanism.muzzle_position()
	var ball := _prop("melancia", muzzle - Vector3.UP * 0.17)
	ball.freeze = true
	await sim(0.6)
	ball.freeze = false
	var peak := 0.0
	for i in 60:
		await physics_frame
		peak = maxf(peak, ball.linear_velocity.length() if is_instance_valid(ball) else 0.0)
	check(peak > 15.0, "canhão dispara o que está na boca (%.1f m/s)" % peak)
	check(gun.find_children("*", "Area3D", true, false).any(func(a: Node) -> bool: return a.get("prompt") == "Entrar no canhão"), "canhão tem interação de entrar")
	return true


func t_explosion() -> bool:
	_arena()
	var barrel := _prop("barril_explosivo", Vector3.ZERO)
	var crate := _prop("caixote", Vector3(2.0, 0, 0))
	var far := _prop("caixote", Vector3(30, 0, 0))
	var cone := _prop("cone", Vector3(0, 0, 3.0))
	await sim(0.3)
	barrel.call("take_hit", 900.0, Vector3.UP * 0.4, Vector3.RIGHT)
	await sim(0.4)
	check(not is_instance_valid(crate) or crate.is_broken, "explosão quebra o caixote ao lado")
	check(cone.global_position.length() > 4.0, "explosão arremessa o cone (%.1f m)" % cone.global_position.length())
	near(far.global_position.x, 30.0, 0.02, "longe não sente")
	return true


func t_mechanism_scales() -> bool:
	_arena()
	var p := _prop("plataforma_movel", Vector3.ZERO)
	p.call("set_scale_factor", 2.0)
	await sim(0.2)
	var load_box := _prop("caixote", Vector3(-4, 1.2, 0))
	await sim(1.0)
	near(load_box.global_position.y, 0.8, 0.12, "mesa ampliada segura a carga")
	return true
