class_name Session
extends Node3D
## Uma sessão de direção: aula, simulado, exame ou modo livre. Monta mapa,
## veículo, trânsito, pedestres, fiscalização e a regra do modo. Cada sistema tem
## `setup(session)` e só conversa com os outros por aqui ou por `Events`.

const PARTS := {
	"world": "res://src/world/world_map.gd",
	"sky": "res://src/env/sky_env.gd",
	"traffic": "res://src/traffic/traffic_system.gd",
	"people": "res://src/people/people_system.gd",
	"soundscape": "res://src/audio/soundscape.gd",
	"hud": "res://src/ui/hud/hud.gd",
}
const MODES := {
	"aula": "res://src/school/lesson_mode.gd",
	"simulado": "res://src/exam/exam_mode.gd",
	"exame": "res://src/exam/exam_mode.gd",
	"livre": "res://src/school/free_mode.gd",
}

var config: Dictionary = {}
var net: RoadNet
var users := RoadUsers.new()
var vehicle: SimVehicle
var driver: PlayerDriver
var camera: CameraRig
var cabin: Cabin
var law: LawMonitor
var mode: SessionMode
var world: Node3D
var sky: Node
var traffic: Node
var people: Node
var soundscape: Node
var hud: Node
var elapsed := 0.0
var meters := 0.0
var crashes := 0
var running := false
var rng := RandomNumberGenerator.new()


## Monta tudo. Um passo por quadro para a tela de carga continuar viva.
func build() -> void:
	rng.seed = int(config.get("seed", randi()))
	Climate.apply(config.get("climate", "dia"))
	net = RoadNet.load_map(config.map)
	world = _part("world")
	await get_tree().process_frame
	sky = _part("sky")
	spawn_vehicle(config.vehicle, start_transform())
	law = LawMonitor.new()
	law.name = "Law"
	add_child(law)
	law.setup(self)
	await get_tree().process_frame
	traffic = _part("traffic")
	people = _part("people")
	await get_tree().process_frame
	camera = CameraRig.new()
	camera.name = "Camera"
	add_child(camera)
	camera.setup(self)
	soundscape = _part("soundscape")
	mode = load(MODES[config.kind]).new()
	mode.name = "Mode"
	add_child(mode)
	mode.setup(self)
	if DisplayServer.get_name() != "headless" or config.get("hud", false):
		hud = _part("hud")
	await get_tree().process_frame


## Chamado quando a tela clareia.
func begin() -> void:
	running = true
	Human.patient = true
	mode.start()


func _exit_tree() -> void:
	Human.patient = false


func _part(id: String) -> Node:
	var path: String = PARTS[id]
	if not ResourceLoader.exists(path):
		push_warning("Session: falta %s" % path)
		return null
	var n: Node = load(path).new()
	n.name = id.capitalize()
	add_child(n)
	n.setup(self)
	return n


func start_transform() -> Transform3D:
	var spot: String = config.get("spot", "")
	if spot.is_empty():
		spot = route().get("start", "")
	if not net.spots.has(spot):
		spot = "start"
	return net.spots[spot]


## Percurso escolhido ({} se não houver).
func route() -> Dictionary:
	var ref: String = config.get("route", "")
	if ref.is_empty() and config.kind == "aula":
		# A aula começa onde começa o percurso do primeiro passo de rua.
		for st: Dictionary in Catalog.get_def("lessons", config.lesson).get("steps", []):
			if st.do == "route":
				ref = st.id
				break
	return {} if ref.is_empty() else GoalRoute.find_route(net, ref)


## Cria o veículo do jogador (ou troca, no modo livre).
func spawn_vehicle(id: String, xf: Transform3D) -> void:
	if vehicle:
		users.remove(driver.user)
		driver.free()
		vehicle.free()             # A cabine é filha do veículo e vai junto.
	vehicle = SimVehicle.create(id)
	vehicle.name = "Player"
	add_child(vehicle)
	vehicle.place(xf)
	vehicle.crashed.connect(_on_crashed)
	driver = PlayerDriver.new()
	driver.name = "Driver"
	add_child(driver)
	driver.setup(self, vehicle)
	cabin = Cabin.new()
	cabin.setup(self)


## Recoloca o veículo parado na via mais próxima (queda, capotamento, preso).
func recover_vehicle() -> void:
	var at := net.nearest(vehicle.global_position)
	var xf := start_transform()
	if not at.is_empty():
		var l: RoadLane = at.lane
		var d := l.dir(at.s)
		xf = Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), l.point(at.s))
	vehicle.place(xf)
	vehicle.blinker = 0
	law.reset_tracking()
	if traffic and traffic.has_method("clear_around"):
		traffic.clear_around(xf.origin, 18.0)


func in_closed_area() -> bool:
	return not Catalog.get_def("maps", config.map).get("traffic", true)


## Aviso sonoro curto da sessão (acerto, fim de exercício).
func sound(id: StringName) -> void:
	Sfx.ui(id)


func _on_crashed(kind: StringName, speed: float, other: Node) -> void:
	crashes += 1
	Events.player_crashed.emit(kind, speed, other)


func _physics_process(delta: float) -> void:
	if running:
		elapsed += delta
		meters += absf(vehicle.forward_speed) * delta


## Parte comum de todo relatório. O modo completa com result, score e comments.
func base_report() -> Dictionary:
	return {"kind": config.kind, "cat": config.get("cat", ""), "vehicle": config.vehicle, "map": config.map,
		"lesson": config.get("lesson", ""), "route": config.get("route", ""), "state": Student.state_id(),
		"climate": config.get("climate", "dia"), "seconds": elapsed, "km": meters / 1000.0, "crashes": crashes,
		"infractions": law.records.duplicate(true)}
