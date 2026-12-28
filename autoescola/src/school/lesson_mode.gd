class_name LessonMode
extends SessionMode
## Aula prática: passos lidos de data/lessons.json. O instrutor explica, corrige na
## hora, repete o exercício quando dá errado e ajusta a dificuldade ao aluno.

const PASS := 60
const RETRY_COST := 6
const STALL_COST := 3
const HARSH := 3.8                 ## m/s²: tranco para quem está em pé no ônibus.

var lesson: Dictionary
var steps: Array = []
var index := -1
var goal: LessonGoal
var score := 100
var cones_down := 0
## > 1 = folga maior. Sobe quando o aluno erra o mesmo exercício e cai quando ele
## já fez esta aula com nota alta.
var ease_factor := 1.0
var goals_done: Array = []
var comments: Array = []
var _fails := 0
var _waiting := ""                 ## id da caixa aberta
var _harsh_t := 0.0
var _last_v := 0.0
var _hint_t := 0.0


func setup(s: Session) -> void:
	super(s)
	lesson = Catalog.get_def("lessons", s.config.lesson)
	steps = lesson.steps
	for id: String in lesson.get("mute", []):
		s.law.muted[id] = true
	ease_factor = _start_ease()
	s.vehicle.stalled.connect(func() -> void: _stalled())
	s.vehicle.fell.connect(func() -> void: _fail_step("A moto caiu." if s.vehicle.is_moto() else "O veículo capotou."))
	Events.infraction.connect(_on_infraction)
	Events.player_crashed.connect(_on_crash)


func _start_ease() -> float:
	var st := Student.lesson_state(session.config.get("cat", ""), lesson.id)
	if int(st.best) >= 90:
		return 0.95
	return 1.12 if int(st.times) >= 2 and not st.passed else 1.0


func start() -> void:
	_next()


func _next() -> void:
	if goal:
		goal.end()
		goal = null
	index += 1
	_fails = 0
	cones_down = 0
	if index >= steps.size():
		_wrap_up()
		return
	var st: Dictionary = steps[index]
	match String(st.do):
		"talk":
			_open({"id": "fala", "who": "instrutor", "title": st.title, "text": st.text, "buttons": [{"id": "ok", "label": "Continuar", "primary": true}]})
			Voice.speak(&"instrutor", st.text)
		"ask":
			var buttons: Array = []
			for i in st.options.size():
				buttons.append({"id": str(i), "label": st.options[i]})
			_open({"id": "pergunta", "who": "instrutor", "title": "Responda", "text": st.text, "buttons": buttons})
			Voice.speak(&"instrutor", st.text)
		_:
			_begin_goal()


func _begin_goal() -> void:
	var st: Dictionary = steps[index]
	# Passos que não existem neste veículo (engatar marcha no automático ainda existe: D).
	if st.do == "handbrake" and session.vehicle.is_moto():
		_next()
		return
	goal = LessonGoal.make(self, st)
	goal.begin()
	_hint_t = 0.0
	if st.has("say"):
		say(&"instrutor", st.say)


func _open(box: Dictionary) -> void:
	_waiting = box.id
	dialog.emit(box)


func answer(box_id: String, button: String) -> void:
	_waiting = ""
	match box_id:
		"fala", "explica":
			_next()
		"pergunta":
			var st: Dictionary = steps[index]
			var ok := int(button) == int(st.right)
			if not ok:
				lose(8, "Errou uma pergunta: %s" % st.text)
			goals_done.append({"text": st.text, "ok": ok})
			_open({"id": "explica", "who": "instrutor", "title": "Isso mesmo" if ok else "Não é bem assim",
				"text": st.why if ok else "A resposta é: %s. %s" % [String(st.options[int(st.right)]).to_lower(), st.why],
				"buttons": [{"id": "ok", "label": "Continuar", "primary": true}]})
		"repetir":
			if button == "sair":
				_wrap_up()
			elif button == "demo":
				_demonstrate()
			else:
				_begin_goal()


func _physics_process(delta: float) -> void:
	if ended or goal == null or not session.running or _waiting != "":
		return
	if lesson.get("comfort", false):
		_comfort(delta)
	var r := goal.tick(delta)
	if r == &"ok":
		var st: Dictionary = steps[index]
		if st.do in ["course", "hill", "park", "route", "boarding"]:
			goals_done.append({"text": st.get("say", ""), "ok": true})
			session.sound(&"ok")
		_next()
	elif r == &"fail":
		_fail_step(goal.reason)
	else:
		_hint_t += delta
		if _hint_t > 14.0 and steps[index].has("hint"):
			_hint_t = -30.0
			say(&"instrutor", steps[index].hint)


