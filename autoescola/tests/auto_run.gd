class_name AutoRun
extends RefCounted
## Sobe uma sessão de verdade (mapa, física, trânsito) e dirige pelos pedais, como
## um aluno que sabe a matéria. Usado para provar que aulas e exames têm fim.

var tree: SceneTree
var session: Session
var report: Dictionary = {}
var dialogs: Array = []
var trace: Array[String] = []
var bot: RouteBot
var course: CoursePilot
var parker: ParkBot
var _goal: LessonGoal
var _t := 0.0
var stuck_after := INF             ## s no mesmo passo de aula até desistir.
var _step := -1
var _step_t := 0.0


func open(t: SceneTree, cfg: Dictionary) -> void:
	tree = t
	session = Session.new()
	session.config = cfg.merged({"detached": true})
	t.root.add_child(session)
	await session.build()
	if session.world == null:
		_flat_ground()
	session.mode.finished.connect(func(r: Dictionary) -> void: report = r)
	session.mode.dialog.connect(func(d: Dictionary) -> void: dialogs.append(d))
	if session.traffic == null:
		for l: Dictionary in session.net.lights:
			for ph: Dictionary in l.phases:
				for g: StringName in ph.groups:
					session.net.set_light(g, &"green")
	session.begin()
	tree.root.get_node("Events").infraction.connect(func(r: Dictionary) -> void:
		trace.append("%.0fs FALTA %s, antes:\n      %s" % [_t, r.get("id", "?"), "\n      ".join(_front.filter(func(t: String) -> bool: return t.contains(" EU ")).slice(-12))]))
	session.vehicle.crashed.connect(func(kind: StringName, speed: float, other: Node) -> void:
		var v := session.vehicle
		var rel := (other as Node3D).global_position * v.global_transform if other is Node3D else Vector3.ZERO
		trace.append("%.0fs BATEU %s a %.1f m/s em %s, relativo %s, meu %.1f km/h, pos %s, %s" % [_t, kind, speed, other.name if other else "?", rel.snapped(Vector3.ONE * 0.1), v.speed_kmh, v.global_position.snapped(Vector3.ONE * 0.1), bot.state if bot else "-"])
		trace.append("%.0fs BATEU antes:\n      %s" % [_t, "\n      ".join(_front)])
		for u in session.users.near(v.global_position, 14.0, session.users.player):
			trace.append("%.0fs BATEU   perto: %s v=%.1f rumo %.1f lado %.1f frente %.1f faixa %d (eu %d, trajeto %d, s %.1f)" % [_t, u.kind, u.speed(), rad_to_deg(u.forward.angle_to(-v.global_basis.z)), (u.pos - v.global_position).dot(v.global_basis.x), (u.pos - v.global_position).dot(-v.global_basis.z), u.lane, session.law.lane.id if session.law.lane else -1, bot.guide.path[bot.guide.index] if bot else -1, session.law.s])
		)


## Enquanto o cenário não existe, um chão plano serve para testar regras e percurso.
func _flat_ground() -> void:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = WorldBoundaryShape3D.new()
	b.add_child(c)
	b.collision_layer = Layers.WORLD
	session.add_child(b)


func close() -> void:
	session.queue_free()
	await tree.process_frame
	await tree.process_frame


## Roda até o relatório sair ou estourar o tempo de jogo.
func run(max_seconds: float) -> bool:
	var n := int(max_seconds * Engine.physics_ticks_per_second)
	for i in n:
		if not report.is_empty():
			return true
		_t += 1.0 / Engine.physics_ticks_per_second
		_answer()
		_drive()
		if i % 30 == 0:
			_note_front()
		_note_curb()
		if session.mode is LessonMode and stuck_after < INF:
			# Aula parada no mesmo passo por tempo demais: não vai andar mais.
			if session.mode.index != _step:
				_step = session.mode.index
				_step_t = _t
			elif _t - _step_t > stuck_after * (3.5 if session.mode.steps[_step].do == "route" else 1.0):
				return false
		await tree.physics_frame
	return not report.is_empty()


var _front: Array[String] = []

