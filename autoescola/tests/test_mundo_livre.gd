extends SceneTree
## Nada sólido na trajetória das faixas: caixas de colisão e calçada longe do eixo, com
## folga maior por onde passam ônibus e carreta. Também: chão embaixo de cada faixa e
## vagas livres sem obstáculo.
var ok := 0
var bad := 0

const MEIA := 1.35                  ## meia largura do veículo com folga
const PESADO := 1.6
const CATS_PESADAS := ["C", "D", "E"]


func check(cond: bool, msg: String) -> void:
	if cond:
		ok += 1
	else:
		bad += 1
		printerr("FAIL ", msg)


func _initialize() -> void:
	for id: String in ["pista", "cidade", "serra"]:
		if FileAccess.file_exists("res://assets/world/%s_cena.json" % id):
			await _mapa(id)
	print("Results: %d passed, %d failed" % [ok, bad])
	quit(1 if bad else 0)


func _mapa(id: String) -> void:
	var net := RoadNet.load_map(id)
	var cena: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/%s_cena.json" % id))
	var pesadas := {}
	for r: Dictionary in net.routes:
		var so_pesado := true
		for c: String in r.cats:
			so_pesado = so_pesado and c in CATS_PESADAS
		if so_pesado:
			var via := PackedInt32Array(r.via)
			for l: int in net.path_via(via):
				pesadas[l] = true
	var grade := {}
	for c: Array in cena.caixas:
		if c[1] > 4.4 or c[1] + c[4] < 0.3 + net_y(net, c):
			continue
		var raio: float = Vector2(c[3], c[5]).length() * 0.5 + 2.0
		for i in range(floori((c[0] - raio) / 16.0), floori((c[0] + raio) / 16.0) + 1):
			for k in range(floori((c[2] - raio) / 16.0), floori((c[2] + raio) / 16.0) + 1):
				grade.get_or_add(Vector2i(i, k), []).append(c)
	var perto := []
	for l: RoadLane in net.lanes:
		if l.kind != &"drive":
			continue
		var quer: float = PESADO if pesadas.has(l.id) else MEIA
		var s := 0.0
		while s <= l.length:
			var p := l.point(s)
			for c: Array in grade.get(Vector2i(floori(p.x / 16.0), floori(p.z / 16.0)), []):
				var d := _dist(c, p)
				if d < quer:
					perto.append("faixa %d s=%.0f a %.2f m da caixa (%.1f, %.1f)" % [l.id, s, d, c[0], c[2]])
			s += 0.5
	check(perto.is_empty(), "%s: %d pontos com obstáculo na trajetória: %s" % [id, perto.size(), ", ".join(perto.slice(0, 4))])
	var presas := []
	for v: Dictionary in net.parking:
		if not v.free:
			continue
		var pv := Vector3(v.pos[0], v.pos[1], v.pos[2])
		var b := Basis(Vector3.UP, v.yaw)
		for a: float in [-0.45, -0.2, 0.0, 0.2, 0.45]:
			for t: float in [-0.4, 0.0, 0.4]:
				var q := pv + b * Vector3(t * v.width, 0, a * v.len)
				for c: Array in grade.get(Vector2i(floori(q.x / 16.0), floori(q.z / 16.0)), []):
					if _dist(c, q) < 0.02:
						presas.append(v.id)
	check(presas.is_empty(), "%s: vagas ocupadas por obstáculo: %s" % [id, presas.slice(0, 5)])
	await _chao(id, net, pesadas)


func net_y(_n: RoadNet, c: Array) -> float:
	return minf(0.0, c[1])


func _dist(c: Array, p: Vector3) -> float:
	var l := Vector2(p.x - c[0], p.z - c[2]).rotated(c[6])
	return Vector2(maxf(absf(l.x) - c[3] * 0.5, 0.0), maxf(absf(l.y) - c[5] * 0.5, 0.0)).length()


## Raio de cima em cada faixa: tem chão, na altura certa, e é pista (não guia) na largura do veículo.
func _chao(id: String, net: RoadNet, pesadas: Dictionary) -> void:
	var cena := (load("res://assets/world/%s.glb" % id) as PackedScene).instantiate()
	root.add_child(cena)
	for i in 3:
		await physics_frame
	var esp := root.get_world_3d().direct_space_state
	var furos := []
	var guias := []
	for l: RoadLane in net.lanes:
		if l.kind != &"drive":
			continue
		var s := 0.5
		while s < l.length:
			var p := l.point(s)
			var lado := l.dir(s).cross(Vector3.UP)
			var meia: float = 1.4 if pesadas.has(l.id) else 1.1
			for t: float in [0.0, -meia, meia]:
				var q := p + lado * t + Vector3(0.013, 0, 0.017)       # fora da emenda dos triângulos
				var r := esp.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3.UP * 1.0, q - Vector3.UP * 2.0))
				if r.is_empty() or absf(r.position.y - q.y) > 0.35:
					furos.append("faixa %d (%.1f, %.1f)" % [l.id, q.x, q.z])
				elif r.collider.name.begins_with("sidewalk") or r.collider.name.begins_with("grass"):
					guias.append("faixa %d (%.1f, %.1f)" % [l.id, q.x, q.z])
			s += 2.0
	check(furos.is_empty(), "%s: %d pontos sem chão: %s" % [id, furos.size(), ", ".join(furos.slice(0, 4))])
	check(guias.is_empty(), "%s: %d pontos sobre a calçada: %s" % [id, guias.size(), ", ".join(guias.slice(0, 6))])
	cena.queue_free()
	await process_frame
