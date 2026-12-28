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
		if session.mode is LessonMode and stuck_after < INF:
			# Aula parada no mesmo passo por tempo demais: não vai andar mais.
			if session.mode.index != _step:
				_step = session.mode.index
				_step_t = _t
			elif _t - _step_t > stuck_after:
				return false
		await tree.physics_frame
	return not report.is_empty()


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
			_cruise(v, 0.0)
			if v.speed_kmh < 0.2:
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
