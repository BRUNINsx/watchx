class_name ParkingCheck
## Confere o veículo parado: dentro da vaga, distância do meio-fio, ângulo e as
## proibições do art. 181. Só o resultado final conta; ajustes são livres (MBEDV).

const LINE_SLACK := 0.12           ## A roda pode encostar na linha.
const MAX_ANGLE := 12.0
const MOTO_ANGLE := 30.0           ## Tolerância do jogo: a lei não dá número.


## {center_in, inside, angle (graus), curb (m, INF se não houver guia), front, rear (folgas),
##  ids: [infrações], tips: [texto]}
static func at_spot(v: SimVehicle, spot: Dictionary) -> Dictionary:
	var xf := Transform3D(Basis(Vector3.UP, float(spot.yaw)), spot.pos)
	var inv := xf.affine_inverse()
	var hl := float(spot.len) * 0.5
	var hw := float(spot.width) * 0.5
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for c in v.corners():
		var p := inv * c
		lo = lo.min(Vector2(p.x, p.z))
		hi = hi.max(Vector2(p.x, p.z))
	var f := inv.basis * -v.global_basis.z
	var angle := rad_to_deg(absf(atan2(f.x, -f.z)))
	var reversed := angle > 90.0
	if spot.kind != "parallel" and reversed:
		angle = 180.0 - angle          # Vaga de frente ou de ré: tanto faz.
	var out := {"center_in": absf((lo.x + hi.x) * 0.5) < hw and absf((lo.y + hi.y) * 0.5) < hl,
		"angle": angle, "front": lo.y + hl, "rear": hl - hi.y, "left": lo.x + hw, "right": hw - hi.x, "curb": INF, "ids": [] as Array[String], "tips": [] as Array[String]}
	out.inside = lo.x > -hw - LINE_SLACK and hi.x < hw + LINE_SLACK and lo.y > -hl - LINE_SLACK and hi.y < hl + LINE_SLACK
	if spot.kind == "parallel" and v.is_moto():
		_moto(out, spot, lo, hi, angle)
	elif spot.kind == "parallel":
		out.curb = out.right if spot.get("curb", "right") == "right" else out.left
		if out.curb < -0.1:
			out.ids.append("181_VIII")
			out.tips.append("O veículo ficou sobre a calçada.")
		elif out.curb > 1.0:
			out.ids.append("181_III")
			out.tips.append("Ficou a %.1f m do meio-fio. O máximo é 50 cm." % out.curb)
		elif out.curb > 0.5:
			out.ids.append("181_II")
			out.tips.append("Ficou a %d cm do meio-fio. O máximo é 50 cm." % roundi(out.curb * 100.0))
		if reversed:
			out.ids.append("181_XV")
			angle = 180.0 - angle
	if spot.kind == "parallel" and v.is_moto():
		pass
	elif angle > MAX_ANGLE or (spot.kind != "parallel" and not out.inside):
		out.ids.append("181_IV")
		out.tips.append("O veículo está torto na vaga." if angle > MAX_ANGLE else "Parte do veículo ficou fora da marcação.")
	if spot.get("reserved", "") != "":
		out.ids.append("181_XX")
	return out


## CTB, art. 48, § 2º: sem sinalização que diga outra coisa, veículo de duas rodas
## fica perpendicular ao meio-fio e junto dele.
static func _moto(out: Dictionary, spot: Dictionary, lo: Vector2, hi: Vector2, angle: float) -> void:
	var hw := float(spot.width) * 0.5
	out.angle = absf(90.0 - angle)
	out.curb = hw - hi.x if spot.get("curb", "right") == "right" else lo.x + hw
	out.inside = lo.y > -float(spot.len) * 0.5 - LINE_SLACK and hi.y < float(spot.len) * 0.5 + LINE_SLACK
	if out.curb < -0.35:               # A roda para na guia; o para-lama passa um pouco dela.
		out.ids.append("181_VIII")
		out.tips.append("A moto ficou sobre a calçada.")
	elif out.curb > 1.0:
		out.ids.append("181_III")
		out.tips.append("Ficou a %.1f m do meio-fio. Encoste a roda na guia." % out.curb)
	elif out.curb > 0.5:
		out.ids.append("181_II")
		out.tips.append("Ficou a %d cm do meio-fio. Encoste a roda na guia." % roundi(out.curb * 100.0))
	if out.angle > MOTO_ANGLE or not out.inside:
		out.ids.append("181_IV")
		out.tips.append("Moto estaciona perpendicular ao meio-fio (art. 48, § 2º)." if out.angle > MOTO_ANGLE else "Parte da moto ficou fora da vaga.")


## Estacionou por conta própria (modo livre): regras do local.
static func anywhere(v: SimVehicle, net: RoadNet, users: RoadUsers = null) -> Array[String]:
	var out: Array[String] = []
	var pos := v.global_position
	for p in net.parking:
		if (p.pos as Vector3).distance_to(pos) < float(p.len) * 0.5:
			var r := at_spot(v, p)
			if r.center_in:
				return r.ids
	if not net.zone_at(pos, &"yard").is_empty():
		return out
	if v.surfaces.has(&"sidewalk"):
		out.append("181_VIII")
	for z: Array in [[&"bus_stop", "181_XIII"], [&"no_stopping", "181_XIX"], [&"no_parking", "181_XVIII"], [&"driveway", "181_IX"]]:
		if not net.zone_at(pos, z[0]).is_empty():
			out.append(z[1])
	var near := net.nearest(pos)
	if near.is_empty():
		return out
	var l: RoadLane = near.lane
	if l.junction >= 0:
		out.append("181_XII")
		return out
	if not l.next.is_empty() and net.lanes[l.next[0]].junction >= 0 and l.length - float(near.s) < 5.0:
		out.append("181_I")
	if absf(float(near.side)) < 0.6 and near.inside and out.is_empty():
		# Parado no meio da faixa: rodovia, fila dupla ou só longe da guia.
		var id := "181_V" if l.limit >= 80.0 else "181_III"
		if users and l.limit < 80.0:
			for u in users.near(pos, 4.5, users.player):
				if u.parked and (u.pos - pos).dot(v.global_basis.x) > 1.2:
					id = "181_XI"
		out.append(id)
	return out
