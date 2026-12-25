class_name VehicleDents
extends RefCounted
## Lista de amassados no espaço do carro. O mesmo cálculo roda no shader (malha)
## e aqui (casco de colisão, rodas, faróis), então o que se vê é o que colide.

const MAX := 16
const HULL_STEP := 0.05             ## Refaz o casco a cada 5 cm cedidos.

var vehicle: Vehicle
var count := 0
var points := PackedVector4Array()  ## xyz = onde bateu, w = raio.
var pushes := PackedVector4Array()  ## xyz = direção para dentro, w = profundidade.
var changed := false

var _hulls: Array[PackedVector3Array] = []
var _shapes: Array[ConvexPolygonShape3D] = []
var _hull_total := 0.0


func _init(v: Vehicle) -> void:
	vehicle = v
	points.resize(MAX)
	pushes.resize(MAX)
	for h: Array in v.def.get("physics", {}).get("hulls", []):
		var pts := PackedVector3Array()
		for raw: Array in h:
			var q := VehicleSpec.vec(raw)
			pts.append(q)
			pts.append(Vector3(-q.x, q.y, q.z))
		_hulls.append(pts)
		var shape := ConvexPolygonShape3D.new()
		shape.points = pts
		var node := CollisionShape3D.new()
		node.shape = shape
		_shapes.append(shape)
		v.add_child(node)


## Quanto a lataria ainda cede nesse ponto e direção.
func room(local: Vector3, dir: Vector3) -> float:
	var s := vehicle.spec.size
	# Frente e traseira têm zona de deformação; lateral e teto, bem menos.
	var limit := absf(dir.z) * minf(s.z * 0.105, 0.5) + absf(dir.x) * 0.2 + absf(dir.y) * (0.22 if dir.y < 0.0 else 0.03)
	return limit - depth_at(local, dir)


## Profundidade acumulada em volta do ponto, na direção dada.
func depth_at(local: Vector3, dir: Vector3) -> float:
	var total := 0.0
	for i in count:
		var q := Vector3(points[i].x, points[i].y, points[i].z)
		var d := Vector3(pushes[i].x, pushes[i].y, pushes[i].z)
		var align := d.dot(dir)
		if align > 0.5 and q.distance_to(local) < points[i].w:
			total += pushes[i].w * align
	return total


func add(local: Vector3, dir: Vector3, depth: float, radius: float) -> void:
	changed = true
	_hull_total += depth
	# Mesma região e direção: aprofunda em vez de gastar outro lugar da lista.
	for i in count:
		var q := Vector3(points[i].x, points[i].y, points[i].z)
		var d := Vector3(pushes[i].x, pushes[i].y, pushes[i].z)
		if d.dot(dir) > 0.75 and q.distance_to(local) < maxf(points[i].w, radius) * 0.55:
			pushes[i].w += depth
			points[i].w = maxf(points[i].w, radius)
			return
	var slot := count
	if count < MAX:
		count += 1
	else:
		slot = 0
		for i in MAX:
			if pushes[i].w < pushes[slot].w:
				slot = i
		if pushes[slot].w > depth:
			return
	points[slot] = Vector4(local.x, local.y, local.z, radius)
	pushes[slot] = Vector4(dir.x, dir.y, dir.z, depth)


## Mesma conta do shader: comprime a zona de contato como sanfona.
func displace(p: Vector3) -> Vector3:
	var out := p
	for i in count:
		var q := Vector3(points[i].x, points[i].y, points[i].z)
		var d := Vector3(pushes[i].x, pushes[i].y, pushes[i].z)
		var depth := pushes[i].w
		var rel := p - q
		var along := rel.dot(d)
		var fall := 1.0 - smoothstep(points[i].w * 0.45, points[i].w, (rel - d * along).length())
		out += d * (depth * fall * clampf(1.0 - along / (depth * 2.4 + 0.12), 0.0, 1.0))
	return out


## Atualiza a colisão quando a deformação já faz diferença.
func refresh_hull(force := false) -> void:
	if _hull_total < HULL_STEP and not force:
		return
	_hull_total = 0.0
	for i in _hulls.size():
		var pts := _hulls[i].duplicate()
		for j in pts.size():
			pts[j] = displace(pts[j])
		_shapes[i].points = pts


func clear() -> void:
	count = 0
	changed = true
	refresh_hull(true)


func to_json() -> Array:
	var out := []
	for i in count:
		var p := points[i]
		var d := pushes[i]
		out.append([p.x, p.y, p.z, p.w, d.x, d.y, d.z, d.w])
	return out


func from_json(list: Array) -> void:
	count = 0
	for raw: Array in list:
		if raw.size() < 8 or count >= MAX:
			continue
		points[count] = Vector4(raw[0], raw[1], raw[2], raw[3])
		pushes[count] = Vector4(raw[4], raw[5], raw[6], raw[7])
		count += 1
	changed = true
	refresh_hull(true)
