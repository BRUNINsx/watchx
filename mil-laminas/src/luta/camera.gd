class_name Camera
extends Camera3D
## Câmera por cima do ombro, com ajuda para manter o alvo na tela.

var luta: Luta
var yaw := PI
var inclina := 0.34
var toque := -9.0  ## último toque do jogador na câmera
var vitrine := ""  ## enquadramento dos menus
var _p := Vector3.INF
var _t := 0.0
var _v := Transform3D.IDENTITY
var _q := 0.0


func _ready() -> void: far = 1100; near = 0.4; fov = 58; make_current()
func cortar() -> void: _p = Vector3.INF; inclina = 0.34


func seguir(dt: float) -> void:
	_t += dt; var P := luta.P
	if luta.modos.nome == "menu": _menu(dt); return
	var lk := luta.mira(P)
	if Salvo.cam and lk and not lk.alvo_treino and not P.morto and _t - toque > 1.4 and P.dist(lk) < 32 and P.dist(lk) > 3: yaw += clampf(angle_difference(yaw, P.ang(lk)), -1.5 * dt, 1.5 * dt)
	var s := luta.tremor * luta.tremor
	var alvo := Vector3(P.x, 4.4 + minf(0.0 if P.morto else P.y, 20) * 0.6, P.z)
	_p = alvo if _p == Vector3.INF else _p.lerp(alvo, 1 - exp(-12 * dt))
	var D := 15.5 - luta.chute * 0.8
	var o := _p + Vector3(-sin(yaw) * cos(inclina), sin(inclina), -cos(yaw) * cos(inclina)) * D
	# não atravessa o muro da arena nem as paredes do pátio
	if _p.z < 58:
		var h := Vector2(o.x, o.z)
		if h.length() > 61 and not (absf(o.x) < 13 and o.z > 40): h = h.normalized() * 61; o.y += (Vector2(o.x, o.z).length() - 61) * 0.55; o.x = h.x; o.z = h.y
	else: o.x = clampf(o.x, -19.5, 19.5) if o.z > 62 else o.x; if o.z > 98.5: o.y += (o.z - 98.5) * 0.5; o.z = 98.5
	o.y = maxf(o.y, 1.2)
	fov = 58 + luta.chute * 5
	look_at_from_position(o, _p + Vector3(sin(_t * 71.0), cos(_t * 83.0), sin(_t * 97.0)) * s * 1.4 + Vector3(sin(yaw), 0.0, cos(yaw)) * 2.5)


func _menu(dt: float) -> void:
	var P := luta.P; var c := Vector3(P.x, 0, P.z); var a := sin(_t * 0.25) * 0.10
	var v := Transform3D.IDENTITY
	match vitrine:
		"visual": v = v.translated(c + Vector3(4.2, 4.0, 10.6)).looking_at(c + Vector3(3.1, 2.9, 0))
		"giro", "arsenal": v = v.translated(c + Vector3(-3.4, 4.4, 9.4)).looking_at(c + Vector3(-3.6, 3.4, 0))
		_: v = v.translated(c + Vector3(sin(a) * 11 - 2.5, 3.5, cos(a) * 11)).looking_at(c + Vector3(-3.6, 4.1, 0))
	_q = 1 - exp(-5 * dt); _v = v if _v == Transform3D.IDENTITY else _v.interpolate_with(v, _q)
	global_transform = _v; fov = 48
