extends TestBase
## Objetos: catálogo completo, dano por energia, cacos, estado e estabilidade.

var factory: GDScript
var arena: Node3D


## Chão novo para cada teste.
func _arena() -> void:
	factory = load("res://src/world/prop_factory.gd")
	if arena:
		arena.free()
	arena = Node3D.new()
	root.add_child(arena)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 2, 200)
	cs.shape = box
	floor_body.add_child(cs)
	arena.add_child(floor_body)
	floor_body.position.y = -1.0


func _prop(id: String, pos: Vector3, yaw := 0.0) -> RigidBody3D:
	var p: RigidBody3D = factory.call("create", id)
	arena.add_child(p)
	p.call("teleport", Transform3D(Basis(Vector3.UP, yaw), pos))
	return p


func t_every_prop_is_complete() -> bool:
	_arena()
	var catalog: Node = root.get_node("Catalog")
	var ids: Array = catalog.call("ids", "props")
	check(ids.size() >= 35, "catálogo com 35+ objetos (%d)" % ids.size())
	var no_mesh: Array[String] = []
	var no_shape: Array[String] = []
	var bad_size: Array[String] = []
	var fallen: Array[String] = []
	var made: Dictionary = {}
	var i := 0
	for id: String in ids:
		var p := _prop(id, Vector3((i % 8) * 11.0 - 40.0, 0.02, int(i / 8.0) * 13.0 - 40.0))
		i += 1
		var meshes := p.find_children("*", "MeshInstance3D", true, false)
		if meshes.is_empty() or meshes.any(func(m: MeshInstance3D) -> bool: return m.mesh == null or m.mesh.get_surface_count() == 0):
			no_mesh.append(id)
		if p.get_shape_owners().is_empty():
			no_shape.append(id)
		else:
			var body: MeshInstance3D = meshes[0]
			var size: Array = p.def.size
			var dims := body.get_aabb().size
			for a in 3:
				if absf(dims[a] - float(size[a])) > maxf(0.16, float(size[a]) * 0.16):
					bad_size.append("%s eixo %d malha %.2f dados %.2f" % [id, a, dims[a], size[a]])
		made[id] = p
	check(no_mesh.is_empty(), "todos têm malha %s" % str(no_mesh))
	check(no_shape.is_empty(), "todos têm colisão %s" % str(no_shape))
	check(bad_size.is_empty(), "malha e medidas batem %s" % str(bad_size))
	await sim(4.0)
	var awake: Array[String] = []
	for id: String in made:
		var p: RigidBody3D = made[id]
		if p.def.category == "mapa":
			continue
		if p.call("is_toppled") or absf(p.global_position.y) > 0.08:
			fallen.append("%s y=%.2f" % [id, p.global_position.y])
		if not p.sleeping and not p.def.has("mech"):
			awake.append(id)
	check(fallen.is_empty(), "todos ficam de pé apoiados no chão %s" % str(fallen))
	check(awake.is_empty(), "todos dormem parados %s" % str(awake))
	return true


func t_box_falls_and_sleeps() -> bool:
	_arena()
	var p := _prop("caixote", Vector3(0, 1.2, 0))
	await sim(3.0)
	near(p.global_position.y, 0.0, 0.03, "caixote cai e para no chão")
	check(p.sleeping, "caixote dorme")
	check(p.health > 0.4, "queda de 1,2 m não quebra (vida %.2f)" % p.health)
	return true


func t_breaks_by_energy() -> bool:
	_arena()
	var weak := _prop("caixote", Vector3(0, 0, 0))
	var strong := _prop("caixote", Vector3(4, 0, 0))
	var log := {"broken": 0, "impact": 0}
	strong.connect("broken", func(_p: Node) -> void: log.broken += 1)
	root.get_node("Events").connect("impact", func(i: RefCounted) -> void:
		if i.get("tag") == &"caixote" and i.get("kind") == 3:
			log.impact += 1)
	weak.call("take_hit", 60.0, Vector3.UP * 0.5, Vector3.RIGHT)
	strong.call("take_hit", 2000.0, Vector3(4, 0.5, 0), Vector3.RIGHT)
	await sim(0.2)
	check(is_instance_valid(weak) and not weak.is_broken, "energia baixa não quebra")
	check(log.broken == 1 and log.impact == 1, "energia alta quebra e avisa uma vez (%s)" % str(log))
	check(not is_instance_valid(strong) or strong.is_queued_for_deletion(), "objeto solto quebrado sai de cena")
	# Batida de verdade: caixote grande a 16 m/s contra um pequeno parado.
	var target := _prop("caixote", Vector3(20, 0, 0))
	var ram := _prop("bloco_concreto", Vector3(26, 0.2, 0))
	await sim(0.3)
	ram.linear_velocity = Vector3(-16, 0, 0)
	await sim(0.8)
	check(not is_instance_valid(target) or target.is_broken, "batida física a 16 m/s quebra")
	return true


