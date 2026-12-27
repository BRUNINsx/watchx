class_name LessonGoal
extends RefCounted
## Um passo de aula. `tick` devolve &"" (segue), &"ok" ou &"fail" (com `reason`).
## Este arquivo cobre os passos simples; percursos com cones, vagas e ruas têm
## arquivo próprio.

var mode: LessonMode
var session: Session
var v: SimVehicle
var step: Dictionary
var reason := ""
var warn := ""
var progress := -1.0
var marker: Variant = null
var _held := 0.0
var _from := Vector3.ZERO


static func make(m: LessonMode, s: Dictionary) -> LessonGoal:
	var g: LessonGoal
	match String(s.do):
		"course", "hill":
			g = GoalCourse.new()
		"park":
			g = GoalPark.new()
		"route", "boarding":
			g = GoalRoute.new()
		_:
			g = LessonGoal.new()
	g.mode = m
	g.session = m.session
	g.v = m.session.vehicle
	g.step = s
	return g


func begin() -> void:
	_from = v.global_position


func end() -> void:
	pass


func tick(dt: float) -> StringName:
	match String(step.do):
		"prep":
			return _all_ready()
		"engine":
			return _hold(v.engine_on == bool(step.on), 0.3, dt)
		"gear":
			return _hold(v.gear == int(step.gear) if v.has_clutch() else v.selector == &"D", 0.4, dt)
		"handbrake":
			return _hold((v.handbrake > 0.5) == bool(step.on) or v.is_moto(), 0.3, dt)
		"lights":
			return _hold(v.headlight == int(step.level), 0.4, dt)
		"wiper":
			return _hold(v.wiper > 0 or v.is_moto(), 0.4, dt)
		"stop":
			warn = "O motor morreu. Embreagem no fundo antes de parar." if step.get("engine", false) and not v.engine_on else ""
			return _hold(v.speed_kmh < 0.6 and (v.engine_on or not step.get("engine", false)), float(step.hold), dt)
		"speed":
			var inside := v.speed_kmh >= float(step.min) and v.speed_kmh <= float(step.max)
			warn = "" if inside else ("Um pouco mais rápido." if v.speed_kmh < float(step.min) else "Devagar: alivie o acelerador.")
			return _hold(inside, float(step.hold), dt)
		"creep", "move", "pull":
			return _travel()
	return &"ok"


func _hold(cond: bool, need: float, dt: float) -> StringName:
	_held = _held + dt if cond else 0.0
	progress = clampf(_held / need, 0.0, 1.0) if need > 1.0 else -1.0
	return &"ok" if _held >= need else &""


func _all_ready() -> StringName:
	var left: Array[String] = []
	for id: String in step.ids:
		if not session.driver.prep_ok(StringName(id)):
			left.append(id)
	progress = 1.0 - float(left.size()) / maxf(step.ids.size(), 1)
	return &"ok" if left.is_empty() else &""


func _travel() -> StringName:
	var d := v.global_position.distance_to(_from)
	progress = clampf(d / float(step.dist), 0.0, 1.0)
	warn = ""
	if step.has("max") and v.speed_kmh > float(step.max):
		warn = "Rápido demais para este exercício."
		_from = v.global_position
	if step.do == "creep" and v.input.throttle > 0.05:
		warn = "Sem acelerador: só a embreagem."
		_from = v.global_position
	return &"ok" if d >= float(step.dist) else &""
