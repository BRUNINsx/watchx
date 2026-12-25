extends Objective
## Chegar a uma zona do mapa. {zone, who: "any" | "foot" | "car"}

var _link: ZoneLink


func start() -> void:
	_link = ZoneLink.new(runner, String(def.get("who", "any")))
	_link.reached.connect(func(_zone: String) -> void: report(1.0, 1.0))
	_link.watch([String(def.zone)])


func stop() -> void:
	if _link:
		_link.release()
