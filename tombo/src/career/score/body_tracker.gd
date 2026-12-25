class_name BodyTracker
extends RefCounted
## Observa o corpo do jogador: voo, queda, arremesso, piruetas do ragdoll e dano.
## Manobra controlada (parkour, mortal) chega por `Events.stunt`: ver StuntScorer.

const AIR_HEIGHT := 1.9          ## quadril acima disto do chão = no ar
const HIP_BONES := ["pelvis", "Hips", "hips", "DEF-hips", "mixamorig:Hips"]
const FLIP_NAMES := ["Pirueta!", "Pirueta dupla!", "Boneco de pano!"]

var score: ScoreSystem
var _probe := GroundProbe.new(Layers.SOLID)
var _spin := SpinTracker.new()
var _actor: Actor
var _exclude: Array[RID] = []
var _skeleton: Skeleton3D
var _hip := -1
var _mode := -1
var _air_time := 0.0
var _peak := 0.0
var _air_flips := 0
var _takeoff := Vector3.ZERO
var _thrown := false
var _throw_from := Vector3.ZERO
var _throw_best := 0.0
var _still := 0.0
var _last_pos := Vector3.ZERO
var _regions := {}


func _init(owner: ScoreSystem) -> void:
	score = owner


func airborne() -> bool:
	return _air_time > 0.3 and _air_time < 10.0


func fall_speed() -> float:
	return -_actor.focus_velocity().y if is_instance_valid(_actor) else 0.0


func reset() -> void:
	_regions.clear()
	_bind(_actor if is_instance_valid(_actor) else null)


func step(delta: float, actor: Actor) -> void:
	if actor != _actor:
		_regions.clear()
		_bind(actor)
	if actor == null:
		return
	var pos := actor.focus_point()
	var moved := pos.distance_to(_last_pos)
	_last_pos = pos
	if moved > 6.0:
		_bind(actor)
		return
	if actor.mode != _mode:
		_on_mode(actor, pos)
	if _mode == Actor.Mode.SEATED:
		_air_time = 0.0
		return
	_track_air(delta, pos)
	if _thrown:
		_track_throw(delta, actor, pos)
	elif _mode == Actor.Mode.RAGDOLL and actor.focus_velocity().length() > 5.0:
		# Já tinha parado e foi arremessado de novo (martelo, outro carro).
		_begin_throw(pos)
	elif actor.mode == Actor.Mode.CONTROLLED:
		score.metric_add(&"distance_foot", moved)


## Dano por região só soma o que passou do pior valor já visto nela.
func on_damaged(region: StringName, amount: float, fractured: bool) -> void:
	var before := float(_regions.get(region, 0.0))
	if amount > before:
		_regions[region] = amount
		var total := 0.0
		for r: StringName in _regions:
			total += float(_regions[r])
		score.metric_max(&"body_damage", total * 100.0)
		score.award("dmg:%s:%.2f" % [region, amount], "Doeu", 500.0 * (amount - before), false)
	if fractured and score.award_once("crec:" + String(region), "Crec!", 400.0):
		score.metric_add(&"fractures", 1.0)


func _bind(actor: Actor) -> void:
	_actor = actor
	_skeleton = null
	_mode = -1
	_thrown = false
	_air_time = 0.0
	_air_flips = 0
	_spin.reset()
	if actor == null:
		return
	_mode = actor.mode
	_exclude = [actor.get_rid()]
	_last_pos = actor.focus_point()
	_takeoff = _last_pos
	var found := actor.find_children("*", "Skeleton3D", true, false)
	if not found.is_empty():
		_skeleton = found[0]
		_hip = 0
		for bone: String in HIP_BONES:
			if _skeleton.find_bone(bone) >= 0:
				_hip = _skeleton.find_bone(bone)
				break


func _on_mode(actor: Actor, pos: Vector3) -> void:
	_mode = actor.mode
	if _mode == Actor.Mode.RAGDOLL:
		_begin_throw(pos)
	elif _thrown:
		_end_throw()


func _track_air(delta: float, pos: Vector3) -> void:
	var grounded := _probe.height(_actor, pos, 2.4, _exclude) < AIR_HEIGHT
	if grounded:
		if _air_time > 0.7:
			_land(pos)
		_air_time = 0.0
		_air_flips = 0
		_peak = pos.y
		_takeoff = pos
		_spin.reset()
		return
	_air_time += delta
	_peak = maxf(_peak, pos.y)
	score.metric_max(&"airtime", _air_time)
	# Só o ragdoll: o mortal comandado já vem pronto em `Events.stunt`.
	if _mode == Actor.Mode.RAGDOLL and _spin.feed(_hip_basis()) > 0:
		_air_flips += 1
		score.metric_add(&"body_flips", 1.0)
		score.award("flip%d@%s" % [_air_flips, ScoreRules.cell(_takeoff, 8.0)], FLIP_NAMES[mini(_air_flips, 3) - 1], 350.0 * _air_flips)


func _land(pos: Vector3) -> void:
	var drop := _peak - pos.y
	score.metric_max(&"fall", drop)
	var place := ScoreRules.cell(_takeoff, 8.0)
	if drop > 5.0:
		score.award("fall@" + place, "Queda de %d m" % roundi(drop), 55.0 * drop + 120.0 * _air_time)
	else:
		score.award("air@" + place, "Voo livre", 160.0 * pow(_air_time, 1.3))


func _track_throw(delta: float, actor: Actor, pos: Vector3) -> void:
	_throw_best = maxf(_throw_best, Vector2(pos.x - _throw_from.x, pos.z - _throw_from.z).length())
	score.metric_max(&"throw", _throw_best)
	_still = _still + delta if actor.focus_velocity().length() < 0.6 else 0.0
	if _still > 0.6:
		_end_throw()


func _begin_throw(pos: Vector3) -> void:
	_thrown = true
	_throw_from = pos
	_throw_best = 0.0
	_still = 0.0


func _end_throw() -> void:
	_thrown = false
	if _throw_best > 4.0:
		score.award("throw@" + ScoreRules.cell(_throw_from, 10.0), "Arremesso de %d m" % roundi(_throw_best), 42.0 * _throw_best)


func _hip_basis() -> Basis:
	if _skeleton and _hip >= 0 and _hip < _skeleton.get_bone_count():
		return _skeleton.global_basis * _skeleton.get_bone_global_pose(_hip).basis
	return _actor.global_basis