## Guarda os últimos segundos de quem estava à frente, para explicar uma batida.
func _note_front() -> void:
	var v := session.vehicle
	if session.law.lane and bot:
		_front.append("%.1f EU faixa %d trajeto %s i%d seta %d merge %.1f x%.1f z%.1f rumo %.0f %s" % [_t, session.law.lane.id, bot.guide.path.slice(maxi(bot.guide.index - 1, 0), bot.guide.index + 4), bot.guide.index, v.blinker, bot._merge, v.global_position.x, v.global_position.z, v.global_rotation_degrees.y, bot.state])
	for u in session.users.near(v.global_position - v.global_basis.z * 12.0, 14.0, session.users.player):
		var d := u.pos - v.global_position
		if u.kind != &"ped" and absf(d.dot(v.global_basis.x)) < 4.5:
			_front.append("%.1f %s%s v%.1f f%.1f l%.1f fx%d | eu v%.1f s%.0f %s" % [_t, u.kind, " estac" if u.parked else "", u.speed(), d.dot(-v.global_basis.z), d.dot(v.global_basis.x), u.lane, v.forward_speed, session.law.s, bot.state if bot else ""])
	_front = _front.slice(-60)


func _answer() -> void:
	while not dialogs.is_empty():
		var d: Dictionary = dialogs.pop_front()
		trace.append("%.0fs caixa %s: %s" % [_t, d.id, str(d.get("text", "")).left(110)])
		var b: String = d.buttons[0].id
		if d.id == "pergunta":
			b = str(int(session.mode.steps[session.mode.index].right))
		session.mode.answer(d.id, b)


func _use(p: RefCounted) -> void:
	if session.driver.pilot != p:
		session.driver.pilot = p


func _drive() -> void:
	var v := session.vehicle
	if session.mode is LessonMode:
		_lesson(v, session.mode)
	else:
		_exam(v, session.mode)


func _route_bot(guide: RouteGuide) -> void:
	if bot == null or bot.guide != guide:
		bot = RouteBot.new()
		bot.setup(session, guide)
	_use(bot)


func _exam(v: SimVehicle, m: ExamMode) -> void:
	match m.phase:
		ExamMode.Phase.PREPARE, ExamMode.Phase.DRIVE:
			if bot == null:
				_route_bot(m.guide)
				bot.prepare()
			_route_bot(m.guide)
		ExamMode.Phase.PARK:
			if parker == null:
				parker = ParkBot.new()
				parker.setup(session, m.spot, true)
			_use(parker)


func _lesson(v: SimVehicle, m: LessonMode) -> void:
	var g := m.goal
	if g == null:
		return
	var st := g.step
	var fresh := g != _goal
	_goal = g
	if fresh:
		trace.append("%.0fs passo %d %s (nota %d)" % [_t, m.index, st.do, m.score])
		course = null
		parker = null
		if st.do in ["course", "hill"]:
			v.start_engine()
			course = CoursePilot.new()
			course.setup(session.net.courses[st.id], st)
			_use(course)
		elif st.do == "park":
			parker = ParkBot.new()
			parker.setup(session, (g as GoalPark).spot, false, st.get("nose_out", false))
			_use(parker)
		elif st.do != "route":
			session.driver.pilot = null
	match String(st.do):
		"route":
			var r := g as GoalRoute
			if r._park:
				if parker == null:
					parker = ParkBot.new()
					parker.setup(session, r._park.spot, false)
				_use(parker)
			else:
				_route_bot(r.guide)
		"prep":
			session.driver.prepare_all()
		"engine":
			if bool(st.on) != v.engine_on:
				if st.on: v.start_engine()
				else: v.stop_engine()
		"handbrake":
			v.handbrake = 1.0 if st.on else 0.0
		"lights":
			v.headlight = int(st.level)
		"wiper":
			v.wiper = 1
		"boarding":
			# Segue devagar até o meio do ponto; só então para e abre as portas.
			var zone := session.net.zone_at(v.global_position, StringName(st.zone))
			var center: Vector2 = (zone.rect as Rect2).get_center() if not zone.is_empty() else Vector2.ZERO
			var there: bool = not zone.is_empty() and (Vector3(center.x, 0, center.y) - v.global_position).dot(-v.global_basis.z) < 4.0
			_cruise(v, 0.0 if there or v.door_open else 8.0)
			if there and v.speed_kmh < 0.2:
				v.door_open = not (g as GoalRoute)._boarded
		"gear", "creep", "move", "pull", "speed", "stop":
			var kmh := 0.0
			if st.do == "speed":
				kmh = (float(st.min) + float(st.max)) * 0.5
			elif st.do in ["creep", "move", "pull"]:
				kmh = minf(float(st.get("max", 14.0)) * 0.7, 12.0)
			_cruise(v, kmh)
			_free.creep = st.do == "creep"
			if st.do == "gear":
				v.shift_to(int(st.gear))


