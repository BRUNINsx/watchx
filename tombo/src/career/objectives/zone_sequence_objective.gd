extends Objective
## Passar por várias zonas em ordem. {zones: [ids], who}

var _link: ZoneLink
var _next := 0


func start() -> void:
	_link = ZoneLink.new(runner, String(def.get("who", "any")))
	_link.reached.connect(_on_zone)
	_link.watch(def.zones)


func stop() -> void:
	if _link:
		_link.release()


func text() -> String:
	return "%s  %d/%d" % [super(), _next, (def.zones as Array).size()]


func _on_zone(zone: String) -> void:
	var zones: Array = def.zones
	if done or failed or _next >= zones.size() or String(zones[_next]) != zone:
		return
	_next += 1
	report(_next, zones.size())
	runner.score.award_once("zone:" + zone, "Ponto %d" % _next, 150.0)
