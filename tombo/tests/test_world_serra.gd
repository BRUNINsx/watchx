extends "res://tests/world_rig.gd"
## Serra Gelada: descida, travessia do lago, rampa de esqui e teleférico.


func t_places() -> bool:
	await _load("serra_gelada")
	for kind: String in ["player", "trilha"]:
		_check_foot(kind)
	for kind: String in ["vehicle", "pico", "salto"]:
		_check_car(kind)
	_check_zones(["neve_1", "neve_2", "neve_3", "neve_4", "neve_fim", "gelo_1", "gelo_2", "gelo_3", "gelo_4", "gelo_5", "gelo_6", "gelo_fim", "salto_pouso"], 22.0)
	_check_closed(Vector2(149, 129), -4.0, 80.0)
	for p: Array in [[-60.0, 72.0, "ice"], [-20.0, 104.0, "ice"], [-20.0, 82.9, "water"], [20.0, 60.0, "snow"]]:
		var hit := _ray(Vector3(p[0], 30, p[1]), Vector3(p[0], -5, p[1]))
		check(not hit.is_empty() and hit.collider.get_meta("surface", "") == p[2], "superfície %s em %s" % [p[2], p])
	await _check_rest()
	return true


func t_downhill() -> bool:
	for id: String in ["compacto", "picape"]:
		await _load("serra_gelada")
		var v: Variant = await _car(id, _spot("pico"))
		var path: Array = []
		for z in ["neve_1", "neve_2", "neve_3", "neve_4", "neve_fim"]:
			check(get_nodes_in_group("zones").any(func(n: Node) -> bool: return n.zone_id == z), "zona " + z)
		for p: Array in ROAD:
			path.append(p)
		var t := Engine.get_physics_frames()
		await _drive(v, path, 150.0, 14.0)
		var secs := (Engine.get_physics_frames() - t) / 60.0
		check("neve_fim" in zones, "%s desce a serra em %.0f s (está em %s)" % [id, secs, (v.global_position as Vector3).snappedf(0.1)])
		for z in ["neve_1", "neve_2", "neve_3", "neve_4"]:
			check(z in zones, "%s passa por %s" % [id, z])
	return true


## Eixo da estrada, igual a serra_base.ESTRADA.
const ROAD := [[-96, -93], [-58, -97], [-8, -91], [44, -93], [84, -84], [98, -64], [78, -46], [40, -41], [-8, -46], [-58, -44], [-90, -32],
	[-97, -12], [-76, 4], [-34, 5], [10, 2], [54, 0], [88, 10], [99, 34], [86, 56], [66, 72], [52, 82]]


func t_ice_route() -> bool:
	await _load("serra_gelada")
	var a: Variant = await _actor(_spot("trilha"))
	for p: Array in [[-0.5, 88], [-8.2, 89.2], [-16, 86.8], [-23.8, 89.4], [-32, 87.6], [-40.6, 86.4], [-48.4, 89], [-56.2, 87.2], [-64.2, 88.8], [-72.4, 87.2], [-80, 88.4], [-87.6, 88.2], [-91.4, 87], [-95, 88.8], [-101.5, 88]]:
		var ok := await _run_to(a, p[0], p[1])
		check(ok, "travessia: chega a %s (está em %s, modo %d)" % [p, (a.global_position as Vector3).snappedf(0.1), a.mode])
		if not ok:
			break
	for z in ["gelo_1", "gelo_2", "gelo_3", "gelo_4", "gelo_5", "gelo_6", "gelo_fim"]:
		check(z in zones, "travessia passa por " + z)
	return true


func t_ski_jump() -> bool:
	for id: String in ["compacto", "esportivo"]:
		await _load("serra_gelada")
		var v: Variant = await _car(id, _spot("salto"))
		v.throttle = 1.0
		var lip := 0.0
		var land := 0.0
		for i in 60 * 12:
			await physics_frame
			var z: float = v.global_position.z
			if z > -8.0 and lip == 0.0:
				lip = v.linear_velocity.length() * 3.6
				v.throttle = 0.0
			if lip > 0.0 and land == 0.0 and z > -4.0 and v.dynamics.on_ground > 0:
				land = z
			if land > 0.0 and i % 60 == 0:
				break
		check(land > 15.0 and land < 100.0, "%s voa %.0f m (lábio a %.0f km/h)" % [id, land + 8.0, lip])
		check("salto_pouso" in zones, "%s entra na zona de pouso" % id)
	return true


## O piso das cabines passa por cima da neve, da estrada e do que houver nela.
func t_cable_car_clears_ground() -> bool:
	await _load("serra_gelada")
	var line: Node3D = root.find_children("CableCar", "Node3D", true, false)[0]
	var pts: PackedVector3Array = line.points
	var along := (pts[-1] - pts[0]) * Vector3(1, 0, 1)
	var across := Vector3.UP.cross(along.normalized())
	var masts: Array[RID] = []
	for car: Node in line.get_children():
		masts.append((car as CollisionObject3D).get_rid())
	var worst := INF
	var over_road := INF
	for i in range(1, pts.size()):
		var n := ceili(pts[i].distance_to(pts[i - 1]))
		for k in n:
			var c := pts[i - 1].lerp(pts[i], float(k) / n)
			if minf(Vector2(c.x - pts[0].x, c.z - pts[0].z).length(), Vector2(c.x - pts[-1].x, c.z - pts[-1].z).length()) < 13.0:
				continue                             # na estação a cabine encosta no piso
			for s: float in [-3.5, -2.4, -1.3, 1.3, 2.4, 3.5]:
				var floor_at := c + across * s + Vector3.DOWN * 6.9
				var ray := PhysicsRayQueryParameters3D.create(floor_at + Vector3.UP * 2.4, floor_at + Vector3.DOWN * 40.0, 1, masts)
				var hit: Dictionary = root.world_3d.direct_space_state.intersect_ray(ray)
				if hit.is_empty():
					continue
				var gap: float = floor_at.y - hit.position.y
				if gap < 0.8:
					print("    folga %.1f m em %s" % [gap, floor_at.snappedf(0.1)])
				worst = minf(worst, gap)
				if absf(floor_at.z + 95.0) < 6.0:
					over_road = minf(over_road, gap)
	check(worst > 0.8, "cabine nunca encosta no chão (menor folga %.1f m)" % worst)
	check(over_road > 5.0, "passa alto sobre a estrada (%.1f m)" % over_road)
	return true


func t_cable_car_carries() -> bool:
	await _load("serra_gelada")
	var line: Node3D = root.find_children("CableCar", "Node3D", true, false)[0]
	check(line.get_child_count() == 6, "seis cabines")
	var car: Node3D = line.get_child(0)
	var a: Variant = await _actor(Transform3D(Basis(), car.global_position + Vector3.UP * 0.25))
	var from: Vector3 = a.global_position
	await sim(5.0)
	var gap: Vector3 = a.global_position - car.global_position
	check(from.distance_to(a.global_position) > 15.0 and absf(gap.x) < 1.2 and absf(gap.z) < 1.5, "passageiro vai junto (andou %.1f m, folga %s)" % [from.distance_to(a.global_position), gap.snappedf(0.01)])
	return true
