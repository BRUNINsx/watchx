class_name CabinState
extends RefCounted
## Posição de tudo que o motorista ajusta: banco, encosto, volante e espelhos. Só
## conta e geometria, sem desenho: a mesma regra serve ao jogo, ao examinador e aos
## testes. "Espelho ajustado" aqui quer dizer que o raio que sai do olho, bate no
## espelho e volta aponta mesmo para trás do veículo.

const SLIDE := Vector2(-0.12, 0.12)       ## Banco: para a frente é negativo (m).
const LIFT := Vector2(-0.03, 0.05)
const RECLINE := Vector2(-0.12, 0.45)     ## Encosto (rad): positivo deita.
const TILT := Vector2(-0.16, 0.16)
const SWING := 0.45                       ## Espelho: até 26 graus para cada lado.
const KNEE_TOLERANCE := 0.035
const BACK_GOOD := Vector2(0.02, 0.24)
const MIRROR_TOLERANCE := deg_to_rad(4.5) ## Erro aceito na direção refletida.

var height := 1.70
var slide := 0.0
var lift := 0.0
var recline := 0.12
var tilt := 0.0
## l, c, r -> Vector2(giro para o lado, inclinação) somado à posição de fábrica.
var mirrors := {}
var window := 0.0                         ## 0 fechada, 1 aberta.
var visor := 0.0

var is_moto := false
var _faces := {}                          ## l|c|r -> {pos, size, yaw, pitch, round}
var _eye := Vector3(-0.36, 1.2, 0.1)
var _hip := Vector3(-0.36, 0.5, 0.25)
var _length := 4.0


func setup(meta: Dictionary, size: Vector3, moto: bool) -> void:
	is_moto = moto
	_length = size.z
	_eye = _vec(meta.get("eye"), Vector3(0.0 if moto else -0.36, size.y * 0.8, 0.1))
	var cab: Dictionary = meta.get("cabin", {})
	_hip = _vec(cab.get("hip"), _eye + Vector3(0, -0.68, 0.16))
	_faces = cab.get("mirrors", {})
	if _faces.is_empty():
		_faces = _guess_faces(size)
	mirrors.clear()
	for id: String in _faces:
		mirrors[id] = Vector2.ZERO


## Sem medidas do modelo: espelhos onde costumam ficar.
func _guess_faces(size: Vector3) -> Dictionary:
	var half := size.x * 0.5 + 0.08
	if is_moto:
		return {"l": {"pos": [-0.34, _eye.y - 0.32, _eye.z - 0.48], "size": [0.13, 0.09], "yaw": 0.0, "pitch": 0.0},
			"r": {"pos": [0.34, _eye.y - 0.32, _eye.z - 0.48], "size": [0.13, 0.09], "yaw": 0.0, "pitch": 0.0}}
	var out := {"l": {"pos": [-half, _eye.y - 0.2, _eye.z - 0.62], "size": [0.18, 0.12], "yaw": 0.0, "pitch": 0.0},
		"r": {"pos": [half, _eye.y - 0.2, _eye.z - 0.62], "size": [0.18, 0.12], "yaw": 0.0, "pitch": 0.0}}
	if size.y < 2.2:
		out["c"] = {"pos": [0.0, _eye.y + 0.12, _eye.z - 0.48], "size": [0.24, 0.065], "yaw": 0.0, "pitch": 0.0}
	return out


static func _vec(a: Variant, def: Vector3) -> Vector3:
	return Vector3(a[0], a[1], a[2]) if a is Array and a.size() == 3 else def


func face_ids() -> Array:
	return _faces.keys()


func face_size(id: String) -> Vector2:
	return Vector2(_faces[id].size[0], _faces[id].size[1])


func face_round(id: String) -> float:
	return float(_faces[id].get("round", minf(_faces[id].size[0], _faces[id].size[1]) * 0.3))


# --- Banco e volante --------------------------------------------------------------

## Olho do motorista no espaço do veículo: muda com a altura da pessoa e o banco.
func eye() -> Vector3:
	var body := (height - 1.70) * 0.52
	if is_moto:
		return _eye + Vector3(0, body, body * 0.15)
	var torso := _eye.y - _hip.y + body
	var lean := recline - 0.12
	return Vector3(_eye.x, _hip.y + lift + torso * cos(lean), _eye.z + slide + torso * sin(lean))


## Onde o banco deve ficar para esta pessoa: perna mais longa, banco mais atrás.
func ideal_slide() -> float:
	return clampf((height - 1.70) * 0.42, SLIDE.x + 0.02, SLIDE.y - 0.02)


func seat_ok() -> bool:
	return is_moto or (absf(slide - ideal_slide()) <= KNEE_TOLERANCE and recline >= BACK_GOOD.x and recline <= BACK_GOOD.y)


func seat_hint() -> String:
	if is_moto or seat_ok():
		return "Banco no lugar: o pé alcança o fundo do pedal com o joelho dobrado."
	var d := slide - ideal_slide()
	if d > KNEE_TOLERANCE:
		return "Longe dos pedais: a perna estica para chegar ao fundo. Traga o banco para a frente."
	if d < -KNEE_TOLERANCE:
		return "Perto demais: o joelho bate no painel. Leve o banco para trás."
	return "Encosto muito deitado: os ombros saem do encosto." if recline > BACK_GOOD.y else "Encosto reto demais."


