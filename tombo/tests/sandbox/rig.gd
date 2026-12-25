extends RefCounted
## Partida de Sandbox num mapa de teste, com fábricas de corpos simples. Os
## testes carregam este arquivo em tempo de execução, quando os autoloads existem.

const PROPS := [
	{"id": "t_caixa", "name": "Caixa", "category": "construcao", "mass": 10.0, "size": [0.5, 0.5, 0.5]},
	{"id": "t_viga", "name": "Viga", "category": "construcao", "mass": 60.0, "size": [3.0, 0.3, 0.3]},
	{"id": "t_bloco", "name": "Bloco de concreto", "category": "obstaculos", "mass": 400.0, "size": [1.0, 1.0, 1.0]},
]

var game: Gameplay
var mode: SandboxMode


static func install(prop_list: Array = PROPS) -> void:
	for p: Dictionary in prop_list:
		if not Catalog.has("props", p.id):
			Catalog._tables["props"][p.id] = p
			Catalog._order["props"].append(p.id)
	if not Catalog.has("maps", "arena_teste"):
		Catalog._tables["maps"]["arena_teste"] = {"id": "arena_teste", "name": "Arena", "scene": "res://tests/sandbox/arena.tscn"}
	if not Catalog.has("emotes", "t_pose"):
		Catalog._tables["emotes"]["t_pose"] = {"id": "t_pose", "name": "Pose", "kind": "pose"}


## Só o objeto é simples; carro e personagem são os do jogo.
static func use_fakes(m: SandboxMode) -> void:
	var real: Callable = m.world.make_prop
	m.world.make_prop = func(id: String) -> Node3D:
		if not id.begins_with("t_"):
			return real.call(id)
		var p: Prop = load("res://tests/sandbox/crate.gd").new()
		p.setup(id)
		return p


func start(tree: SceneTree, slot := "") -> void:
	install()
	Game.mode = Game.Mode.SANDBOX
	Game.session = {"map": "arena_teste", "scene_slot": slot, "vehicle": ""}
	game = Gameplay.new()
	tree.root.add_child(game)
	mode = game.mode
	use_fakes(mode)
	while not game.is_ready:
		await tree.process_frame


func stop(tree: SceneTree) -> void:
	game.queue_free()
	await tree.process_frame
	await tree.process_frame


func prop(id: String, at: Vector3) -> Node3D:
	return mode.world.spawn("prop", id, Transform3D(Basis.IDENTITY, at))


func actor(at: Vector3) -> Node3D:
	return mode.world.spawn("actor", "", Transform3D(Basis.IDENTITY, at))


func car(at: Vector3) -> Node3D:
	return mode.world.spawn("vehicle", "compacto", Transform3D(Basis.IDENTITY, at))


## Põe a câmera em `from` olhando para `to` (câmera livre, sem personagem).
func look(from: Vector3, to: Vector3) -> void:
	mode.set_flying(true)
	game.camera.set_process(false)
	game.camera.global_transform = Transform3D.IDENTITY
	game.camera.camera.global_transform = Transform3D(Basis.looking_at(to - from), from)
	mode.aim.update(mode.tool.aim_skip())


## Osso físico pelo nome do esqueleto.
func bone(a: Actor, bone_name: String) -> RigidBody3D:
	for b in a.ragdoll.bones:
		if b.bone_idx == a.skeleton.find_bone(bone_name):
			return b
	return null
