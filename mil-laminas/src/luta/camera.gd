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
var _ant := Vector2.INF; var _vel := Vector3.ZERO; var _rol := 0.0
var _mola := Vector3.ZERO; var _mola_v := Vector3.ZERO  ## tranco dos golpes e das quedas
var _zoom := 0.0; var _zoom_t := 0.0


func _ready() -> void: far = 1100; near = 0.4; fov = 58; make_current()
func cortar() -> void: _p = Vector3.INF; inclina = 0.34; _ant = Vector2.INF; _vel = Vector3.ZERO; _mola = Vector3.ZERO; _mola_v = Vector3.ZERO; _rol = 0.0; _zoom_t = 0.0
func impacto(v: Vector3) -> void: _mola_v += v * 16.0
func fechar(s: float) -> void: _zoom_t = s  ## aproxima por um instante quando alguém cai


func seguir(dt: float) -> void:
	_t += dt; var P := luta.P
	if luta.modos.nome == "menu": _menu(dt); return
	var lk := luta.mira(P)
	if Salvo.cam and lk and not lk.alvo_treino and not P.morto and _t - toque > 1.4 and P.dist(lk) < 32 and P.dist(lk) > 3: yaw += clampf(angle_difference(yaw, P.ang(lk)), -1.5 * dt, 1.5 * dt)
	var s := luta.tremor * luta.tremor
	var alvo := Vector3(P.x, 4.4 + minf(0.0 if P.morto else P.y, 20) * 0.6, P.z)
	_p = alvo if _p == Vector3.INF else _p.lerp(alvo, 1 - exp(-12 * dt))
	# acompanha com peso: adianta um pouco para onde se corre, deita na curva e balança nos impactos
	var pq := maxf(dt, 0.001); var v := Vector3(P.x - _ant.x, 0, P.z - _ant.y) / pq if _ant != Vector2.INF else Vector3.ZERO; _ant = Vector2(P.x, P.z)
	if v.length() > 90.0: v = Vector3.ZERO
	_vel = _vel.lerp(v, 1 - exp(-3.5 * dt)); var lado := Vector3(-cos(yaw), 0, sin(yaw)).dot(_vel)
	_rol = lerpf(_rol, clampf(lado / 17.0, -1.6, 1.6) * -0.020, 1 - exp(-6 * dt))
	var n := ceili(pq / 0.02)
	for i in n: _mola_v += (-_mola * 210.0 - _mola_v * 15.0) * (pq / n); _mola += _mola_v * (pq / n)
	_mola = _mola.limit_length(1.6); _zoom_t -= dt; _zoom = lerpf(_zoom, 1.0 if _zoom_t > 0 else 0.0, 1 - exp(-7 * dt))
	var D := 15.5 - luta.chute * 0.8 - _zoom * 2.6 + clampf(_vel.length() / 17.0, 0, 1) * 0.9
	var o := _p + Vector3(-sin(yaw) * cos(inclina), sin(inclina), -cos(yaw) * cos(inclina)) * D
	# não atravessa o muro da arena nem as paredes do pátio
	if _p.z < 58:
		var h := Vector2(o.x, o.z)
		if h.length() > 61 and not (absf(o.x) < 13 and o.z > 40): h = h.normalized() * 61; o.y += (Vector2(o.x, o.z).length() - 61) * 0.55; o.x = h.x; o.z = h.y
	else: o.x = clampf(o.x, -19.5, 19.5) if o.z > 62 else o.x; if o.z > 98.5: o.y += (o.z - 98.5) * 0.5; o.z = 98.5
	o.y = maxf(o.y, 1.2)
	fov = 58 + luta.chute * 5 - _zoom * 5.0 + clampf(_vel.length() / 17.0 - 0.6, 0, 1.4) * 3.0
	var resp := Vector3(sin(_t * 0.8) * 0.05, sin(_t * 1.1) * 0.05, 0)
	look_at_from_position(o + _mola * 0.35, _p + _mola + _vel * 0.045 + resp + Vector3(sin(_t * 71.0), cos(_t * 83.0), sin(_t * 97.0)) * s * 1.4 + Vector3(sin(yaw), 0.0, cos(yaw)) * 2.5)
	rotate_object_local(Vector3.BACK, _rol + sin(_t * 61.0) * s * 0.012)


func _menu(dt: float) -> void:
	var P := luta.P; var c := Vector3(P.x, 0, P.z); var a := sin(_t * 0.25) * 0.10
	var v := Transform3D.IDENTITY
	match vitrine:
		"visual": v = v.translated(c + Vector3(4.2, 4.0, 10.6)).looking_at(c + Vector3(3.1, 2.9, 0))
		"giro", "arsenal": v = v.translated(c + Vector3(-3.4, 4.4, 9.4)).looking_at(c + Vector3(-3.6, 3.4, 0))
		_: v = v.translated(c + Vector3(sin(a) * 11 - 2.5, 3.5, cos(a) * 11)).looking_at(c + Vector3(-3.6, 4.1, 0))
	_q = 1 - exp(-5 * dt); _v = v if _v == Transform3D.IDENTITY else _v.interpolate_with(v, _q)
	global_transform = _v; fov = 48
