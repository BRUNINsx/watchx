class_name ImpactSounds
extends RefCounted
## Escolhe o som de cada `Events.impact`: material diz a amostra, velocidade diz
## o peso. Junta as batidas do passo e toca só as que mais importam.

const PER_STEP := 5
const SOURCE_GAP := 70           ## ms entre dois sons do mesmo corpo
const HIT := {
	&"metal": "lataria_leve", &"wood": "madeira_batida", &"concrete": "concreto_batida", &"glass": "vidro_trinca",
	&"plastic": "plastico_batida", &"rubber": "borracha", &"flesh": "corpo_leve", &"dirt": "terra_batida",
	&"cardboard": "plastico_batida", &"cloth": "corpo_leve", &"food": "corpo_leve", &"asphalt": "concreto_batida", &"tile": "concreto_batida",
	&"grass": "terra_batida", &"sand": "terra_batida",
}
const BREAK := {
	&"metal": "lataria_media", &"wood": "madeira_quebra", &"concrete": "concreto_quebra", &"glass": "vidro_estilhaca",
	&"plastic": "plastico_quebra", &"rubber": "borracha", &"flesh": "corpo_forte", &"dirt": "terra_batida",
	&"cardboard": "madeira_batida", &"cloth": "corpo_leve", &"food": "corpo_forte",
}
const HOLLOW := ["barril", "tambor", "barrel", "lixeira", "cilindro"]

var _pending: Array[Impact] = []
## corpo -> [instante, intensidade]
var _recent := {}


func push(info: Impact) -> void:
	_pending.append(info)


## Uma vez por passo de física.
func flush() -> void:
	if _pending.is_empty():
		return
	if _pending.size() > PER_STEP:
		_pending.sort_custom(func(a: Impact, b: Impact) -> bool: return _weight(a) > _weight(b))
		_pending.resize(PER_STEP)
	var now := Time.get_ticks_msec()
	for info: Impact in _pending:
		if _allowed(info, now):
			_sound(info)
	_pending.clear()
	if _recent.size() > 150:
		_recent.clear()


func _weight(i: Impact) -> float:
	var w := i.intensity
	if i.kind in [Impact.Kind.PROP_BREAK, Impact.Kind.GLASS, Impact.Kind.PART_LOST]:
		w += 0.3
	elif i.kind == Impact.Kind.BODY:
		w += 0.15
	return w


## Um corpo por vez, a não ser que a nova batida seja bem mais forte.
func _allowed(info: Impact, now: int) -> bool:
	if info.kind != Impact.Kind.VEHICLE and info.kind != Impact.Kind.BODY and info.kind != Impact.Kind.PROP:
		return true
	var key := info.source.get_instance_id() if is_instance_valid(info.source) else 0
	var last: Array = _recent.get(key, [-100000, 0.0])
	if now - int(last[0]) < SOURCE_GAP and info.intensity < float(last[1]) * 1.4:
		return false
	_recent[key] = [now, info.intensity]
	return true


func _sound(info: Impact) -> void:
	var v := info.speed
	var power := clampf(v / 22.0, 0.08, 1.0)
	match info.kind:
		Impact.Kind.VEHICLE:
			var id := "lataria_leve" if v < 5.5 else ("lataria_media" if v < 13.0 else "lataria_forte")
			var room := {"lataria_leve": 5.5, "lataria_media": 13.0, "lataria_forte": 26.0}[id] as float
			Sfx.play_3d(id, info.position, clampf(v / room, 0.25, 1.0))
			if info.material != &"metal" and HIT.has(info.material) and v > 4.0:
				Sfx.play_3d(HIT[info.material], info.position, power)
		Impact.Kind.BODY:
			if v < 7.0:
				Sfx.play_3d("corpo_leve", info.position, clampf(v / 7.0, 0.2, 1.0))
			else:
				Sfx.play_3d("corpo_forte", info.position, clampf(v / 18.0, 0.4, 1.0))
				if is_instance_valid(info.source) and info.source is Actor and (info.source as Actor).is_player and randf() < 0.35:
					Sfx.play_3d("ai", info.position, 0.9)
		Impact.Kind.PROP:
			var id: String = HIT.get(info.material, "concreto_batida")
			if info.material == &"metal" and _is_hollow(String(info.tag)):
				id = "barril"
			Sfx.play_3d(id, info.position, clampf(v / 14.0, 0.1, 1.0), _size_pitch(info.source))
		Impact.Kind.PROP_BREAK:
			# A explosão toca o próprio som.
			if info.tag != &"explosao":
				Sfx.play_3d(BREAK.get(info.material, "concreto_quebra"), info.position, clampf(0.55 + power * 0.5, 0.0, 1.0), _size_pitch(info.source))
		Impact.Kind.GLASS:
			Sfx.play_3d("vidro_estilhaca", info.position, clampf(0.6 + power * 0.4, 0.0, 1.0))
		Impact.Kind.PART_LOST:
			Sfx.play_3d("borracha" if String(info.tag).contains("wheel") or String(info.tag).contains("roda") else "peca_solta", info.position, 0.9)
		Impact.Kind.LANDING:
			Sfx.footstep(info.material, info.position, 1.0, 0.86)
			if v > 4.5:
				Sfx.play_3d("corpo_leve", info.position, clampf(v / 11.0, 0.2, 1.0))


## Objeto pesado soa mais grave que o leve do mesmo material.
## Sem tipo: o objeto que quebrou pode já ter sumido quando o som sai.
func _size_pitch(body: Variant) -> float:
	if is_instance_valid(body) and body is RigidBody3D:
		return clampf(pow((body as RigidBody3D).mass / 25.0, -0.10), 0.72, 1.3)
	return 1.0


func _is_hollow(id: String) -> bool:
	for word: String in HOLLOW:
		if id.contains(word):
			return true
	return false
