class_name DetectStops
extends RefCounted
## Linha de retenção: vermelho, Pare, Dê a preferência, preferência no cruzamento
## e parada sobre a faixa de pedestres.

const FULL_STOP := 0.7             ## km/h: abaixo disto a roda está parada.
const STOP_ZONE := 7.0             ## A parada vale até esta distância da linha.
const LATE := 0.6                  ## Passou da linha por mais que isto (m).

var _line: Dictionary = {}         ## Retenção que está à frente.
var _line_lane := -1
var _stopped := false
var _hold := 0.0
var _enter: Dictionary = {}        ## {control, time, from: faixa} depois de entrar.
var _over_cross := 0.0


func reset(_m: LawMonitor) -> void:
	_line = {}
	_line_lane = -1
	_stopped = false
	_hold = 0.0
	_enter = {}
	_over_cross = 0.0


func tick(m: LawMonitor, dt: float) -> void:
	_watch_line(m, dt)
	_watch_preference(m, dt)
	_on_crosswalk(m, dt)


func _watch_line(m: LawMonitor, dt: float) -> void:
	if not _line.is_empty():
		var passed := false
		if m.lane and m.lane.id == _line_lane:
			passed = m.front_s > float(_line.s) + LATE
			if m.front_s > float(_line.s) - STOP_ZONE and m.speed < FULL_STOP:
				_hold += dt
				_stopped = _stopped or _hold >= 0.25
		else:
			# Saiu da faixa: só conta se entrou no cruzamento por ela.
			passed = m.lane != null and m.net.lanes[_line_lane].next.has(m.lane.id)
			if not passed:
				_line = {}
		if passed:
			_crossed(m)
			_line = {}
	if _line.is_empty() and m.lane and float(m.loc.get("aligned", 0.0)) > 0.4:
		var e := m.net.stop_ahead(m.lane.id, m.front_s - LATE)
		if not e.is_empty() and float(e.s) - m.front_s < 60.0:
			_line = e
			_line_lane = m.lane.id
			_stopped = false
			_hold = 0.0


func _crossed(m: LawMonitor) -> void:
	if m.v.forward_speed < 0.2:
		return
	# A ordem do agente prevalece sobre o semáforo e as placas (CTB, art. 89, I).
	var traffic: Variant = m.session.traffic
	var order: StringName = traffic.agent_order(_line_lane) if traffic else &""
	if order != &"":
		if traffic.agent_held(_line_lane) > 3.0:
			m.commit("195", "Passou com o agente mandando parar.", 3.0)
		_enter = {"control": &"light", "time": 0.0, "lane": _line_lane, "junction": _line.junction}
		return
	match _line.control:
		&"light":
			if m.net.light(_line.group) == &"red":
				m.commit("208_vermelho", "", 3.0)
		&"stop":
			if not _stopped:
				m.commit("208_pare", "Passou pela linha a %d km/h." % roundi(m.speed), 3.0)
	_enter = {"control": _line.control, "time": 0.0, "lane": _line_lane, "junction": _line.junction}


## Depois de entrar, alguém com preferência teve de frear por sua causa?
func _watch_preference(m: LawMonitor, dt: float) -> void:
	if _enter.is_empty():
		# Cruzamento sem retenção nenhuma na nossa faixa.
		if m.lane and m.lane.junction >= 0 and not m.lane.prev.is_empty() and m.net.stops_of(m.lane.prev[0]).is_empty():
			_enter = {"control": &"none", "time": 0.0, "lane": m.lane.prev[0], "junction": m.lane.junction}
		return
	_enter.time += dt
	if _enter.time > 3.0:
		if m.lane == null or m.lane.junction < 0:
			_enter = {}
		return
	if _enter.control == &"light" or int(_enter.junction) < 0:
		return
	var j: Dictionary = m.net.junctions[int(_enter.junction)]
	var victim := Others.forced_to_brake(m, j, int(_enter.lane))
	if victim == null:
		return
	_enter.time = 99.0
	if j.control == &"roundabout":
		m.commit("215_rotatoria" if _enter.control == &"none" else "215_preferencia")
	elif _enter.control == &"none":
		if Others.from_right(m, int(_enter.lane), victim):
			m.commit("215_direita")
	elif _enter.control == &"yield":
		m.commit("215_preferencia")
	else:
		m.commit("215_preferencia", "Parou, mas saiu na frente de quem tinha a preferência.")


## Parado em cima da faixa com o sinal fechado (art. 183).
func _on_crosswalk(m: LawMonitor, dt: float) -> void:
	if m.lane == null or m.speed > 1.0:
		_over_cross = 0.0
		return
	for c: Array in m.net.crosswalks_of(m.lane.id):
		var cw: Dictionary = m.net.crosswalks[c[1]]
		var half := float(cw.width) * 0.5
		if m.front_s > float(c[0]) - half + 0.4 and m.rear_s < float(c[0]) + half - 0.4 and signalized(m, cw):
			_over_cross += dt
			if _over_cross > 1.2:
				m.commit("183", "", 20.0)
			return
	_over_cross = 0.0


static func signalized(m: LawMonitor, cw: Dictionary) -> bool:
	if cw.group != &"":
		return true
	for st: Dictionary in m.net.stops_of(m.lane.id):
		if st.control == &"light":
			return true
	return false
