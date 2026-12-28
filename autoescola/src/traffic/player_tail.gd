class_name PlayerTail
extends RefCounted
## O reboque do jogador (carreta, ônibus articulado) aos olhos dos outros: uma
## fila de blocos curtos, que acompanham a dobra sem inchar nas curvas.

const PIECE := 4.7                  ## Comprimento máximo de cada bloco (m).

var parts: Array[RoadUser] = []
var length := 0.0                   ## Do para-choque dianteiro ao fim do reboque, em linha reta.
var _of: SimVehicle


func update(u: RoadUser) -> void:
	var v := u.node as SimVehicle if u else null
	if v == null or not is_instance_valid(v) or v.trailer_body == null:
		parts.clear()
		length = u.half_len * 2.0 if u else 0.0
		_of = null
		return
	var t := (v as ArticulatedBody).trailer
	if _of != v:
		_build(u, v, t.params)
	var xf := t.global_transform
	var fwd := -xf.basis.z
	for i in parts.size():
		var p := parts[i]
		p.pos = xf * Vector3(0, 0, t.params.body_z + (float(i) + 0.5 - parts.size() * 0.5) * p.half_len * 2.0)
		p.forward = fwd
		p.vel = t.linear_velocity
		p.parked = u.parked


## O registro do jogador traz o comprimento do conjunto inteiro centrado no
## cavalo; aqui ele passa a cobrir só o cavalo e os blocos cobrem o resto.
func _build(u: RoadUser, v: SimVehicle, p: VehicleParams) -> void:
	_of = v
	u.half_len = v.params.size.z * 0.5 + absf(v.params.body_z)
	parts.clear()
	var n := ceili(p.size.z / PIECE)
	for i in n:
		var r := RoadUser.new()
		r.kind = u.kind
		r.node = v
		r.is_player = true
		r.half_len = p.size.z / n * 0.5
		r.half_width = p.size.x * 0.5
		parts.append(r)
	length = u.half_len + v.params.hitch.z + p.body_z + p.size.z * 0.5
