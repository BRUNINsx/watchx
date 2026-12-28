class_name GoalRoute
extends LessonGoal
## Dirigir por um percurso com orientação do instrutor; também a parada de ônibus.

const BOARD_TIME := 5.0

var guide := RouteGuide.new()
var route: Dictionary = {}
var _park: GoalPark
var _open := 0.0
var _boarded := false


func begin() -> void:
	super()
	if step.do == "boarding":
		return
	route = find_route(session.net, step.id)
	if route.is_empty() or not _setup_guide():
		push_error("Aula: percurso '%s' não existe no mapa" % step.id)
		return
	guide.instruction.connect(func(t: String) -> void: mode.say(&"instrutor", t))


## Continua de onde o veículo está, se já passou do começo do percurso.
func _setup_guide() -> bool:
	var via: Array = route.via
	var at := session.net.locate(v.global_position, -v.global_basis.z)
	if not at.is_empty():
		var full := session.net.path_via(via)
		var i := full.find(at.lane.id)
		if i > 0:
			var rest: Array = [at.lane.id]
			for g: Variant in via:
				if full.find(int(g)) > i:
					rest.append(g)
			via = rest
	session.law.guide = guide
	return guide.setup(session.net, via)


## "B:1" = segundo percurso que atende a categoria B; outro texto = id do percurso.
static func find_route(net: RoadNet, ref: String) -> Dictionary:
	if ":" not in ref:
		for r in net.routes:
			if r.id == ref:
				return r
		return {}
	var cat := ref.get_slice(":", 0)
	var list := net.routes.filter(func(r: Dictionary) -> bool: return cat in r.cats)
	return {} if list.is_empty() else list[int(ref.get_slice(":", 1)) % list.size()]


func tick(dt: float) -> StringName:
	if step.do == "boarding":
		return _boarding(dt)
	if route.is_empty():
		return &"ok"
	if _park:
		var r := _park.tick(dt)
		warn = _park.warn
		marker = _park.marker
		return r
	var law := session.law
	guide.update(law.lane, law.s, law.speed, dt)
	var until := float(step.get("until", 1.0))
	progress = clampf(guide.progress() / until, 0.0, 1.0)
	if step.has("until_zone"):
		# Só na faixa junto à guia: na do meio ainda falta trocar de faixa.
		var lane := session.law.lane
		if lane == null or lane.junction >= 0 or lane.right >= 0:
			return &""
		return &"ok" if not session.net.zone_at(v.front_point() - v.global_basis.z * 12.0, StringName(step.until_zone)).is_empty() else &""
	if step.get("finish", false):
		var spot := session.net.parking_by_id(route.get("park", ""))
		if not spot.is_empty() and (guide.done or (v.global_position.distance_to(spot.pos) < 45.0 and guide.remaining < 90.0)):
			_park = GoalPark.new()
			_park.mode = mode
			_park.session = session
			_park.v = v
			_park.step = {"do": "park", "id": route.park}
			_park.begin()
			mode.say(&"instrutor", "Estacione na vaga à frente. Pode corrigir quantas vezes quiser. No fim, puxe o freio de mão.")
		return &""
	return &"ok" if guide.done or guide.progress() >= until else &""


func end() -> void:
	if _park:
		_park.end()


func _boarding(dt: float) -> StringName:
	var zone := session.net.zone_at(v.global_position, StringName(step.zone))
	var still := v.speed_kmh < 0.3
	if v.door_open and not still:
		mode.lose(10, "Andou com as portas abertas.")
		v.door_open = false
	if zone.is_empty():
		warn = "Pare dentro da área do ponto."
		return &""
	if not _boarded:
		warn = "Abra as portas." if still and not v.door_open else ("Espere os passageiros." if v.door_open else "Encoste e pare.")
		_open = _open + dt if v.door_open and still else 0.0
		progress = _open / BOARD_TIME
		if _open >= BOARD_TIME:
			_boarded = true
			mode.say(&"instrutor", "Embarque feito. Feche as portas.")
		return &""
	warn = "Feche as portas antes de sair." if v.door_open else ""
	return &"" if v.door_open else &"ok"