func _fail_step(why: String) -> void:
	if goal == null or _waiting != "" or ended:
		return
	_fails += 1
	ease_factor = minf(ease_factor + 0.08, 1.35)
	lose(RETRY_COST, why)
	goal.end()
	if session.driver.pilot:
		session.driver.pilot = null
	var tip: String = steps[index].get("hint", "")
	var buttons := [{"id": "de_novo", "label": "Tentar de novo", "primary": true}]
	if steps[index].do in ["course", "hill"] and _fails >= 2:
		buttons.append({"id": "demo", "label": "Ver o instrutor fazer"})
	if _fails >= 3:
		buttons.append({"id": "sair", "label": "Encerrar a aula"})
	if not steps[index].get("place", false):
		session.recover_vehicle()
	_open({"id": "repetir", "who": "instrutor", "title": "Vamos de novo", "text": (why + " " + tip).strip_edges(), "buttons": buttons})


func place_vehicle(xf: Transform3D) -> void:
	var v := session.vehicle
	v.place(xf)
	v.blinker = 0
	session.law.reset_tracking()
	if session.traffic and session.traffic.has_method("clear_around"):
		session.traffic.clear_around(xf.origin, 18.0)


## O instrutor assume os pedais e mostra o exercício; não conta para o aluno.
func _demonstrate() -> void:
	var c: Dictionary = session.net.courses.get(steps[index].id, {})
	_begin_goal()
	goal.end()
	goal = null
	say(&"instrutor", "Observe. Agora eu faço.")
	var pilot := CoursePilot.new()
	pilot.setup(c, steps[index])
	session.law.enabled = false
	session.driver.pilot = pilot
	pilot.finished.connect(func() -> void:
		session.driver.pilot = null
		session.law.enabled = true
		_open({"id": "repetir", "who": "instrutor", "title": "Sua vez", "text": steps[index].get("hint", "Agora tente você."),
			"buttons": [{"id": "de_novo", "label": "Tentar", "primary": true}]}))


## Perde pontos da aula. Texto vazio não aparece no relatório.
func lose(points: int, why: String) -> void:
	score = maxi(score - points, 0)
	if why != "" and points > 0 and why not in comments:
		comments.append(why)


func _stalled() -> void:
	if session.driver.pilot or goal == null:
		return
	lose(STALL_COST, "Deixou o motor morrer.")
	if not Events.said.has_connections() or randf() < 0.75:
		say(&"instrutor", ["Morreu, acontece. Embreagem no fundo, ligue de novo.", "Solte a embreagem mais devagar no ponto em que ela puxa."][randi() % 2])


func _on_infraction(r: Dictionary) -> void:
	lose(int(r.weight) * 3, "")
	say(&"instrutor", "%s. %s" % [r.title, r.how])


func _on_crash(kind: StringName, speed: float, _other: Node) -> void:
	if kind == &"ped":
		comments.append("Um pedestre foi atingido: a aula foi encerrada.")
		score = 0
		_wrap_up()
	elif kind != &"prop" and speed > 1.0:
		lose(10, "Houve uma batida.")


func _comfort(dt: float) -> void:
	var a := (session.vehicle.forward_speed - _last_v) / dt
	_last_v = session.vehicle.forward_speed
	_harsh_t = _harsh_t + dt if absf(a) > HARSH else 0.0
	if _harsh_t > 0.25:
		_harsh_t = -3.0
		lose(5, "Trancos e freadas fortes com passageiros em pé.")
		say(&"instrutor", "Mais suave. Há passageiros em pé.")


func _wrap_up() -> void:
	if ended:
		return
	var complete := index >= steps.size() and score >= PASS
	var r := session.base_report()
	r.result = "concluida" if complete else "incompleta"
	r.score = score
	r.goals = goals_done
	r.points = session.law.points()
	r.max_points = -1
	r.comments = comments
	if complete:
		r.comments.push_front("Aula concluída. Você soma %d minutos simulados." % int(lesson.minutes))
	elif index >= steps.size():
		r.comments.push_front("Você chegou ao fim, mas a nota ficou abaixo de %d. Vale repetir." % PASS)
	finish(r)


func hud_state() -> Dictionary:
	var st: Dictionary = steps[index] if index >= 0 and index < steps.size() else {}
	return {"title": lesson.title, "objective": st.get("say", ""), "detail": goal.detail if goal and goal.detail != "" else st.get("hint", ""), "coach": true,
		"progress": goal.progress if goal else -1.0, "marker": goal.marker if goal else null, "warn": goal.warn if goal else "",
		"cones": cones_down, "step": index + 1, "steps": steps.size(), "points": -1, "max_points": -1, "timer": -1, "score": score}