func t_same_hit_counts_once() -> bool:
	_arena()
	var p := _prop("caixote", Vector3.ZERO)
	p.call("take_hit", 300.0, Vector3.ZERO, Vector3.RIGHT)
	var after: float = p.health
	p.call("take_hit", 300.0, Vector3.ZERO, Vector3.RIGHT)
	near(p.health, after, 0.001, "relato repetido da mesma batida não soma")
	return true


func t_debris_limit() -> bool:
	_arena()
	var limit: int = root.get_node("Quality").call("debris_limit")
	for i in 24:
		var p := _prop("caixote_g", Vector3((i % 6) * 3.0, 0, int(i / 6.0) * 3.0))
		p.call("break_apart", p.global_position, Vector3.UP, 3000.0)
	await sim(0.2)
	var pool: Node = (load("res://src/world/debris_pool.gd") as GDScript).call("of", arena)
	var count: int = pool.call("active_count")
	check(count > 0 and count <= limit, "cacos dentro do limite (%d de %d)" % [count, limit])
	await sim(9.0)
	check(int(pool.call("active_count")) == 0, "cacos somem depois de um tempo")
	return true


func t_state_round_trip() -> bool:
	_arena()
	var a := _prop("caixote", Vector3(3, 2, -5), 0.7)
	a.call("set_scale_factor", 1.5)
	a.freeze = true
	a.call("take_hit", 500.0, a.global_position, Vector3.RIGHT)
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(a.call("serialize")))
	var b: RigidBody3D = factory.call("create", parsed.id)
	arena.add_child(b)
	b.call("apply_state", parsed)
	check(b.global_transform.is_equal_approx(a.global_transform), "posição e rotação voltam")
	near(b.scale_factor, 1.5, 0.001, "escala volta")
	near(b.mass, 22.0 * 3.375, 0.1, "massa acompanha a escala")
	near(b.health, a.health, 0.001, "vida volta")
	check(b.freeze, "congelado volta")
	var fan := _prop("ventilador", Vector3(8, 0, 0))
	fan.mechanism.active = false
	fan.mechanism.strength = 2.0
	var copy := _prop("ventilador", Vector3(12, 0, 0))
	copy.call("apply_state", JSON.parse_string(JSON.stringify(fan.call("serialize"))))
	check(not copy.mechanism.active and is_equal_approx(copy.mechanism.strength, 2.0), "mecanismo guarda ligado/força")
	return true


func t_scaled_collision() -> bool:
	_arena()
	var p := _prop("caixote", Vector3(0, 0.05, 0))
	p.call("set_scale_factor", 2.0)
	var top := _prop("pneu", Vector3(0, 5, 0))
	await sim(3.0)
	near(top.global_position.y, 1.8, 0.12, "objeto apoia no topo do caixote ampliado")
	return true


func t_pile_is_stable() -> bool:
	_arena()
	var pile: Array[RigidBody3D] = []
	# Pirâmide de 30: 4x4 + 3x3 + 2x2 + 1.
	var y := 0.0
	for n: int in [4, 3, 2, 1]:
		for ix in n:
			for iz in n:
				pile.append(_prop("caixa_papelao", Vector3((ix - (n - 1) * 0.5) * 0.62, y, (iz - (n - 1) * 0.5) * 0.62)))
		y += 0.601
	var start: Array[Vector3] = []
	for p in pile:
		start.append(p.global_position)
	await sim(5.0)
	var worst := 0.0
	for i in pile.size():
		worst = maxf(worst, pile[i].global_position.distance_to(start[i]))
	check(pile.size() == 30 and worst < 0.06, "pilha de 30 caixas parada por 5 s (maior desvio %.3f m)" % worst)
	check(pile.all(func(p: RigidBody3D) -> bool: return p.sleeping), "a pilha dorme")
	return true


## Carro parado aguenta esbarrão e explode com batida de verdade.
func t_parked_car_explodes() -> bool:
	await _arena()
	var car := _prop("carro_parado", Vector3(0, 0.05, 0))
	var near := _prop("caixote", Vector3(2.6, 0.05, 0))
	await sim(1.0)
	check(car.global_position.y < 0.1 and car.linear_velocity.length() < 0.1, "apoia nas rodas (y %.2f)" % car.global_position.y)
	car.take_hit(20000.0, car.global_position + Vector3.UP * 0.5, Vector3.LEFT)
	await sim(0.2)
	check(not car.is_broken, "esbarrão de 20 kJ não explode")
	car.take_hit(120000.0, car.global_position + Vector3.UP * 0.5, Vector3.LEFT)
	await sim(0.3)
	check(not is_instance_valid(car) or car.is_broken, "batida de 120 kJ explode")
	check(not is_instance_valid(near) or near.is_broken or near.global_position.distance_to(Vector3(2.6, 0.05, 0)) > 0.8, "explosão empurra o que está ao lado")
	return true
