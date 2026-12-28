class_name LawMonitor
extends Node
## Observa o veículo do jogador e registra infrações. Este nó só junta as leituras
## (faixa, retenção, velocidade); cada grupo de regras fica em src/law/detect.
## O QUE é infração, com artigo e gravidade, está em data/lei.

const STEP := 0.05                 ## 20 leituras por segundo.
const REPEAT_GAP := 8.0            ## O mesmo erro contínuo conta uma vez só.

var session: Session
var records: Array[Dictionary] = []
## Aulas desligam regras que não fazem sentido no exercício (ids de infração).
var muted: Dictionary = {}
var enabled := true

# Leituras do passo atual, usadas pelos detectores
var v: SimVehicle
var net: RoadNet
var pos := Vector3.ZERO
var fwd := Vector3.FORWARD
var guide: RouteGuide             ## Percurso orientado, se houver.
var loc: Dictionary = {}           ## RoadNet.locate do centro ({} fora da pista).
var lane: RoadLane
var s := 0.0
var front_s := 0.0                 ## Posição do para-choque dianteiro na faixa.
var rear_s := 0.0
var speed := 0.0                   ## km/h
var moving := 0.0                  ## Segundos seguidos em movimento.
var stopped := 0.0                 ## Segundos seguidos parado.
var blink_side := 0
var blink_time := 0.0              ## Há quanto tempo a seta atual está ligada.
var blink_meters := 0.0
var last_blink := 0                ## Última seta usada e há quanto tempo apagou.
var last_blink_age := INF
var is_moto := false

var _detectors: Array[RefCounted] = []
var _acc := 0.0
var _last_time: Dictionary = {}
var _hint := -1


func setup(sess: Session) -> void:
	session = sess
	net = sess.net
	_detectors = [DetectSetup.new(), DetectSpeed.new(), DetectStops.new(), DetectLanes.new(), DetectTurns.new(), DetectOthers.new()]
	watch(sess.vehicle)


## Trocar de veículo no modo livre recomeça as leituras.
func watch(vehicle: SimVehicle) -> void:
	v = vehicle
	is_moto = v.is_moto()
	moving = 0.0
	stopped = 0.0
	_hint = -1
	for d in _detectors:
		d.reset(self)
	v.gear_grind.connect(_detectors[0].on_grind.bind(self))
	v.crashed.connect(_detectors[5].on_crash.bind(self))
	_read(0.0)


## Depois de recolocar o veículo (nova tentativa de um exercício).
func reset_tracking() -> void:
	for d in _detectors:
		d.reset(self)
	_hint = -1
	moving = 0.0
	_read(0.0)


func _physics_process(delta: float) -> void:
	if not session.running or not enabled:
		return
	_acc += delta
	if _acc < STEP - 0.001:
		return
	_read(_acc)
	for d in _detectors:
		d.tick(self, _acc)
	_acc = 0.0


func _read(dt: float) -> void:
	pos = v.global_position
	fwd = -v.global_basis.z
	speed = v.speed_kmh
	if speed > 1.5:
		moving += dt
		stopped = 0.0
	elif speed < 0.6:
		stopped += dt
		moving = 0.0
	loc = _on_route(net.locate(pos, fwd, _hint))
	lane = loc.get("lane")
	if lane:
		_hint = lane.id
		s = loc.s
		front_s = s + v.size().z * 0.5
		rear_s = s - v.size().z * 0.5
	var b := 0 if v.hazard else v.blinker
	if b != blink_side:
		if blink_side != 0:
			last_blink = blink_side
			last_blink_age = 0.0
		blink_side = b
		blink_time = 0.0
		blink_meters = 0.0
	blink_time += dt
	blink_meters += speed / 3.6 * dt
	last_blink_age += dt


## A seta para `side` esteve ligada antes da manobra? Vale a que acabou de desarmar.
func signaled(side: int, min_time := 1.0) -> bool:
	return (blink_side == side and blink_time >= min_time) or (last_blink == side and last_blink_age < 4.0)


## Distância até o próximo cruzamento à frente (INF se longe).
func junction_ahead() -> float:
	if lane == null:
		return INF
	if lane.junction >= 0:
		return 0.0
	if lane.next.is_empty() or net.lanes[lane.next[0]].junction < 0:
		return INF
	return lane.length - front_s


## Via urbana com postes: define farol alto e afins.
func urban() -> bool:
	return Catalog.get_def("maps", session.config.map).get("lit", true) and (lane == null or lane.limit <= 70.0)


func in_yard() -> bool:
	return not net.zone_at(pos, &"yard").is_empty()


## Registra. `gap` evita contar duas vezes o mesmo erro contínuo.
func commit(id: String, note := "", gap := REPEAT_GAP) -> Dictionary:
	if not enabled or muted.has(id) or session.elapsed - float(_last_time.get(id, -INF)) < gap:
		return {}
	_last_time[id] = session.elapsed
	var r := Law.record(id, note, Student.state_id())
	if r.is_empty():
		return r
	r.time = session.elapsed
	records.append(r)
	Events.infraction.emit(r)
	return r


## Troca um registro por outro mais grave do mesmo episódio (velocidade).
func upgrade(old: Dictionary, id: String, note: String) -> Dictionary:
	var i := records.find(old)
	if i < 0:
		return commit(id, note, 0.0)
	var r := Law.record(id, note, Student.state_id())
	r.time = old.time
	records[i] = r
	Events.infraction.emit(r)
	return r


func points() -> int:
	return Law.verdict(records, Student.state_id()).points


## No cruzamento, reto e conversão começam no mesmo ponto. Enquanto não dá para
## distinguir, vale a que está no percurso.
func _on_route(at: Dictionary) -> Dictionary:
	if guide == null or at.is_empty() or (at.lane as RoadLane).junction < 0:
		return at
	for k in range(guide.index, mini(guide.index + 3, guide.path.size())):
		var l := net.lanes[guide.path[k]]
		if l == at.lane:
			return at
		if l.junction != (at.lane as RoadLane).junction:
			continue
		var pr := l.project(pos)
		if pr.z < 1.3 * 1.3 and l.dir(pr.x).dot(fwd) > 0.8:
			return {"lane": l, "s": pr.x, "side": pr.y, "aligned": l.dir(pr.x).dot(fwd), "inside": true}
	return at
