class_name VehicleGlass
extends RefCounted
## Vidros: inteiro, trincado, estilhaçado.

const CRACK_AT := 3.5
const SHATTER_AT := 9.0
const REACH := 1.5

var vehicle: Vehicle
var states := {}                     ## nome -> 0 inteiro, 1 trincado, 2 sem vidro


func _init(v: Vehicle) -> void:
	vehicle = v
	for pane: StringName in v.visual.panes:
		states[pane] = 0


func on_hit(hit: VehicleCrash.Hit) -> void:
	for pane: StringName in states:
		if states[pane] == 2:
			continue
		var center: Vector3 = vehicle.visual.panes[pane].center
		var near := clampf(1.35 - hit.local.distance_to(center) / (REACH + hit.extent), 0.0, 1.0)
		var hard := hit.full * near / sqrt(vehicle.spec.armor)
		if hard > SHATTER_AT:
			shatter(pane, hit.before)
		elif hard > CRACK_AT:
			states[pane] = 1
			vehicle.visual.set_pane(pane, 1, hit.local)


## Bala no ponto `local`: trinca o vidro mais perto; no segundo tiro, estoura.
func on_bullet(local: Vector3) -> bool:
	var best: StringName = &""
	var best_d := 0.75
	for pane: StringName in states:
		var d := local.distance_to(vehicle.visual.panes[pane].center)
		if states[pane] < 2 and d < best_d:
			best_d = d
			best = pane
	if best.is_empty():
		return false
	if states[best] == 0:
		states[best] = 1
		vehicle.visual.set_pane(best, 1, local)
		Sfx.play_3d("vidro_trinca", vehicle.to_global(local), 0.8)
	else:
		shatter(best, vehicle.linear_velocity)
	return true


func shatter(pane: StringName, velocity := Vector3.ZERO) -> void:
	if states.get(pane, 2) == 2:
		return
	states[pane] = 2
	vehicle.visual.set_pane(pane, 2)
	if not vehicle.is_inside_tree():
		return
	var at := vehicle.to_global(vehicle.visual.panes[pane].center)
	var dir := velocity.normalized() if velocity.length_squared() > 1.0 else vehicle.global_basis.y
	Fx.burst(&"glass", at, dir, 1.0)
	var info := Impact.make(Impact.Kind.GLASS, at, velocity.length(), 0.0, vehicle)
	info.material = &"glass"
	info.tag = pane
	info.normal = dir
	Events.impact.emit(info)


func restore() -> void:
	for pane: StringName in states:
		states[pane] = 0
		vehicle.visual.set_pane(pane, 0)


func to_json() -> Dictionary:
	var out := {}
	for pane: StringName in states:
		if states[pane] != 0:
			out[String(pane)] = states[pane]
	return out


func from_json(d: Dictionary) -> void:
	for key: String in d:
		if states.has(StringName(key)):
			states[StringName(key)] = int(d[key])
			vehicle.visual.set_pane(StringName(key), int(d[key]), Vector3.ZERO)