## Segue a faixa em que está, na velocidade pedida.
var _free: RefCounted
func _cruise(v: SimVehicle, kmh: float) -> void:
	if _free == null:
		_free = CruiseBot.new()
	_free.session = session
	_free.kmh = kmh
	_use(_free)


class CruiseBot extends RefCounted:
	var session: Session
	var kmh := 0.0
	var pilot: RefCounted = load("res://src/vehicles/vehicle_pilot.gd").new()
	var _wait := 0.0
	var creep := false                 ## Sem acelerador: solta a embreagem devagar.
	var _foot := 1.0

	func drive(v: SimVehicle, dt: float) -> void:
		session.driver.note_look(&"left")
		session.driver.note_look(&"right")
		if kmh > 0.0 and v.handbrake > 0.0:
			v.blinker = -1
			_wait += dt
			if _wait > 1.6:
				v.handbrake = 0.0
				_wait = 0.0
		var at := session.net.locate(v.global_position, -v.global_basis.z)
		var p := v.front_point() - v.global_basis.z * 6.0
		if not at.is_empty():
			var l: RoadLane = at.lane
			var s := float(at.s) + v.size().z * 0.5 + 6.0
			p = l.point(minf(s, l.length))
			if s > l.length and not l.next.is_empty():
				p = session.net.lanes[l.next[0]].point(s - l.length)
		pilot.target_point = p
		pilot.target_speed = kmh / 3.6
		if not at.is_empty():
			# Curva fechada à frente: ninguém entra nela a 30 km/h com veículo pesado.
			var l: RoadLane = at.lane
			var k := 0.0
			while k < 30.0:
				var on := l
				var s := float(at.s) + k
				if s > l.length and not l.next.is_empty():
					on = session.net.lanes[l.next[0]]
					s -= l.length
				var c := on.curvature(clampf(s, 0.0, on.length))
				if c > 0.02:
					pilot.target_speed = minf(pilot.target_speed, sqrt((1.5 if v.size().z < 7.0 else 0.9) / c + 2.0 * k))
				k += 2.0
		pilot.drive(v, dt)
		if creep and v.has_clutch() and v.handbrake <= 0.0:
			if v.gear != 1:
				_foot = 1.0
				v.input.clutch = 1.0
				v.shift_to(1)
			_foot = move_toward(_foot, 0.0, dt * (0.12 if _foot < 0.75 else 0.6))
			v.input.clutch = _foot
			v.input.throttle = 0.0
			v.input.brake = 0.0


var _curb := -9.0
## Roda na guia: qual, em que ponto da faixa e a que distância do eixo dela.
func _note_curb() -> void:
	var v := session.vehicle
	for w in v.surfaces.size():
		if v.surfaces[w] in [&"sidewalk", &"grass"] and _t - _curb > 2.0 and not session.law.loc.is_empty():
			_curb = _t
			var wp: Vector3 = v.global_transform * v.params.wheels[w].anchor
			var l := session.law.lane
			var side := l.project(wp).y if l else 99.0
			trace.append("%.0fs GUIA roda %d %s em (%.1f, %.1f) faixa %d (%s) s %.1f/%.1f lateral %.2f meio %.2f %s" % [_t, w, v.params.wheels[w].anchor.snapped(Vector3.ONE * 0.1), wp.x, wp.z, l.id if l else -1, l.turn if l else "", session.law.s, l.length if l else 0.0, side, float(session.law.loc.get("side", 99.0)), v.surfaces[w]])
