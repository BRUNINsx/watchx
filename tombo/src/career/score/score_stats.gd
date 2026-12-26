class_name ScoreStats
extends RefCounted
## Leva os números da tentativa para as estatísticas do perfil. Junta tudo e
## grava de uma vez: `Profile` regrava o arquivo a cada mudança.

## métrica da tentativa -> estatística de recorde
const RECORDS := {
	&"throw": "max_throw", &"fall": "max_fall", &"airtime": "max_airtime",
	&"car_jump": "max_car_jump", &"speed": "max_speed", &"combo": "best_combo",
	&"parkour_chain": "best_parkour", &"car_flight": "max_car_flight", &"explosion_chain": "best_explosion_chain",
}
## métrica -> estatística somada
const TOTALS := {
	&"props_broken": "props_broken", &"fractures": "bones_broken", &"car_flips": "car_flips",
	&"rollovers": "rollovers", &"body_flips": "body_flips", &"car_jumps": "car_jumps",
	&"drift": "drift_meters", &"distance_foot": "distance_foot", &"distance_drive": "distance_drive",
	&"parkour_moves": "parkour_moves", &"playtime": "playtime",
	&"explosions": "explosions", &"cars_exploded": "cars_exploded",
}

## Quanto de cada soma já foi gravado nesta tentativa.
var _saved := {}


func reset() -> void:
	_saved.clear()


## `records` desligado no Sandbox: com Physics Gun, recorde não quer dizer nada.
func save(metrics: Dictionary, score: int, records: bool) -> void:
	for key: StringName in TOTALS:
		var value := float(metrics.get(key, 0.0))
		var fresh := value - float(_saved.get(key, 0.0))
		if fresh > 0.01:
			Profile.add_stat(TOTALS[key], fresh)
			_saved[key] = value
	if not records:
		return
	for key: StringName in RECORDS:
		if metrics.has(key):
			Profile.max_stat(RECORDS[key], snappedf(float(metrics[key]), 0.01))
	Profile.max_stat("best_score", score)
