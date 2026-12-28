class_name TouchLayout
## Onde fica cada controle de toque. As medidas são do canto de baixo mais perto,
## porque é onde os polegares estão; a pessoa muda no editor e só a mudança é salva
## em `controls/layout` ({id: {dx, dy, s}}; o giro do volante vai em "wheel_range").

const KEY := "controls/layout"
## O meio da tela e a faixa dos espelhos ficam livres: tudo mora na borda de baixo.
## id -> [lado (-1 esquerda, 0 meio, 1 direita), x do lado, y do chão, largura, altura]
const CAR := {
	&"wheel": [-1, 112, 108, 208, 208], &"steer_left": [-1, 62, 100, 108, 130], &"steer_right": [-1, 176, 100, 108, 130],
	&"blinker_left": [0, -368, 42, 86, 84], &"hazard": [0, -280, 42, 86, 84], &"blinker_right": [0, -192, 42, 86, 84],
	&"lights": [0, -104, 42, 86, 84], &"wipers": [0, -16, 42, 86, 84], &"handbrake": [0, 72, 42, 86, 84], &"engine": [0, 160, 42, 86, 84],
	&"look_left": [-1, 56, 272, 92, 88], &"look_right": [1, 56, 272, 92, 88],
	&"throttle": [1, 56, 92, 94, 172], &"brake": [1, 156, 86, 94, 160], &"clutch": [1, 256, 86, 94, 160],
	&"gate": [1, 352, 50, 86, 88], &"selector": [1, 352, 50, 86, 88], &"gear_up": [1, 352, 142, 86, 88], &"gear_down": [1, 352, 50, 86, 88],
}
## Na moto a mão esquerda tem a embreagem, e o corpo entra na conta.
const MOTO := {
	&"wheel": [-1, 136, 62, 248, 112], &"lean": [-1, 136, 164, 248, 84], &"steer_left": [-1, 66, 62, 116, 112], &"steer_right": [-1, 190, 62, 116, 112],
	&"front_brake": [1, 156, 86, 94, 160], &"brake": [1, 256, 86, 94, 160], &"clutch": [1, 356, 86, 94, 160],
	&"gear_up": [1, 156, 214, 94, 84], &"gear_down": [1, 256, 214, 94, 84],
	&"blinker_left": [0, -260, 42, 86, 84], &"blinker_right": [0, -172, 42, 86, 84], &"lights": [0, -84, 42, 86, 84], &"horn": [0, 4, 42, 86, 84], &"engine": [0, 92, 42, 86, 84],
}


static func default_of(id: StringName, moto: bool) -> Array:
	return MOTO[id] if moto and MOTO.has(id) else CAR[id]


static func place(id: StringName, moto: bool, canvas: Vector2) -> Rect2:
	var d := default_of(id, moto)
	var own: Dictionary = saved().get(String(id), {})
	var k := float(Settings.get_value("controls/scale")) * float(own.get("s", 1.0))
	var side: int = d[0]
	# Olhar para a esquerda fica sempre à esquerda.
	if Settings.get_value("controls/wheel_side") == "right" and id not in [&"look_left", &"look_right"]:
		side = -side
	# A distância do canto cresce junto com o tamanho: os vizinhos não se atropelam.
	var g := float(Settings.get_value("controls/scale"))
	var from_edge := float(d[1]) * g
	var x := from_edge if side < 0 else canvas.x - from_edge
	if side == 0:
		x = canvas.x * 0.5 + from_edge * (-1.0 if Settings.get_value("controls/wheel_side") == "right" else 1.0)
	var c := Vector2(x, canvas.y - float(d[2]) * g)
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
