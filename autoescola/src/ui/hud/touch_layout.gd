class_name TouchLayout
## Onde fica cada controle de toque. As medidas são do canto de baixo mais perto,
## porque é onde os polegares estão; a pessoa muda no editor e só a mudança é salva
## em `controls/layout` ({id: {dx, dy, s}}; o giro do volante vai em "wheel_range").

const KEY := "controls/layout"
## id -> [lado (-1 esquerda, 1 direita), x do canto, y do chão, largura, altura]
const CAR := {
	&"wheel": [-1, 160, 158, 284, 284], &"steer_left": [-1, 88, 120, 130, 150], &"steer_right": [-1, 236, 120, 130, 150],
	&"blinker_left": [-1, 60, 352, 88, 84], &"hazard": [-1, 158, 352, 88, 84], &"blinker_right": [-1, 256, 352, 88, 84],
	&"look_left": [-1, 60, 446, 88, 84], &"look_back": [-1, 158, 446, 88, 84], &"look_right": [-1, 256, 446, 88, 84],
	&"handbrake": [-1, 358, 52, 88, 84], &"horn": [-1, 358, 146, 88, 84],
	&"throttle": [1, 70, 122, 114, 220], &"brake": [1, 194, 112, 114, 200], &"clutch": [1, 318, 112, 114, 200],
	&"engine": [1, 428, 52, 88, 84], &"lights": [1, 428, 146, 88, 84], &"wipers": [1, 428, 240, 88, 84],
	&"gate": [1, 160, 342, 292, 204], &"selector": [1, 160, 300, 296, 100],
	&"gear_up": [1, 70, 290, 104, 92], &"gear_down": [1, 184, 290, 104, 92],
}
## Na moto a mão esquerda tem a embreagem, e o corpo entra na conta.
const MOTO := {
	&"wheel": [-1, 160, 190, 300, 170], &"lean": [-1, 160, 52, 300, 84], &"steer_left": [-1, 88, 190, 130, 130], &"steer_right": [-1, 236, 190, 130, 130],
	&"clutch": [1, 440, 112, 114, 200], &"front_brake": [1, 194, 112, 114, 200], &"brake": [1, 318, 112, 114, 200],
	&"horn": [-1, 358, 52, 88, 84], &"engine": [-1, 358, 146, 88, 84], &"lights": [-1, 358, 240, 88, 84],
}


static func default_of(id: StringName, moto: bool) -> Array:
	return MOTO[id] if moto and MOTO.has(id) else CAR[id]


static func place(id: StringName, moto: bool, canvas: Vector2) -> Rect2:
	var d := default_of(id, moto)
	var own: Dictionary = saved().get(String(id), {})
	var k := float(Settings.get_value("controls/scale")) * float(own.get("s", 1.0))
	var side: int = d[0]
	if Settings.get_value("controls/wheel_side") == "right":
		side = -side
	# A distância do canto cresce junto com o tamanho: os vizinhos não se atropelam.
	var g := float(Settings.get_value("controls/scale"))
	var from_edge := float(d[1]) * g
	var c := Vector2(from_edge if side < 0 else canvas.x - from_edge, canvas.y - float(d[2]) * g)
	c += Vector2(float(own.get("dx", 0.0)), float(own.get("dy", 0.0)))
	var box := Vector2(d[3], d[4]) * k
	var half := box * 0.5
	c = c.clamp(half.min(canvas - half), canvas - half)
	return Rect2(c - half, box)


static func saved() -> Dictionary:
	var l: Variant = Settings.get_value(KEY)
	return l if l is Dictionary else {}


## Junta `patch` ao que já foi salvo para o controle.
static func change(id: StringName, patch: Dictionary) -> void:
	var all := saved().duplicate(true)
	var own: Dictionary = all.get(String(id), {})
	own.merge(patch, true)
	all[String(id)] = own
	Settings.set_value(KEY, all)


static func forget_places() -> void:
	var keep := wheel_range()
	Settings.set_value(KEY, {})
	set_wheel_range(keep)


## Graus de volante de um batente ao centro.
static func wheel_range() -> float:
	return float(saved().get("wheel_range", 270.0))


static func set_wheel_range(deg: float) -> void:
	var all := saved().duplicate(true)
	all["wheel_range"] = deg
	Settings.set_value(KEY, all)
