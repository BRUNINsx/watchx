class_name TouchLayout
extends RefCounted
## Onde cada controle de toque fica. Posição = centro, contada do canto da área
## segura (em px da base 1280x720), então vale do 16:9 ao 21:9. O ajuste do
## jogador mora em `controls/layout`: nome -> {dx, dy, s, o}.

## nome -> [conjunto, canto (0/1), centro, tamanho, ação, ícone, nome falado, forma]
const DEFS := {
	"stick": ["actor", Vector2(0, 1), Vector2(172, -166), Vector2(212, 212), "", "", "Andar", "stick"],
	"jump": ["actor", Vector2(1, 1), Vector2(-92, -96), Vector2(132, 132), "jump", "pular", "Pular", "round"],
	"parkour": ["actor", Vector2(1, 1), Vector2(-206, -190), Vector2(104, 104), "parkour", "parkour", "Parkour", "round"],
	"crouch": ["actor", Vector2(1, 1), Vector2(-236, -72), Vector2(92, 92), "crouch", "agachar", "Agachar", "round"],
	"grab": ["actor", Vector2(1, 1), Vector2(-88, -232), Vector2(92, 92), "grab", "pegar", "Pegar ou empurrar", "round"],
	"sprint": ["actor", Vector2(1, 1), Vector2(-344, -72), Vector2(84, 84), "sprint", "correr", "Correr", "round"],
	"ragdoll": ["actor", Vector2(1, 1), Vector2(-80, -340), Vector2(84, 84), "ragdoll", "ragdoll", "Cair", "danger"],
	"emote": ["actor", Vector2(1, 1), Vector2(-196, -304), Vector2(84, 84), "emote_wheel", "emotes", "Emotes", "round"],
	"interact": ["actor", Vector2(1, 1), Vector2(-420, -196), Vector2(248, 76), "interact", "interagir", "Interagir", "prompt"],

	"steer_left": ["car", Vector2(0, 1), Vector2(98, -112), Vector2(140, 150), "move_left", "esquerda", "Virar à esquerda", "pedal"],
	"steer_right": ["car", Vector2(0, 1), Vector2(254, -112), Vector2(140, 150), "move_right", "direita", "Virar à direita", "pedal"],
	"steer_stick": ["car", Vector2(0, 1), Vector2(172, -150), Vector2(220, 220), "", "", "Volante", "stick"],
	"accel": ["car", Vector2(1, 1), Vector2(-88, -132), Vector2(124, 196), "veh_accel", "acelerar", "Acelerar", "pedal"],
	"brake": ["car", Vector2(1, 1), Vector2(-226, -106), Vector2(124, 144), "veh_brake", "frear", "Frear e dar ré", "pedal"],
	"handbrake": ["car", Vector2(1, 1), Vector2(-226, -238), Vector2(92, 92), "veh_handbrake", "freio_mao", "Freio de mão", "round"],
	"eject": ["car", Vector2(1, 1), Vector2(-88, -296), Vector2(88, 88), "veh_eject", "ejetar", "Ejetar", "danger"],
	"horn": ["car", Vector2(1, 1), Vector2(-196, -336), Vector2(80, 80), "veh_horn", "buzina", "Buzina", "round"],
	"exit": ["car", Vector2(1, 1), Vector2(-342, -84), Vector2(88, 88), "interact", "sair", "Sair do veículo", "round"],

	"fly_stick": ["fly", Vector2(0, 1), Vector2(172, -166), Vector2(212, 212), "", "", "Mover câmera", "stick"],
	"fly_up": ["fly", Vector2(1, 1), Vector2(-88, -212), Vector2(104, 104), "jump", "subir", "Subir", "round"],
	"fly_down": ["fly", Vector2(1, 1), Vector2(-88, -88), Vector2(104, 104), "crouch", "descer", "Descer", "round"],
}


static func names(group: String) -> Array[String]:
	var out: Array[String] = []
	for key: String in DEFS:
		if DEFS[key][0] == group:
			out.append(key)
	return out


static func tweak(id: String) -> Dictionary:
	return (Settings.get_value("controls/layout") as Dictionary).get(id, {})


## Grava o ajuste de um botão. Dicionário vazio volta ao padrão.
static func set_tweak(id: String, data: Dictionary) -> void:
	var all: Dictionary = (Settings.get_value("controls/layout") as Dictionary).duplicate(true)
	if data.is_empty():
		all.erase(id)
	else:
		all[id] = data
	Settings.set_value("controls/layout", all)


static func rect(id: String, area: Vector2) -> Rect2:
	var d: Array = DEFS[id]
	var t := tweak(id)
	var k := float(Settings.get_value("controls/scale")) * float(t.get("s", 1.0))
	var size: Vector2 = d[3] * k
	# O tamanho geral também afasta do canto, senão os botões se encavalam.
	var center: Vector2 = (d[1] as Vector2) * area + (d[2] as Vector2) * float(Settings.get_value("controls/scale")) + Vector2(t.get("dx", 0.0), t.get("dy", 0.0))
	center = center.clamp(size * 0.5, (area - size * 0.5).max(size * 0.5))
	return Rect2(center - size * 0.5, size)


static func opacity(id: String) -> float:
	return clampf(float(Settings.get_value("controls/opacity")) * float(tweak(id).get("o", 1.0)), 0.08, 1.0)
