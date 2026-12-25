class_name ImpactFx
extends RefCounted
## Traduz `Events.impact` em partículas, tremor e câmera lenta.

const PER_STEP := 4
const SEE := 70.0                ## m; além disso ninguém vê caco
const FEEL := 32.0               ## m; alcance do tremor
const SOURCE_GAP := 90           ## ms
const SLOW_SPEED := 17.0         ## m/s contra o jogador
const CHIPS := {
	&"metal": &"metal", &"wood": &"wood", &"concrete": &"concrete", &"glass": &"glass", &"dirt": &"dirt", &"grass": &"dirt", &"sand": &"dust",
	&"tile": &"concrete", &"asphalt": &"concrete", &"plastic": &"dust", &"rubber": &"dust", &"flesh": &"dust", &"cardboard": &"dust",
	&"cloth": &"dust", &"food": &"dirt",
}

var _pending: Array[Impact] = []
var _recent := {}


func push(info: Impact) -> void:
	_pending.append(info)


## Uma vez por passo de física: o que mais importa primeiro, com teto.
func flush() -> void:
	if _pending.is_empty():
		return
	if _pending.size() > PER_STEP:
		_pending.sort_custom(func(a: Impact, b: Impact) -> bool: return a.intensity > b.intensity)
		_pending.resize(PER_STEP)
	var cam := Fx.get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.ZERO
	var shake := 0.0
	for info: Impact in _pending:
		var dist := eye.distance_to(info.position) if cam else 0.0
		if dist < SEE and _allowed(info):
			_burst(info)
		shake = maxf(shake, shake_for(info, dist))
		if info.speed >= SLOW_SPEED and info.kind in [Impact.Kind.VEHICLE, Impact.Kind.BODY] and _is_player(info) and Game.mode != Game.Mode.SANDBOX:
			Fx.slow_motion.trigger()
	_pending.clear()
	if _recent.size() > 100:
		_recent.clear()
	if shake > 0.04:
		Events.camera_shake.emit(shake)


## 0..1. A própria batida sacode inteira; a dos outros, menos, e some com a distância.
func shake_for(info: Impact, distance: float) -> float:
	if info.kind == Impact.Kind.LANDING and info.speed < 7.0 or info.tag == &"explosao":
		return 0.0                # quem explode já pede o próprio tremor
	var near := clampf(1.0 - distance / FEEL, 0.0, 1.0)
	return pow(clampf(info.speed / 22.0, 0.0, 1.0), 1.4) * near * (0.75 if _is_player(info) else 0.35)


func _is_player(info: Impact) -> bool:
	if not Game.is_playing():
		return false
	var gp := Game.gameplay
	# Sem lista tipada: quem bateu pode ter sido apagado desde a batida.
	return (is_instance_valid(info.source) and (info.source == gp.player or info.source == gp.control_target)) \
		or (is_instance_valid(info.other) and (info.other == gp.player or info.other == gp.control_target))


func _allowed(info: Impact) -> bool:
	if info.kind in [Impact.Kind.PROP_BREAK, Impact.Kind.GLASS, Impact.Kind.PART_LOST]:
		return true
	var key := info.source.get_instance_id() if is_instance_valid(info.source) else 0
	var now := Time.get_ticks_msec()
	if now - int(_recent.get(key, -1000)) < SOURCE_GAP:
		return false
	_recent[key] = now
	return true


func _burst(info: Impact) -> void:
	var v := info.speed
	var k := clampf(v / 20.0, 0.0, 1.0)
	var chips: StringName = CHIPS.get(info.material, &"dust")
	match info.kind:
		Impact.Kind.VEHICLE:
			if v > 3.0:
				Fx.burst(&"sparks", info.position, info.normal, k)
			if v > 6.0:
				Fx.burst(&"metal" if info.material in [&"metal", &"rubber"] else chips, info.position, info.normal, k)
		Impact.Kind.BODY:
			if v > 4.0:
				Fx.burst(&"dust", info.position, info.normal, k * 0.8)
			if v > 8.0:
				Fx.burst(&"stars", info.position + Vector3.UP * 0.3, Vector3.UP, k)
		Impact.Kind.PROP:
			if v > 4.0:
				Fx.burst(chips if v > 8.0 else &"dust", info.position, info.normal, k * 0.6)
		Impact.Kind.PROP_BREAK:
			if info.tag == &"explosao":
				Fx.burst(&"fire", info.position + Vector3.UP * 0.5, Vector3.UP, 1.0)
			else:
				Fx.burst(chips, info.position, info.normal, clampf(0.55 + k * 0.5, 0.0, 1.0))
		Impact.Kind.GLASS:
			# O vidro do carro já solta os próprios cacos.
			if info.source is not Vehicle:
				Fx.burst(&"glass", info.position, info.normal, clampf(0.6 + k * 0.4, 0.0, 1.0))
		Impact.Kind.PART_LOST:
			Fx.burst(&"sparks", info.position, Vector3.UP, 0.5)
		Impact.Kind.LANDING:
			if v > 5.0:
				Fx.burst(&"dust", info.position, Vector3.UP, k)
