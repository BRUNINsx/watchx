class_name DetectSetup
extends RefCounted
## Equipamento e painel: cinto, capacete, porta, cavalete, freio de mão, luzes,
## limpador, buzina, pisca-alerta e uso das marchas.

const HANDBRAKE_METERS := 8.0

var _t: Dictionary = {}            ## id -> segundos na situação errada
var _dragged := 0.0
var _grinds := 0


func reset(_m: LawMonitor) -> void:
	_t.clear()
	_dragged = 0.0
	_grinds = 0


func on_grind(m: LawMonitor) -> void:
	_grinds += 1
	if _grinds >= 3:
		_grinds = 0
		m.commit("169_marcha", "Tentou engatar três vezes sem pisar na embreagem.")


## Conta o tempo em que `bad` é verdade e registra ao passar de `limit`.
func _after(m: LawMonitor, id: String, bad: bool, limit: float, dt: float, note := "") -> void:
	if not bad:
		_t[id] = 0.0
		return
	var before: float = _t.get(id, 0.0)
	_t[id] = before + dt
	if before < limit and before + dt >= limit:
		m.commit(id, note)


func tick(m: LawMonitor, dt: float) -> void:
	var v := m.v
	var go := m.speed > 5.0
	if m.is_moto:
		_after(m, "244_I", go and not v.helmet, 0.5, dt)
		_after(m, "244_X", go and v.helmet and not v.visor_closed, 3.0, dt)
		_after(m, "169_cavalete", go and v.stand_down, 0.4, dt)
		_after(m, "244_III", go and v.wheels_on_ground == 1 and absf(v.global_basis.z.y) > 0.2, 0.6, dt)
	else:
		_after(m, "167", go and not v.belt, 0.5, dt)
		_after(m, "169_porta", go and v.door_open, 0.5, dt)
		_after(m, "230_XIX", go and Climate.is_raining() and v.wiper == 0, 4.0, dt)
		_dragged = _dragged + m.speed / 3.6 * dt if v.handbrake > 0.25 else 0.0
		if _dragged > HANDBRAKE_METERS:
			_dragged = -INF
			m.commit("169_freio_mao")
		elif v.handbrake <= 0.25:
			_dragged = 0.0
	_lights(m, go, dt)
	_after(m, "251_I", m.speed > 10.0 and v.hazard, 3.0, dt)
	_after(m, "227", v.horn, 1.5, dt, "Toque longo.")
	if v.horn and (Climate.hour >= 22.0 or Climate.hour < 6.0):
		m.commit("227", "Buzina entre 22h e 6h.", 30.0)
	_gears(m, dt)


func _lights(m: LawMonitor, go: bool, dt: float) -> void:
	var v := m.v
	_after(m, "250_I", go and v.headlight == 0 and (m.is_moto or Climate.needs_headlights()), 4.0, dt,
		"Motocicleta usa a luz baixa sempre." if m.is_moto else "")
	_after(m, "224", go and v.headlight == 2 and m.urban(), 4.0, dt)


func _gears(m: LawMonitor, dt: float) -> void:
	var v := m.v
	var slope := -m.fwd.y          ## Positivo na descida.
	_after(m, "231_IX", m.speed > 10.0 and slope > 0.04 and (not v.engine_on or (v.has_clutch() and v.gear == 0) or v.selector == &"N"), 3.0, dt)
	if not v.has_clutch() or not v.engine_on or v.gear < 1:
		_t["169_marcha"] = 0.0
		return
	var p: Dictionary = v.spec.get("physics", {})
	var high := v.rpm > float(p.get("redline", 6500)) * 0.97
	var low := v.gear >= 3 and v.rpm < float(p.get("idle_rpm", 850)) * 0.95 and v.input.throttle > 0.5 and v.input.clutch < 0.2
	_after(m, "169_marcha", high or low, 3.0, dt, "Giro alto demais para a marcha." if high else "Marcha alta demais para a velocidade.")
