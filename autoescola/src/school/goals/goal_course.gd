class_name GoalCourse
extends LessonGoal
## Percurso no pátio: portões em ordem, cones que não podem cair, caixa de parada
## e, na ladeira, saída sem recuar.

const STALL_LIMIT := 5
const FAR := 30.0

var course: Dictionary
var field: ExerciseField
var _gate := 0
var _prev := 0.0
var _phase := &"gates"             ## gates | box | hold | leave
var _peak := 0.0
var _back := 0.0
var _hold_t := 0.0
var _hold_pos := Vector3.ZERO
var _slow_t := 0.0
var _stalls := 0


func begin() -> void:
	super()
	course = session.net.courses.get(step.id, {})
	if course.is_empty():
		push_error("Aula: exercício '%s' não existe no mapa" % step.id)
		return
	if step.get("place", false):
		mode.place_vehicle(course.start)
	field = ExerciseField.new()
	session.add_child(field)
	field.build(course.cones, [] if step.do == "hill" else course.gates, course.stop, mode.ease_factor)
	if not v.stalled.is_connected(_stall):
		v.stalled.connect(_stall)
	_arm()


func end() -> void:
	if v.stalled.is_connected(_stall):
		v.stalled.disconnect(_stall)
	if field:
		field.queue_free()
		field = null


func _stall() -> void:
	_stalls += 1


func _arm() -> void:
	if _gate < course.gates.size():
		_prev = _depth(course.gates[_gate])
		field.highlight(_gate)
		marker = course.gates[_gate].pos


## Quanto falta para cruzar o portão no sentido dele (negativo = ainda não).
func _depth(g: Dictionary) -> float:
	var f := Vector3.FORWARD.rotated(Vector3.UP, float(g.yaw))
	var d := (v.global_position - (g.pos as Vector3)).dot(f)
	return -d if step.get("reverse", false) else d


func tick(dt: float) -> StringName:
	if course.is_empty():
		return &"ok"
	mode.cones_down = field.fallen()
	_peak = maxf(_peak, v.speed_kmh)
	warn = "Devagar: até %d km/h neste exercício." % int(step.vmax) if step.has("vmax") and v.speed_kmh > float(step.vmax) * mode.ease_factor else ""
	if step.has("max_cones") and field.fallen() > int(step.max_cones):
		return _fail("Derrubou %d cone%s." % [field.fallen(), "s" if field.fallen() > 1 else ""])
	if _stalls >= STALL_LIMIT:
		return _fail("O motor morreu várias vezes.")
	if step.do == "hill":
		return _hill(dt)
	if _gate < course.gates.size():
		return _gates()
	if not course.stop.is_empty():
		return _box(dt)
	return &"ok"


func _fail(why: String) -> StringName:
	reason = why
	return &"fail"


func _gates() -> StringName:
	var g: Dictionary = course.gates[_gate]
	var now := _depth(g)
	progress = float(_gate) / maxf(course.gates.size(), 1)
	if _prev < 0.0 and now >= 0.0:
		var side := (v.global_position - (g.pos as Vector3)).dot(Vector3.RIGHT.rotated(Vector3.UP, float(g.yaw)))
		if absf(side) > float(g.width) * 0.5 * mode.ease_factor:
			return _fail("Passou por fora da marcação.")
		if step.has("vmin") and _gate == course.gates.size() - 1 and _peak < float(step.vmin) / mode.ease_factor:
			return _fail("Chegou a %d km/h. Este exercício pede %d km/h." % [roundi(_peak), int(step.vmin)])
		_gate += 1
		_arm()
		if _gate >= course.gates.size() and course.stop.is_empty():
			return &"ok"
		return &""
	if v.global_position.distance_to(g.pos) > maxf(FAR, _from.distance_to(g.pos) + 15.0):
		return _fail("Saiu do percurso.")
	_prev = now
	return &""


## Retângulo de parada: a frente do veículo tem de ficar dentro.
func _in_box(p: Vector3) -> bool:
	var b: Dictionary = course.stop
	var l := (p - (b.pos as Vector3)).rotated(Vector3.UP, -float(b.yaw))
	return absf(l.x) < float(b.width) * 0.5 + 0.3 and absf(l.z) < float(b.len) * 0.5 * mode.ease_factor


func _past_box() -> bool:
	var b: Dictionary = course.stop
	var f := Vector3.FORWARD.rotated(Vector3.UP, float(b.yaw)) * (-1.0 if step.get("reverse", false) else 1.0)
	return (v.front_point() - (b.pos as Vector3)).dot(f) > float(b.len) * 0.5 * mode.ease_factor + 0.2


func _box(dt: float) -> StringName:
	marker = course.stop.pos
	if step.has("vmin") and course.gates.is_empty() and _in_box(v.front_point()) and _peak < float(step.vmin) / mode.ease_factor:
		return _fail("Chegou a %d km/h. Este exercício pede %d km/h." % [roundi(_peak), int(step.vmin)])
	if _past_box():
		return _fail("Passou da caixa. Comece a frear antes.")
	return _hold(_in_box(v.front_point()) and v.speed_kmh < 0.6, 1.2, dt)


## Ladeira: parar na caixa, segurar e sair sem recuar.
func _hill(dt: float) -> StringName:
	match _phase:
		&"gates":
			marker = course.stop.pos
			if _past_box():
				return _fail("Passou da caixa de parada.")
			if _in_box(v.front_point()) and v.speed_kmh < 0.6:
				_hold_t += dt
				progress = _hold_t / float(step.hold) * 0.5
				if _hold_t >= float(step.hold):
					_phase = &"leave"
					_hold_pos = v.global_position
					mode.say(&"instrutor", "Agora saia sem recuar.")
			else:
				_hold_t = 0.0
		&"leave":
			var g: Dictionary = course.gates[-1]
			marker = g.pos
			var up := ((g.pos as Vector3) - _hold_pos).normalized()
			var moved := (v.global_position - _hold_pos).dot(up)
			_back = maxf(_back, -moved)
			if _back > float(step.rollback) * mode.ease_factor:
				return _fail("Recuou %d cm. Sinta a embreagem puxar antes de soltar o freio." % roundi(_back * 100.0))
			progress = 0.5 + clampf(moved / maxf(_hold_pos.distance_to(g.pos), 1.0), 0.0, 1.0) * 0.5
			if v.global_position.distance_to(g.pos) < 3.0 or _depth(g) > 0.0:
				return &"ok"
	return &""
