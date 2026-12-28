class_name Dash
extends Control
## Vista de fora: velocidade, marcha, giro, luzes-espia e limite da via. De dentro o
## carro tem instrumentos, então vira uma linha com marcha e limite (e a velocidade,
## se o modelo ainda não tiver cabine). Só redesenha quando algum número muda.

const SIZE := Vector2(276, 132)

var session: Session
var limit := 0                     ## 0 = não mostrar (prova oficial ou fora da via).
var line := false                  ## Vista de dentro.
var _seen: Array = []


func _init() -> void:
	custom_minimum_size = SIZE
	mouse_filter = MOUSE_FILTER_IGNORE


func sync(v: SimVehicle) -> void:
	var tick := TouchDeck._blink()
	var now := [roundi(v.speed_kmh), v.gear, v.selector, int(v.rpm / 100.0), v.blinker if tick else 0, v.hazard and tick, v.headlight, v.wiper > 0,
		v.handbrake > 0.5, _strapped(v), v.engine_on, int(v.energy_level * 100.0), int(v.regen * 10.0), limit, line]
	if now != _seen:
		_seen = now
		queue_redraw()


static func _strapped(v: SimVehicle) -> bool:
	return v.helmet if v.is_moto() else v.belt


static func gear_text(v: SimVehicle) -> String:
	if v.has_selector() or not v.shifts_by_hand():
		return String(v.selector)
	return "R" if v.gear < 0 else "N" if v.gear == 0 else str(v.gear)


func _draw() -> void:
	if session == null or _seen.is_empty():
		return
	var v := session.vehicle
	if line:
		_draw_line(v)
		return
	draw_style_box(SignBox.make(Ui.NIGHT, Ui.WHITE, 12, 4, 2.5), Rect2(Vector2.ZERO, SIZE))
	var speed: int = _seen[0]
	var over := limit > 0 and speed > limit
	_text(str(speed), Vector2(98, 66), 58, Ui.YELLOW if over else Ui.WHITE, 2)
	_text("km/h", Vector2(104, 64), 18, Ui.HAZE, 0, 700)
	var gear := Rect2(158, 18, 46, 50)
	draw_style_box(Ui.sheet(Ui.WHITE, 6, 0), gear)
	_text(gear_text(v), gear.position + Vector2(23, 39), 36, Ui.BLACK, 1)
	if limit > 0:
		var c := Vector2(238, 43)
		draw_circle(c, 27, Ui.WHITE, true, -1.0, true)
		draw_circle(c, 23.5, Ui.RED, false, 6.0, true)
		_text(str(limit), c + Vector2(0, 9), 24, Ui.BLACK, 1)
	if Settings.get_value("game/units_rpm") and v.energy != &"eletrico":
		_rpm(v)
	else:
		_charge(v)
	_lamps(v)


func _draw_line(v: SimVehicle) -> void:
	var speak := v.part(&"cabin") == null and v.part(&"needle_speed") == null
	var w := 62.0 + (56.0 if limit > 0 else 0.0) + (108.0 if speak else 0.0)
	draw_style_box(Ui.sheet(Color(Ui.NIGHT, 0.5), 8, 0), Rect2(0, 0, w, 50))
	_text(gear_text(v), Vector2(31, 36), 32, Ui.WHITE, 1)
	var x := 62.0
	if limit > 0:
		draw_circle(Vector2(x + 24, 25), 21, Ui.WHITE, true, -1.0, true)
		draw_circle(Vector2(x + 24, 25), 18.5, Ui.RED, false, 5.0, true)
		_text(str(limit), Vector2(x + 24, 32), 19, Ui.BLACK, 1)
		x += 56.0
	if speak:
		_text("%d km/h" % int(_seen[0]), Vector2(x + 4, 34), 23, Ui.YELLOW if limit > 0 and int(_seen[0]) > limit else Ui.WHITE)


## Texto por âncora: 0 esquerda, 1 centro, 2 direita.
func _text(t: String, at: Vector2, px: int, ink: Color, anchor := 0, weight := 900) -> void:
	var f := Ui.font(weight)
	draw_string(f, at - Vector2(f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5 * anchor, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


func _bar(part: float, tone: Color) -> void:
	draw_rect(Rect2(16, 78, 244, 9), Color(Ui.WHITE, 0.2))
	draw_rect(Rect2(16, 78, 244 * clampf(part, 0.0, 1.0), 9), tone)


func _rpm(v: SimVehicle) -> void:
	var top := float(v.spec.get("physics", {}).get("max_rpm", v.spec.get("physics", {}).get("redline", 6500)))
	var part := v.rpm / maxf(top, 1.0)
	_bar(part, Ui.RED if part > 0.88 else Ui.WHITE)


func _charge(v: SimVehicle) -> void:
	_bar(v.energy_level, Ui.WHITE)
	if v.regen > 0.05:
		draw_rect(Rect2(16 + 244 * (1.0 - v.regen), 88, 244 * v.regen, 5), Color("7fd6a5"))


## Só acende o que está ligado ou pede atenção, como no painel de verdade.
func _lamps(v: SimVehicle) -> void:
	var list: Array = [["seta_esq", _seen[4] == -1 or _seen[5], Color("7fd6a5")], ["seta_dir", _seen[4] == 1 or _seen[5], Color("7fd6a5")],
		["farol_alto" if v.headlight == 2 else "farol_baixo", v.headlight > 0, Color("8ab8ff") if v.headlight == 2 else Color("7fd6a5")],
		["freio_mao", v.handbrake > 0.5 and not v.is_moto(), Color("ff6b6b")],
		["capacete" if v.is_moto() else "cinto", not _strapped(v), Color("ff6b6b")], ["motor", not v.engine_on, Ui.YELLOW]]
	for i in list.size():
		var ink: Color = list[i][2] if list[i][1] else Color(Ui.WHITE, 0.16)
		draw_texture_rect(Ui.picture_of(list[i][0]), Rect2(18 + i * 43, 97, 26, 26), false, ink)
