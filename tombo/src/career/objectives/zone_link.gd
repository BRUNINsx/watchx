class_name ZoneLink
extends RefCounted
## Liga objetivos às `ZoneTrigger` do mapa e filtra: só o jogador (cápsula ou
## ossos dele) e o veículo dele contam.

signal reached(zone: String)

var _runner: LevelRunner
var _who := "any"
var _zones: Array[ZoneTrigger] = []


func _init(runner: LevelRunner, who: String) -> void:
	_runner = runner
	_who = who


func watch(ids: Array) -> void:
	var missing := ids.duplicate()
	for node: Node in _runner.get_tree().get_nodes_in_group("zones"):
		var zone := node as ZoneTrigger
		if zone and ids.has(String(zone.zone_id)):
			zone.entered.connect(_on_entered)
			_zones.append(zone)
			missing.erase(String(zone.zone_id))
	if not missing.is_empty():
		push_warning("Fase %s: o mapa não tem as zonas %s" % [_runner.level_id, missing])


func release() -> void:
	for zone: ZoneTrigger in _zones:
		if is_instance_valid(zone) and zone.entered.is_connected(_on_entered):
			zone.entered.disconnect(_on_entered)
	_zones.clear()


func _on_entered(zone_id: StringName, body: Node3D) -> void:
	var player := _runner.game.player
	var vehicle := _runner.game.vehicle
	var is_body := is_instance_valid(player) and (body == player or player.is_ancestor_of(body))
	var is_car := is_instance_valid(vehicle) and body == vehicle
	if (is_body and _who != "car") or (is_car and _who != "foot"):
		reached.emit(String(zone_id))
