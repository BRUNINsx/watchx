extends SandboxTestBase
## Desfazer cada tipo de operação, e as ferramentas de edição.

var item: Variant
var paint: Variant


func open(slot := "") -> void:
	await super.open(slot)
	item = load("res://src/sandbox/core/sandbox_item.gd")
	paint = load("res://src/sandbox/core/sandbox_paint.gd")


## Usa a ferramenta como o jogador: seleção em `list` e um toque no botão.
func _use(tool_id: String, list: Array, button := "primary") -> void:
	var m: Variant = rig.mode
	# Olha para o céu: vale a seleção.
	rig.look(Vector3(0, 5, 20), Vector3(0, 30, 40))
	m.selection.set_items(list)
	m.select_tool(tool_id)
	m.tool.call(button + "_pressed")
	m.tool.call(button + "_released")


func _count(kind := "prop") -> int:
	return rig.mode.world.count(kind)


func t_create_and_delete() -> bool:
	await open()
	var m: Variant = rig.mode
	rig.look(Vector3(0, 2, 6), Vector3(0, 0, 0))
	m.choose_item({"kind": "prop", "id": "t_caixa", "name": "Caixa"})
	await press("tool_primary")
	check(_count() == 1, "cria no ponto da mira")
	var made: Variant = m.world.entities().filter(func(e: Node3D) -> bool: return e.get("prop_id") == "t_caixa")[0]
	await sim(0.5)
	near(made.global_position.y, 0.25, 0.03, "nasce encostado no chão")
	var uid: int = m.world.uid_of(made)
	m.undo_last()
	check(_count() == 0, "desfazer criar")

	var e: Variant = rig.prop("t_caixa", Vector3(0, 0.25, 0))
	uid = m.world.uid_of(e)
	paint.apply(e, "#ff4d3d")
	item.set_scale(e, 2.0)
	_use("delete", [e])
	await process_frame
	check(_count() == 0, "exclui")
	m.undo_last()
	var back: Variant = m.world.find(uid)
	check(back != null and _count() == 1, "desfazer excluir traz de volta com o mesmo número")
	check(paint.color_of(back) == "#ff4d3d" and is_equal_approx(back.scale_factor, 2.0), "com cor e tamanho")
	await close()
	return true


func t_move_rotate_scale() -> bool:
	await open()
	var m: Variant = rig.mode
	var e: Variant = rig.prop("t_caixa", Vector3(0, 0.25, 0))
	await sim(0.3)
	var start: Vector3 = e.global_position
	m.selection.set_items([e])
	m.select_tool("move")
	rig.look(Vector3(0, 2, 6), Vector3(0, 0.25, 0))
	await press("tool_primary")
	rig.look(Vector3(0, 2, 6), Vector3(2, 0, 1))
	await sim(0.2)
	await press("tool_primary")
	near(e.global_position.distance_to(Vector3(2, 0.26, 1)), 0.0, 0.1, "mover pousa no ponto da mira")
	check(not item.is_frozen(e), "e volta a ser solto")
	m.undo_last()
	near(e.global_position.distance_to(start), 0.0, 0.01, "desfazer mover")

	_use("rotate", [e])
	near(rad_to_deg(e.global_basis.get_euler().y), 45.0, 0.5, "gira 45°")
	m.undo_last()
	near(e.global_basis.get_euler().y, 0.0, 0.01, "desfazer girar")

	_use("scale", [e])
	near(e.scale_factor, 1.25, 0.001, "aumenta")
	near(e.mass, 10.0 * pow(1.25, 3.0), 0.01, "massa ao cubo")
	near(e.global_position.y - 0.25 * 1.25, start.y - 0.25, 0.01, "base não afunda")
	for i in 12:
		_use("scale", [e])
	near(e.scale_factor, 4.0, 0.001, "para em 4x")
	for i in 30:
		_use("scale", [e], "secondary")
	near(e.scale_factor, 0.25, 0.001, "para em 0,25x")
	for i in 43:
		m.undo_last()
	near(e.scale_factor, 1.0, 0.001, "43 passos desfeitos voltam ao original")
	await close()
	return true


func t_states() -> bool:
	await open()
	var m: Variant = rig.mode
	var e: Variant = rig.prop("t_caixa", Vector3(0, 4, 0))
	_use("freeze", [e])
	await sim(0.5)
	near(e.global_position.y, 4.0, 0.05, "congela no ar")
	m.undo_last()
	await sim(0.3)
	check(e.global_position.y < 3.8, "desfazer congelar deixa cair")

	_use("physics", [e])
	check(not item.has_physics(e) and e.freeze, "física desligada vira cenário")
	m.select_tool("gun")
	rig.look(e.global_position + Vector3(0, 1, 4), e.global_position)
	m.tool.primary_pressed()
	check(not m.gun.is_holding(), "Mão não pega cenário")
	m.undo_last()
	check(item.has_physics(e) and not e.freeze, "desfazer física")

	await sim(1.5)
	_use("collision", [e])
	var other: Variant = rig.prop("t_caixa", e.global_position + Vector3(0, 1.0, 0))
	await sim(1.5)
	near(other.global_position.y, 0.25, 0.05, "sem colisão, a outra caixa atravessa")
	near(e.global_position.y, 0.25, 0.05, "mas o mapa ainda segura")
	rig.look(e.global_position + Vector3(0, 1, 4), e.global_position)
	check(m.aim.entity != null, "e a mira ainda encontra")
	m.undo_last()
	check(item.is_solid(e) and e.collision_layer == 2, "desfazer colisão")
	await close()
	return true