# --- Espelhos ---------------------------------------------------------------------

## Base do espelho no espaço do veículo: +Z sai da face, +X é a direita de quem olha
## para a face por trás do vidro.
func face(id: String) -> Transform3D:
	var f: Dictionary = _faces[id]
	var a: Vector2 = mirrors[id]
	var b := Basis(Vector3.UP, _neutral(id).x + float(f.get("yaw", 0.0)) + a.x) * Basis(Vector3.RIGHT, _neutral(id).y + float(f.get("pitch", 0.0)) + a.y)
	return Transform3D(b, _vec(f.pos, Vector3.ZERO))


## Giro de fábrica: o certo para uma pessoa de 1,70 m com o banco no meio.
func _neutral(id: String) -> Vector2:
	return _angles(_face_pos(id), _eye, _target(id))


func _face_pos(id: String) -> Vector3:
	return _vec(_faces[id].pos, Vector3.ZERO)


## Para onde o reflexo deve apontar: o interno pega o vidro de trás; os externos,
## a pista ao lado com uma beirada do próprio veículo.
func _target(id: String) -> Vector3:
	match id:
		"l":
			return Vector3(-0.13, -0.035, 1.0).normalized()
		"r":
			return Vector3(0.13, -0.035, 1.0).normalized()
	return Vector3(0.0, -0.03, 1.0).normalized()


## A normal do espelho é a bissetriz entre o caminho até o olho e o alvo.
static func _angles(at: Vector3, from_eye: Vector3, target: Vector3) -> Vector2:
	var n := ((from_eye - at).normalized() + target).normalized()
	return Vector2(atan2(n.x, n.z), -asin(clampf(n.y, -1.0, 1.0)))


## Direção que o motorista vê no centro do espelho.
func sight(id: String) -> Vector3:
	var f := face(id)
	var into := (f.origin - eye()).normalized()
	return into.bounce(f.basis.z.normalized())


func mirror_error(id: String) -> float:
	return sight(id).angle_to(_target(id))


func mirror_ok(id: String) -> bool:
	return mirror_error(id) <= MIRROR_TOLERANCE


func mirrors_ok() -> bool:
	return _faces.keys().all(func(id: String) -> bool: return mirror_ok(id))


func mirror_hint(id: String) -> String:
	if mirror_ok(id):
		return {"c": "Espelho interno certo: aparece o vidro de trás inteiro.",
			"l": "Espelho esquerdo certo: uma beirada do veículo e a pista ao lado.",
			"r": "Espelho direito certo: uma beirada do veículo e a pista ao lado."}[id]
	var got := sight(id)
	var want := _target(id)
	var dx := atan2(got.x, got.z) - atan2(want.x, want.z)
	var dy := got.y - want.y
	if absf(dx) > absf(dy):
		return "Está mostrando muito à %s. Vire o espelho." % ("direita" if dx > 0.0 else "esquerda")
	return "Está mostrando muito o céu. Abaixe o espelho." if dy > 0.0 else "Está mostrando muito o chão. Levante o espelho."


func turn_mirror(id: String, by: Vector2) -> void:
	var a: Vector2 = mirrors[id] + by
	mirrors[id] = Vector2(clampf(a.x, -SWING, SWING), clampf(a.y, -SWING, SWING))


# --- Conjunto ---------------------------------------------------------------------

## Como o motorista anterior deixou: fora do lugar, mas sem exagero.
func disturb(rng: RandomNumberGenerator) -> void:
	slide = clampf(ideal_slide() + (0.07 + rng.randf() * 0.03) * (1.0 if rng.randf() < 0.5 else -1.0), SLIDE.x, SLIDE.y)
	recline = 0.12 + rng.randf_range(0.14, 0.24)
	for id: String in mirrors:
		mirrors[id] = Vector2(rng.randf_range(0.1, 0.2) * (1.0 if rng.randf() < 0.5 else -1.0), rng.randf_range(-0.12, 0.12))


## Ajusta tudo para esta pessoa (instrutor, robôs e a opção "já ajustado").
func fit() -> void:
	slide = ideal_slide()
	lift = 0.0
	recline = 0.12
	tilt = 0.0
	for id: String in mirrors:
		aim_mirror(id)


func aim_mirror(id: String) -> void:
	var f: Dictionary = _faces[id]
	mirrors[id] = _angles(_face_pos(id), eye(), _target(id)) - _neutral(id) - Vector2(float(f.get("yaw", 0.0)), float(f.get("pitch", 0.0)))


func to_dict() -> Dictionary:
	var m := {}
	for id: String in mirrors:
		m[id] = [mirrors[id].x, mirrors[id].y]
	return {"slide": slide, "lift": lift, "recline": recline, "tilt": tilt, "mirrors": m, "window": window}


func from_dict(d: Dictionary) -> void:
	slide = clampf(d.get("slide", slide), SLIDE.x, SLIDE.y)
	lift = clampf(d.get("lift", lift), LIFT.x, LIFT.y)
	recline = clampf(d.get("recline", recline), RECLINE.x, RECLINE.y)
	tilt = clampf(d.get("tilt", tilt), TILT.x, TILT.y)
	window = clampf(d.get("window", window), 0.0, 1.0)
	for id: String in d.get("mirrors", {}):
		if mirrors.has(id):
			mirrors[id] = Vector2(d.mirrors[id][0], d.mirrors[id][1])
