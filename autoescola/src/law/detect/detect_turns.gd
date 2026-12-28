class_name DetectTurns
extends RefCounted
## Conversões e saída: seta com antecedência, faixa certa para virar, conversão e
## retorno proibidos, início da marcha.

const START_METERS := 1.2

var _entry := -1                   ## Última faixa fora do cruzamento.
var _in_turn := -1
var _signal_ok := false
var _parked := true
var _start_pos := Vector3.ZERO
var _yaw_hist := PackedFloat32Array()
var _uturn_gap := 0.0
var _pos_hist: Array[Vector3] = []


func reset(m: LawMonitor) -> void:
	_entry = -1
	_in_turn = -1
	_parked = true
	_start_pos = m.v.global_position
	_yaw_hist.clear()
	_uturn_gap = 0.0


func tick(m: LawMonitor, dt: float) -> void:
	_pull_out(m)
	_junction(m)
	_uturn(m, dt)


## Início da marcha: seta e olhar para os dois lados (arts. 196 e 169).
func _pull_out(m: LawMonitor) -> void:
	if m.stopped > 1.0 and (m.v.handbrake > 0.5 or not m.v.engine_on or m.v.selector == &"P" or (m.is_moto and m.v.gear == 0 and m.stopped > 8.0)):
		if not _waiting_in_traffic(m):
			_parked = true
			_start_pos = m.pos
	if not _parked or m.pos.distance_to(_start_pos) < START_METERS or m.speed < 1.5:
		return
	_parked = false
	if m.lane == null and m.in_yard():
		return
	if not m.signaled(-1, 0.6) and not m.signaled(1, 0.6):
		m.commit("196", "Começou a andar sem ligar a seta.")
	if not (m.session.driver.looked_recently(&"left", PlayerDriver.LOOK_START) and m.session.driver.looked_recently(&"right", PlayerDriver.LOOK_START)):
		m.commit("169_retrovisor")


## Parado no semáforo com o freio de mão puxado não é "início da marcha".
func _waiting_in_traffic(m: LawMonitor) -> bool:
	if m.lane == null:
		return false
	var st := m.net.stop_ahead(m.lane.id, m.front_s - 1.0)
	return (not st.is_empty() and float(st.s) - m.front_s < 25.0) or not Others.leader(m, 8.0).is_empty()


func _junction(m: LawMonitor) -> void:
	if m.lane == null or float(m.loc.aligned) < 0.3:
		return
	if m.lane.junction >= 0:
		if _in_turn != m.lane.junction:
			_in_turn = m.lane.junction
			_signal_ok = _signal_state(m)
		return
	if _in_turn >= 0:
		_left_junction(m)
		_in_turn = -1
	_entry = m.lane.id


## Guarda a seta no momento de entrar; ao sair sabemos para onde virou.
var _sig_left := false
var _sig_right := false

func _signal_state(m: LawMonitor) -> bool:
	_sig_left = m.signaled(-1, 1.5) and (m.blink_side != -1 or m.blink_meters > 8.0)
	_sig_right = m.signaled(1, 1.5) and (m.blink_side != 1 or m.blink_meters > 8.0)
	return _sig_left or _sig_right


func _left_junction(m: LawMonitor) -> void:
	if _entry < 0 or m.lane.id == _entry:
		return
	var from := m.net.lanes[_entry]
	var a := from.dir(from.length)
	var b := m.lane.dir(0.0)
	var angle := rad_to_deg(a.signed_angle_to(b, Vector3.UP))   # Positivo = esquerda.
	var j: Dictionary = m.net.junctions[_in_turn] if _in_turn < m.net.junctions.size() else {}
	var round_about: bool = j.get("control", &"none") == &"roundabout"
	if absf(angle) > 45.0 and absf(angle) < 150.0 and not round_about:
		var side := -1 if angle > 0.0 else 1
		var name_side := "esquerda" if side < 0 else "direita"
		if not (_sig_left if side < 0 else _sig_right):
			m.commit("196", "Virou à %s sem ligar a seta com antecedência." % name_side, 3.0)
		_allowed(m, from, side, name_side)


## A malha só tem as conversões permitidas: se não há caminho, ou veio da faixa
## errada (197) ou a placa proíbe (207).
func _allowed(m: LawMonitor, from: RoadLane, side: int, name_side: String) -> void:
	if _reaches(m.net, from, m.lane):
		return
	for n: int in [from.left, from.right]:
		if n >= 0 and _reaches(m.net, m.net.lanes[n], m.lane):
			m.commit("197", "Virou à %s sem estar na faixa da %s." % [name_side, name_side])
			return
	if _sign_near(m, from, ["R-4a"] if side < 0 else ["R-4b"]):
		m.commit("207", "Placa %s: proibido virar à %s." % ["R-4a" if side < 0 else "R-4b", name_side])


func _reaches(net: RoadNet, from: RoadLane, to: RoadLane) -> bool:
	for n in from.next:
		if n == to.id:
			return true
		if net.lanes[n].junction >= 0:
			for k in net.lanes[n].next:
				if k == to.id or net.lanes[k].left == to.id or net.lanes[k].right == to.id:
					return true
	return false


func _sign_near(m: LawMonitor, l: RoadLane, codes: Array) -> bool:
	var end := l.point(l.length)
	for sg in m.net.signs:
		if sg.code in codes and (sg.pos as Vector3).distance_to(end) < 30.0:
			return true
	return false


## Retorno: deu meia-volta em menos de 15 s.
func _uturn(m: LawMonitor, dt: float) -> void:
	_uturn_gap += dt
	if _uturn_gap < 0.5:
		return
	_uturn_gap = 0.0
	if m.lane == null or m.in_yard():
		_yaw_hist.clear()
		_pos_hist.clear()
		return
	var yaw := atan2(m.fwd.x, m.fwd.z)
	_yaw_hist.append(yaw)
	_pos_hist.append(m.pos)
	if _yaw_hist.size() > 30:
		_yaw_hist.remove_at(0)
		_pos_hist.remove_at(0)
	if absf(angle_difference(_yaw_hist[0], yaw)) < deg_to_rad(155.0) or m.lane.junction >= 0 or m.speed < 4.0:
		return
	# Contornar a quadra em duas conversões também inverte o rumo, mas afasta o
	# veículo para o lado. No retorno ele volta quase pela mesma linha.
	var side := (m.pos - _pos_hist[0]).cross(m.fwd).length()
	_yaw_hist.clear()
	_pos_hist.clear()
	if side > 24.0:
		return
	for j in m.net.junctions:
		if j.control == &"roundabout" and (j.center as Vector3).distance_to(m.pos) < float(j.radius) + 30.0:
			return
	if m.lane.turn == &"uturn" or (_entry >= 0 and _reaches(m.net, m.net.lanes[_entry], m.lane)):
		return
	if _sign_near(m, m.lane, ["R-5a", "R-5b"]):
		m.commit("206_I")
	elif m.v.surfaces.has(&"sidewalk") or m.v.surfaces.has(&"grass"):
		m.commit("206_III")
	elif absf(m.fwd.y) > 0.05 or m.lane.curvature(m.s) > 0.03:
		m.commit("206_II")