func t_paint_impulse_explosion_link() -> bool:
	await open()
	var m: Variant = rig.mode
	var a: Variant = rig.prop("t_caixa", Vector3(0, 0.25, 0))
	var b: Variant = rig.prop("t_caixa", Vector3(1, 0.25, 0))
	await sim(0.3)
	var mesh: MeshInstance3D = a.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.mesh != null)[0]
	var original := mesh.get_active_material(0)
	_use("paint", [a, b])
	check((mesh.get_active_material(0) as BaseMaterial3D).albedo_color.is_equal_approx(Color("#35c2ff")), "pinta")
	check(mesh.get_active_material(0) != original, "sem mudar o material dos outros")
	m.undo_last()
	check(mesh.get_active_material(0) == original, "desfazer pintar")

	var at: Vector3 = a.global_position
	_use("impulse", [a], "secondary")
	await sim(0.4)
	check(a.global_position.y > 1.0, "impulso para cima (y=%.2f)" % a.global_position.y)
	m.undo_last()
	near(a.global_position.distance_to(at), 0.0, 0.01, "desfazer impulso devolve ao lugar")

	await sim(0.2)
	m.selection.clear()
	m.select_tool("explode")
	rig.look(Vector3(0.5, 3, 5), Vector3(0.5, 0, 0))
	m.tool.primary_pressed()
	await sim(0.4)
	check(a.global_position.distance_to(at) > 1.0, "explosão espalha (%.1f m)" % a.global_position.distance_to(at))
	m.undo_last()
	near(a.global_position.distance_to(at), 0.0, 0.02, "desfazer explosão")

	m.selection.set_items([a, b])
	m.select_tool("weld")
	m.tool.action("all", true)
	check(m.links.all().size() == 1, "solda a seleção")
	m.undo_last()
	check(m.links.all().is_empty(), "desfazer soldar")
	await close()
	return true


func t_duplicate_copies_state() -> bool:
	await open()
	var m: Variant = rig.mode
	var a: Variant = rig.prop("t_caixa", Vector3(0, 3, 0))
	var b: Variant = rig.prop("t_caixa", Vector3(0, 3.6, 0))
	paint.apply(a, "#4fd17a")
	item.set_scale(a, 1.5)
	a.extra = 7
	item.set_frozen(a, true)
	m.links.connect_bodies("weld", b, Vector3(0, 3.4, 0), a, Vector3(0, 3.4, 0))
	_use("duplicate", [a, b])
	check(_count() == 4 and m.links.all().size() == 2, "copia as peças e a ligação entre elas")
	var twin: Variant = m.selection.items()[0]
	check(twin != a and is_equal_approx(twin.scale_factor, 1.5) and paint.color_of(twin) == "#4fd17a", "copia tamanho e cor")
	check(item.is_frozen(twin) and twin.extra == 7, "copia congelado e o estado do objeto")
	m.undo_last()
	check(_count() == 2 and m.links.all().size() == 1, "desfazer duplicar")
	await close()
	return true


func t_gun_move_is_undoable() -> bool:
	await open()
	var m: Variant = rig.mode
	var e: Variant = rig.prop("t_caixa", Vector3(0, 0.25, 0))
	await sim(0.3)
	var at: Vector3 = e.global_position
	rig.look(Vector3(0, 1.5, 6), at)
	await press("tool_primary")
	rig.look(Vector3(0, 1.5, 6), Vector3(3, 3, 0))
	await sim(1.0)
	m.undo_last()
	check(not m.gun.is_holding(), "desfazer no meio larga o objeto")
	near(e.global_position.distance_to(at), 0.0, 0.01, "e o devolve ao lugar")
	await close()
	return true


func t_body_limit() -> bool:
	await open()
	var m: Variant = rig.mode
	var quality: Variant = root.get_node("Quality")
	var values: Dictionary = quality.values
	quality.values = values.merged({"bodies": 20, "ragdolls": 2}, true)
	var said := []
	root.get_node("Events").toast.connect(func(t: String) -> void: said.append(t))
	for i in 30:
		rig.prop("t_caixa", Vector3(i, 0.3, 0))
	check(m.world.body_count() <= 20, "não passa do limite (%d de 20)" % m.world.body_count())
	check(said.any(func(t: String) -> bool: return "Cena cheia" in t), "avisa que encheu")
	_use("duplicate", m.world.entities().filter(func(e: Node3D) -> bool: return e.get("prop_id") != null).slice(0, 1))
	check(m.world.body_count() <= 20, "duplicar também respeita")
	quality.values = values.merged({"bodies": 200, "ragdolls": 2}, true)
	for i in 5:
		rig.actor(Vector3(i, 0.1, 5))
	check(m.world.count("actor") == 2, "limite de personagens")
	quality.values = values
	await close()
	return true


## Objetos do jogo usam o shader do cenário; veículo usa a própria pintura.
func t_paint_real_things() -> bool:
	await open()
	var c: Variant = rig.prop("barril", Vector3(0, 0.05, 0))
	var v: Variant = rig.car(Vector3(5, 0.05, 0))
	await sim(0.2)
	_use("paint", [c, v])
	var mesh: MeshInstance3D = c.find_children("*", "MeshInstance3D", true, false)[0]
	var m: Variant = mesh.get_active_material(0)
	check(m.get_shader_parameter("pintura") == Color.html("#35c2ff"), "barril real muda de cor")
	check(v.visual.body_material.get_shader_parameter("paint") == Color("#35c2ff"), "veículo muda de cor")
	rig.mode.undo_last()
	check(mesh.get_active_material(0) != m, "desfazer devolve a cor do barril")
	check(v.visual.body_material.get_shader_parameter("paint") != Color("#35c2ff"), "e a do veículo")
	await close()
	return true
