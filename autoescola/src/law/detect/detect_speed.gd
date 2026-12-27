class_name DetectSpeed
extends RefCounted
## Velocidade: excesso por faixa (art. 218), lentidão (219) e falta de redução em
## ponto de risco (220).

const TOLERANCE := 3.0             ## km/h de folga do velocímetro.
const HOLD := 1.5                  ## Precisa durar: um pico não conta.

var _over := 0.0
var _under := 0.0
var _slow := 0.0
var _peak := 0.0
var _rec: Dictionary = {}
var _tier := 0
var _junction := -1
var _slide := 0.0


func reset(_m: LawMonitor) -> void:
	_over = 0.0
	_under = 0.0
	_slow = 0.0
	_peak = 0.0
	_rec = {}
	_tier = 0
	_junction = -1
	_slide = 0.0


func tick(m: LawMonitor, dt: float) -> void:
	_stunt(m, dt)
	if m.lane == null:
		_over = 0.0
		return
	var limit := m.net.limit_at(m.lane, m.pos)
	_excess(m, limit, dt)
	_slowness(m, limit, dt)
	_risk(m, limit)


## Pneu cantando com o acelerador no fundo: arrancada ou derrapagem (art. 175).
## Travar roda numa frenagem de susto não é exibição, por isso exige acelerador.
func _stunt(m: LawMonitor, dt: float) -> void:
	var spin: bool = m.v.tire_slip > 0.75 and m.v.input.throttle > 0.7 and m.v.input.brake < 0.1 and Climate.wet < 0.3 and not m.in_yard()
	_slide = _slide + dt if spin else 0.0
	if _slide > 1.0:
		_slide = 0.0
		m.commit("175", "", 30.0)


## Um episódio vale uma infração, com a gravidade do maior excesso.
func _excess(m: LawMonitor, limit: float, dt: float) -> void:
	if m.speed <= limit + TOLERANCE:
		_over = 0.0
		_under += dt
		if _under > 3.0:
			_rec = {}
			_tier = 0
			_peak = 0.0
		return
	_under = 0.0
	_over += dt
	if _over < HOLD:
		return
	_peak = maxf(_peak, m.speed)
	var ratio := m.speed / limit
	var tier := 3 if ratio > 1.5 else (2 if ratio > 1.2 else 1)
	if tier <= _tier:
		return
	var id: String = ["218_I", "218_II", "218_III"][tier - 1]
	var note := "%d km/h onde o limite é %d km/h." % [roundi(m.speed), roundi(limit)]
	_rec = m.commit(id, note, 0.0) if _tier == 0 else m.upgrade(_rec, id, note)
	_tier = tier


## Só vale fora da faixa da direita e sem ninguém ou nada segurando (art. 219).
func _slowness(m: LawMonitor, limit: float, dt: float) -> void:
	var free := m.lane.right >= 0 and m.lane.junction < 0 and m.junction_ahead() > 60.0 and m.moving > 6.0
	if not free or m.speed >= limit * 0.5 or m.v.hazard or not Others.leader(m, 40.0).is_empty() or Climate.visibility() < 120.0:
		_slow = 0.0
		return
	_slow += dt
	if _slow > 8.0:
		_slow = 0.0
		m.commit("219", "", 30.0)


func _risk(m: LawMonitor, limit: float) -> void:
	# Cruzamento sem placa nem semáforo: precisa poder parar (arts. 44 e 220, IV).
	var j := m.lane.junction
	if j >= 0 and j != _junction and j < m.net.junctions.size():
		if m.net.junctions[j].control == &"none" and m.speed > maxf(30.0, limit * 0.8) + TOLERANCE:
			m.commit("220_grave", "Passou a %d km/h por um cruzamento sem sinalização." % roundi(m.speed))
	_junction = j
	if m.speed > 33.0:
		var school := m.net.zone_at(m.pos, &"school")
		if not school.is_empty() and Others.people_ahead(m, 18.0) > 0:
			m.commit("220_XIV", "Havia pedestres perto da escola.")
	# Curva rápida demais: a aceleração lateral denuncia.
	if m.speed > 35.0 and absf(m.v.angular_velocity.y) * m.speed / 3.6 > (4.2 if Climate.wet > 0.5 else 5.6) and not m.is_moto:
		m.commit("220_grave", "Entrou rápido demais na curva.")
