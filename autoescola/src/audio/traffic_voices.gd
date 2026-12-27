class_name TrafficVoices
extends Node3D
## Motor e pneu dos veículos mais próximos do trânsito, com poucas vozes que
## trocam de dono, e sirene de quem está em emergência. Só lê `RoadUsers`.

const SLOTS := {"low": 3, "medium": 4, "high": 6, "ultra": 8}
const RADIUS := 55.0
const PICK_EVERY := 0.25
const SOUND_SPEED := 340.0
## Famílias por tipo; o carro sorteia a sua pelo nó e fica com ela.
const FAMILY := {&"car": [&"motor_flex", &"motor_quatro", &"motor_flex", &"motor_diesel"], &"moto": [&"motor_moto160", &"motor_moto160", &"motor_scooter"],
	&"bus": [&"motor_onibus"], &"truck": [&"motor_caminhao"]}
## Giro em marcha lenta e quanto sobe dentro de cada marcha.
const REVS := {&"car": [850.0, 2700.0], &"moto": [1500.0, 6200.0], &"bus": [600.0, 1900.0], &"truck": [620.0, 2000.0]}
const GEAR_TOPS: Array[float] = [6.0, 11.0, 17.0, 25.0, 45.0]      ## m/s em que cada marcha acaba.
const BAND := 2                                                    ## Faixa usada: média, com carga.


class Slot:
	var user: RoadUser
	var fade := 0.0
	var root := Node3D.new()
	var engines: Dictionary = {}          ## família -> LoopVoice (criada na primeira vez).
	var engine: LoopVoice
	var roll: LoopVoice
	var rpm := 800.0
	var band_rpm := 1900.0                ## Giro em que o laço foi gravado.
	var last_speed := 0.0
	var push := 0.0


var users: RoadUsers
var _slots: Array[Slot] = []
var _sirens: Array[LoopVoice] = []
var _loud: Array[RoadUser] = []           ## Em emergência agora.
var _wait := 0.0


func setup(road_users: RoadUsers) -> void:
	users = road_users
	for i in int(SLOTS.get(Quality.preset, 4)):
		var s := Slot.new()
		add_child(s.root)
		s.roll = LoopVoice.new(s.root, &"rolagem_asfalto", AudioBuses.STREET)
		_slots.append(s)
	for i in 2:
		var root := Node3D.new()
		add_child(root)
		_sirens.append(LoopVoice.new(root, &"sirene", AudioBuses.STREET))


func active() -> int:
	return _slots.filter(func(s: Slot) -> bool: return s.user != null).size()


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or users == null:
		return
	var ear := cam.global_position
	_wait -= delta
	if _wait <= 0.0:
		_wait = PICK_EVERY
		_pick(ear)
	for s in _slots:
		_run(s, ear, delta)
	for i in _sirens.size():
		_siren(_sirens[i], _loud[i] if i < _loud.size() else null, ear)


## Os mais próximos ficam com as vozes; quem já tem não perde por pouco.
func _pick(ear: Vector3) -> void:
	var near: Array = []
	var loud: Array[RoadUser] = []
	for u in users.list:
		if u.is_player or not FAMILY.has(u.kind):
			continue
		if u.emergency:
			loud.append(u)
		if u.parked:
			continue
		var d := u.pos.distance_to(ear) - (8.0 if _owner(u) else 0.0)
		if d < RADIUS:
			near.append([d, u])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	near.resize(mini(near.size(), _slots.size()))
	var chosen: Array[RoadUser] = []
	for n: Array in near:
		chosen.append(n[1])
	for s in _slots:
		if s.user and s.user not in chosen:
			s.user = null
	for u in chosen:
		if _owner(u) == null:
			for s in _slots:
				if s.user == null and s.fade < 0.02:
					_assign(s, u)
					break
	_loud = loud


func _owner(u: RoadUser) -> Slot:
	for s in _slots:
		if s.user == u:
			return s
	return null


func _assign(s: Slot, u: RoadUser) -> void:
	var list: Array = FAMILY[u.kind]
	var family: StringName = list[(u.node.get_instance_id() if is_instance_valid(u.node) else 0) % list.size()]
	if s.engine:
		s.engine.stop()
	if not s.engines.has(family):
		s.engines[family] = LoopVoice.new(s.root, family, AudioBuses.STREET, false, BAND)
	s.engine = s.engines[family]
	s.band_rpm = float(Sfx.library.get_def(String(family)).rpms[1])
	s.user = u
	s.last_speed = u.speed()


func _run(s: Slot, ear: Vector3, delta: float) -> void:
	s.fade = move_toward(s.fade, 1.0 if s.user else 0.0, delta * 3.0)
	if s.engine == null:
		return
	var pitch := 1.0
	if s.user:
		var u := s.user
		s.root.global_position = u.pos + Vector3.UP * 0.6
		var v := u.speed()
		s.push = lerpf(s.push, clampf((v - s.last_speed) / maxf(delta, 0.001) / 2.0, 0.0, 1.0), 1.0 - exp(-delta * 3.0))
		s.last_speed = v
		s.rpm = lerpf(s.rpm, _rpm(u.kind, v), 1.0 - exp(-delta * 6.0))
		pitch = _doppler(u, ear)
	if s.fade <= 0.0:
		s.engine.apply(0.0, 1.0)
		s.roll.apply(0.0, 1.0)
		return
	s.engine.apply(s.fade * (0.30 + 0.35 * s.push), pitch * s.rpm / s.band_rpm)
	var k := clampf(s.last_speed / 20.0, 0.0, 1.0)
	s.roll.apply(s.fade * pow(k, 0.8) * lerpf(0.6, 0.9, Climate.wet), pitch * (0.75 + 0.45 * k + 0.35 * Climate.wet))


## Câmbio imaginário: sobe dentro da marcha e cai ao trocar.
func _rpm(kind: StringName, v: float) -> float:
	var range_: Array = REVS[kind]
	if v < 0.4:
		return range_[0]
	var low := 0.0
	for top in GEAR_TOPS:
		if v < top:
			return lerpf(range_[0], range_[1], clampf(0.35 + 0.65 * (v - low) / (top - low), 0.0, 1.0) if low > 0.0 else v / top)
		low = top * 0.75
	return range_[1]


func _doppler(u: RoadUser, ear: Vector3) -> float:
	var away := (u.pos - ear).normalized()
	return clampf(SOUND_SPEED / (SOUND_SPEED + u.vel.dot(away)), 0.85, 1.18)


func _siren(voice: LoopVoice, u: RoadUser, ear: Vector3) -> void:
	if u == null:
		voice.apply(0.0, 1.0)
		return
	voice.player.get_parent_node_3d().global_position = u.pos + Vector3.UP * 2.0
	voice.apply(1.0, _doppler(u, ear))
