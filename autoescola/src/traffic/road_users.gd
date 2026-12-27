class_name RoadUsers
extends RefCounted
## Registro de todos que estão na via. Um por sessão (`Session.users`).

var list: Array[RoadUser] = []
var player: RoadUser


func add(u: RoadUser) -> void:
	list.append(u)
	if u.is_player:
		player = u


func remove(u: RoadUser) -> void:
	list.erase(u)
	if player == u:
		player = null


func near(pos: Vector3, radius: float, skip: RoadUser = null) -> Array[RoadUser]:
	var out: Array[RoadUser] = []
	var r2 := radius * radius
	for u in list:
		if u != skip and u.pos.distance_squared_to(pos) < r2:
			out.append(u)
	return out


func pedestrians_on(crosswalk: int) -> Array[RoadUser]:
	var out: Array[RoadUser] = []
	for u in list:
		if u.kind == &"ped" and u.crosswalk == crosswalk and (u.crossing or u.waiting):
			out.append(u)
	return out
