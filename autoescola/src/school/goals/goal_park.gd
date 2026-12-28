class_name GoalPark
extends LessonGoal
## Estacionar: correções à vontade, conta o resultado final (como no MBEDV).

var spot: Dictionary
var field: ExerciseField
var _still := 0.0
var _hits := 0


func begin() -> void:
	super()
	spot = session.net.parking_by_id(step.id)
	if spot.is_empty():
		push_error("Aula: vaga '%s' não existe no mapa" % step.id)
		return
	if step.get("nose_out", false):
		# Vaga de ré vem do mapa com o rumo de saída; aqui o rumo é sempre o de entrada.
		spot = spot.duplicate()
		spot.yaw = wrapf(float(spot.yaw) + PI, -PI, PI)
	if step.get("place", false):
		mode.place_vehicle(approach(spot, v.size(), v.trailer_body != null and step.get("nose_out", false)))
	field = ExerciseField.new()
	session.add_child(field)
	var cones: Array = []
	if step.get("cones", false):
		var xf := Transform3D(Basis(Vector3.UP, float(spot.yaw)), spot.pos)
		var hl := float(spot.len) * 0.5 + 0.25
		var hw := float(spot.width) * 0.5
		for z: float in [-hl, hl]:
			for x: float in [-hw * 0.9, 0.0, hw * 0.9]:
				cones.append(xf * Vector3(x, 0, z))
	field.build(cones, [], {"pos": spot.pos, "yaw": spot.yaw, "len": spot.len, "width": spot.width}, 1.0)
	marker = spot.pos
	v.crashed.connect(_on_hit)


func end() -> void:
	if v.crashed.is_connected(_on_hit):
		v.crashed.disconnect(_on_hit)
	if field:
		field.queue_free()
		field = null


func _on_hit(kind: StringName, _speed: float, _other: Node) -> void:
	if kind != &"prop":
		_hits += 1


## Ponto de partida para começar a manobra, já alinhado com a via.
static func approach(p: Dictionary, size: Vector3, straight := false) -> Transform3D:
	var b := Basis(Vector3.UP, float(p.yaw))
	var pos: Vector3 = p.pos
	if straight:
		# Conjunto articulado: a primeira doca se treina quase alinhado, corrigindo o reboque.
		return Transform3D(b * Basis(Vector3.UP, PI), pos + b * Vector3(1.2, 0, float(p.len) * 0.5 + size.z * 0.5 + 9.0))
	if p.kind == "parallel":
		var out := -1.0 if p.get("curb", "right") == "right" else 1.0
		return Transform3D(b, pos + b * Vector3(out * (float(p.width) * 0.5 + size.x * 0.5 + 0.7), 0, float(p.len) * 0.5 + size.z * 0.5 + 1.5))
	# De frente e inclinada: vem pelo corredor, com a vaga à direita.
	var turn := Basis(Vector3.UP, PI * 0.5) if p.kind == "perp" else Basis(Vector3.UP, PI * 0.25)
	var aisle := float(p.len) * 0.5 + size.x * 0.5 + 2.2 + size.z * (0.12 if size.z < 6.5 else 0.6)
	var along := b * turn
	return Transform3D(along, pos + b * Vector3(0, 0, aisle) + along * Vector3(0, 0, size.z * 0.5 + 5.0))


func tick(dt: float) -> StringName:
	if spot.is_empty():
		return &"ok"
	mode.cones_down = field.fallen()
	var c := ParkingCheck.at_spot(v, spot)
	warn = ""
	if c.center_in and v.speed_kmh < 0.6:
		warn = "Freio de mão para terminar." if c.ids.is_empty() else String(c.tips[0]) if not c.tips.is_empty() else ""
	var secured := v.handbrake > 0.5 or v.selector == &"P" or (v.is_moto() and not v.engine_on)
	_still = _still + dt if v.speed_kmh < 0.5 and secured and c.center_in else 0.0
	progress = 1.0 if c.inside else 0.5 if c.center_in else 0.0
	if v.global_position.distance_to(spot.pos) > 45.0 + v.size().z:
		reason = "Você se afastou da vaga."
		return &"fail"
	if _still < 0.8:
		return &""
	if step.get("nose_out", false) and (-v.global_basis.z).dot(Vector3.FORWARD.rotated(Vector3.UP, float(spot.yaw))) > 0.0:
		_still = -4.0
		mode.say(&"instrutor", "Entrou de frente. Este exercício é de ré: saia e tente de novo.")
		return &""
	if c.ids.is_empty():
		mode.lose(_hits * 10, "Encostou em obstáculo %d vez%s." % [_hits, "es" if _hits > 1 else ""] if _hits > 0 else "")
		mode.lose(field.fallen() * 6, "Derrubou %d cone(s) na manobra." % field.fallen() if field.fallen() > 0 else "")
		return &"ok"
	_still = -2.0
	mode.say(&"instrutor", "%s Pode corrigir: solte o freio de mão e ajuste." % (c.tips[0] if not c.tips.is_empty() else "Ainda não está certo."))
	return &""
