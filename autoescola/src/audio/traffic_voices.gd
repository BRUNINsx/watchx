class_name TrafficVoices
extends Node3D
## Som do trânsito em volta: poucas vozes, dadas a quem se ouve mais (perto e
## grande antes de longe e pequeno), e a sirene de quem está em emergência.

const VOICES := {"low": 3, "medium": 4, "high": 6, "ultra": 7}
const HEAR := 60.0
const REVIEW := 0.3                      ## s entre revisões de quem tem voz.
const AIR := 343.0
const MOTORS := {&"car": [&"motor_flex", &"motor_quatro", &"motor_flex", &"motor_diesel"], &"moto": [&"motor_moto_leve", &"motor_moto_leve", &"motor_scooter"],
	&"bus": [&"motor_onibus"], &"truck": [&"motor_caminhao"]}
const BIG := {&"bus": 7.0, &"truck": 7.0, &"moto": 3.0, &"car": 0.0}
## Marcha lenta e giro de troca.
const REVS := {&"car": [850.0, 2600.0], &"moto": [1500.0, 5600.0], &"bus": [620.0, 1800.0], &"truck": [650.0, 1900.0]}
const SHIFTS: Array[float] = [0.0, 5.0, 10.0, 16.0, 24.0]        ## m/s em que engata cada marcha.
const MID_PULL := 3                      ## Gravação usada: giro médio, puxando.


class Seat:
	extends Node3D
	var user: RoadUser
	var motors: Dictionary = {}
	var motor: SoundLoop
	var road: SoundLoop
	var recorded := 2000.0
	var revs := 800.0
	var speed := 0.0
	var effort := 0.0


var users: RoadUsers
var _seats: Array[Seat] = []
var _sirens: Array[SoundLoop] = []
var _alarm: Array[RoadUser] = []
var _review := 0.0


func setup(road_users: RoadUsers) -> void:
	users = road_users
	for i in int(VOICES.get(Quality.preset, 4)):
		var s := Seat.new()
		add_child(s)
		s.road = SoundLoop.make(s, &"piso_asfalto", &"Rua")
		_seats.append(s)
	for i in 2:
		_sirens.append(SoundLoop.make(self, &"sirene", &"Rua"))


func active() -> int:
	return _seats.filter(func(s: Seat) -> bool: return s.user != null).size()


func sirens_on() -> int:
	return _sirens.filter(func(l: SoundLoop) -> bool: return l.playing).size()


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or users == null:
		return
	var ear := cam.global_position
	_review -= delta
	if _review <= 0.0:
		_review = REVIEW
		_seat_loudest(ear)
	for s in _seats:
		_sound(s, ear, delta)
	for i in _sirens.size():
		var u: RoadUser = _alarm[i] if i < _alarm.size() else null
		if u:
			_sirens[i].global_position = u.pos + Vector3.UP * 2.0
			_sirens[i].aim_from(ear, 0.0, doppler(u, ear), delta)
		else:
			_sirens[i].aim(-80.0, 1.0, delta)


func _seat_loudest(ear: Vector3) -> void:
	var seated: Array[RoadUser] = []
	for s in _seats:
		if s.user and (s.user not in users.list or s.user.parked or s.user.pos.distance_to(ear) > HEAR):
			s.user = null
		if s.user:
			seated.append(s.user)
	_alarm.clear()
	var best: Array = []
	for u in users.list:
		if u.is_player or not MOTORS.has(u.kind):
			continue
		if u.emergency:
			_alarm.append(u)
		var d := u.pos.distance_to(ear)
		if not u.parked and d < HEAR:
			# Quem já toca leva 4 dB de vantagem: a voz não fica pulando.
			best.append([Sfx.distance_db(d, HEAR) + BIG[u.kind] + (4.0 if u in seated else 0.0), u])
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	best = best.slice(0, _seats.size()).map(func(b: Array) -> RoadUser: return b[1])
	for s in _seats:
		if s.user and s.user not in best:
			s.user = null
	for u: RoadUser in best:
		if u in seated:
			continue
		for s in _seats:
			if s.user == null and (s.motor == null or not s.motor.playing):
				_sit(s, u)
				break


func _sit(s: Seat, u: RoadUser) -> void:
	var options: Array = MOTORS[u.kind]
	var id: StringName = options[(u.node.get_instance_id() if is_instance_valid(u.node) else 0) % options.size()]
	if not s.motors.has(id):
		s.motors[id] = SoundLoop.make(s, id, &"Rua", MID_PULL)
	s.motor = s.motors[id]
	s.recorded = Sfx.bank.find(id).revs[1]
	s.user = u
	s.speed = u.speed()


func _sound(s: Seat, ear: Vector3, delta: float) -> void:
	if s.motor == null:
		return
	if s.user == null:
		s.motor.aim(-80.0, s.motor.pitch_scale, delta)
		s.road.aim(-80.0, s.road.pitch_scale, delta)
		return
	var u := s.user
	s.global_position = u.pos + Vector3.UP * 0.6
	var v := u.speed()
	# Só acelerando o motor aparece; em velocidade constante quem se ouve é o pneu.
	s.effort = lerpf(s.effort, clampf((v - s.speed) / maxf(delta, 0.001) * 0.6, 0.0, 1.0), minf(delta * 3.0, 1.0))
	s.speed = v
	s.revs = lerpf(s.revs, revs_at(u.kind, v), minf(delta * 5.0, 1.0))
	var shift := doppler(u, ear)
	s.motor.aim_from(ear, -9.0 + 8.0 * s.effort + BIG[u.kind], shift * s.revs / s.recorded, delta)
	s.road.aim_from(ear, TyreSound.decades(v, 14.0, 30.0) + 3.0 + 3.0 * Climate.wet, shift * (0.85 + v * 0.014 + 0.3 * Climate.wet), delta)


## Giro de um câmbio imaginário: cai a cada troca e sobe até a próxima.
static func revs_at(kind: StringName, v: float) -> float:
	var idle: float = REVS[kind][0]
	var top: float = REVS[kind][1]
	for i in range(SHIFTS.size() - 1, -1, -1):
		if v >= SHIFTS[i]:
			var next: float = SHIFTS[i + 1] if i + 1 < SHIFTS.size() else SHIFTS[i] * 1.7
			return maxf(idle, top * v / next)
	return idle


static func doppler(u: RoadUser, ear: Vector3) -> float:
	return AIR / maxf(AIR + u.vel.dot(ear.direction_to(u.pos)), 200.0)
