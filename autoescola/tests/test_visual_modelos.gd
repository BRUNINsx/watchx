extends TestBase
## Todos os veículos do catálogo carregam nos três níveis, com as peças do contrato, as
## medidas pedidas e a contagem de triângulos que o Android aguenta.

const CAR := ["cabin", "wheel", "handbrake", "shifter", "stalk_l", "stalk_r", "hazard", "pedal_brake", "pedal_throttle", "driver_seat", "seat_back",
	"mirror_l", "mirror_r", "window_switch", "vent_c", "defog", "sun_visor_l", "needle_speed", "needle_rpm", "wiper_l", "eye", "instructor_eye", "glass"]
const DOOR := ["door_l", "window_l", "door_handle_in"]
const BIKE := ["cabin", "fork", "wheel", "mirror_l", "mirror_r", "key", "lever_clutch", "lever_brake", "stand", "start_button", "stalk_l", "headlight_switch", "needle_speed", "eye"]
const MAX_TRIS: Array[int] = [90000, 6000, 900]
const LOOSE := ["mirror", "acc_", "glass_acc_", "school", "wiper", "stalk", "stand", "lever"]

var defs: Array = []


func _vehicles() -> Array:
	if defs.is_empty():
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/vehicles.json"))
		defs = raw if raw is Array else (raw as Dictionary).get("vehicles", [])
	return defs


func _tris(v: VehicleVisual) -> int:
	var n := 0
	for m: Node in v.find_children("*", "MeshInstance3D", true, false):
		var mesh := (m as MeshInstance3D).mesh
		for s in mesh.get_surface_count() if mesh else 0:
			var idx: Variant = mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
			n += (idx as PackedInt32Array).size() / 3
	return n


## Caixa da carroceria pelos vértices (a caixa de uma peça girada sairia inchada), sem
## espelho, acessório, antena nem alavanca.
func _box(v: VehicleVisual) -> AABB:
	var out := AABB()
	for m: Node in v.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or _loose(mi, v):
			continue
		var at := Transform3D.IDENTITY
		var n: Node3D = mi
		while n != v:
			at = n.transform * at
			n = n.get_parent()
		for s in mi.mesh.get_surface_count():
			var pts: PackedVector3Array = at * (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			if out.size == Vector3.ZERO:
				out = AABB(pts[0], Vector3.ONE * 0.001)
			for p in pts:
				out = out.expand(p)
	return out


func _loose(n: Node, top: Node) -> bool:
	while n != top:
		if LOOSE.any(func(p: String) -> bool: return String(n.name).begins_with(p)):
			return true
		n = n.get_parent()
	return false


func t_niveis() -> bool:
	check(_vehicles().size() >= 27, "catálogo com %d veículos" % _vehicles().size())
	for d: Dictionary in _vehicles():
		for lod in 3:
			var v := VehicleVisual.create(d.id, lod)
			var n := _tris(v)
			check(v.has_mesh() and n > 100 and n <= MAX_TRIS[lod], "%s nível %d: %d triângulos (até %d)" % [d.id, lod, n, MAX_TRIS[lod]])
			if v.trailer:
				var t := _tris(v.trailer)
				check(v.trailer.has_mesh() and t > 50 and t <= MAX_TRIS[lod], "%s reboque nível %d: %d triângulos" % [d.id, lod, t])
				v.trailer.free()
			v.free()
	return true


func t_pecas() -> bool:
	for d: Dictionary in _vehicles():
		var v := VehicleVisual.create(d.id, 0)
		var bike := v.part(&"fork") != null
		var want: Array = (BIKE if bike else CAR).duplicate()
		if not bike and "l" in (v.meta.doors as Array):
			want.append_array(DOOR)
		if not bike and d.transmission == "manual":
			want.append("pedal_clutch")
		if not bike:                    # atrás da cabine do caminhão só há parede: dois espelhos
			var lorry: bool = d.kind == "truck" or d.id == "carreta"
			check((v.part(&"mirror_c") == null) == lorry and (v.meta.cabin.mirrors as Dictionary).has("c") != lorry, "%s: espelho central só onde se vê a traseira" % d.id)
		var missing := want.filter(func(p: String) -> bool: return v.part(StringName(p)) == null)
		check(missing.is_empty(), "%s tem as peças do contrato %s" % [d.id, missing])
		if not bike:
			check(v.part(&"key") != null or v.part(&"start_button") != null, "%s tem chave ou botão de partida" % d.id)
			check(d.transmission == "manual" or v.part(&"pedal_clutch") == null, "%s: embreagem só no manual" % d.id)
		var cab: Dictionary = v.meta.get("cabin", {})
		check(cab.has("mirrors") and (bike or cab.has("belt")), "%s traz as medidas da cabine" % d.id)
		_free(v)
	return true


func t_medidas() -> bool:
	for d: Dictionary in _vehicles():
		if d.id == "onibus_eletrico":   # usa a malha do urbano; a diferença são as baterias no teto
			continue
		var v := VehicleVisual.create(d.id, 0)
		var b := _box(v)
		if v.trailer:
			var h: Array = v.meta.hitch
			b = b.merge(Transform3D(Basis.IDENTITY, Vector3(0, 0, h[2])) * _box(v.trailer))
		for i in 3:
			near(b.size[i], float(d.size[i]), float(d.size[i]) * 0.05, "%s %s" % [d.id, ["largura", "altura", "comprimento"][i]])
		_free(v)
	return true


func t_movimento() -> bool:
	for id: String in ["hatch_manual", "moto_street", "caminhao_toco", "onibus_urbano", "carreta"]:
		var v := VehicleVisual.create(id, 0)
		root.add_child(v)
		if v.trailer:
			root.add_child(v.trailer)
		var n := (v.meta.wheels as Array).size() + (0 if v.trailer == null else (v.trailer.meta.wheels as Array).size())
		var spin := PackedFloat32Array()
		var travel := PackedFloat32Array()
		spin.resize(n)
		travel.resize(n)
		travel.fill(0.03)
		v.set_wheels(0.4, spin, travel)
		var before := v.part(&"needle_speed").transform
		v.set_needles(60.0, 2500.0)
		check(not before.is_equal_approx(v.part(&"needle_speed").transform), id + ": o ponteiro anda")
		v.set_steering_wheel(1.0)
		if v.part(&"door_l"):
			v.set_door("l", 1.0)
			check(not v.home(&"door_l").is_equal_approx(v.part(&"door_l").transform), id + ": a porta abre")
		elif v.part(&"door_r"):
			v.set_door("r", 1.0)
			check(not v.home(&"door_r").is_equal_approx(v.part(&"door_r").transform), id + ": a porta de embarque corre")
		if v.part(&"wiper_l"):
			v.set_wiper(1)
			for k in 12:
				await process_frame
			check(v.is_processing(), id + ": o limpador trabalha")
		v.set_school(true)
		var band := v.part(&"school") if v.part(&"school") else v.trailer.part(&"school")   # na carreta ela vai no semirreboque
		check(band != null and band.visible, id + ": faixa AUTOESCOLA")
		v.set_lights(2, true, true, 1, false)
		var spots := v.find_children("*", "SpotLight3D", true, false).filter(func(s: Node) -> bool: return (s as SpotLight3D).visible)
		check(spots.size() in [1, 2], "%s: %d fachos acesos" % [id, spots.size()])
		v.set_lights(0, false, false, 0, false)
		check(not spots.any(func(s: Node) -> bool: return (s as SpotLight3D).visible), id + ": fachos apagam")
		_free(v)
	return true


## Res. 1.020, art. 128: a faixa dá a volta no veículo.
func t_faixa_em_volta() -> bool:
	for d: Dictionary in _vehicles():
		var v := VehicleVisual.create(d.id, 0)
		if (v.part(&"door_l") or v.part(&"door_r")) and v.trailer == null and d.kind != "truck":
			var b := (v.part(&"school") as MeshInstance3D).mesh.get_aabb()
			check(b.size.z > float(d.size[2]) * 0.9 and b.size.x > float(d.size[0]) * 0.9, "%s: faixa em volta (%.1f m de %.1f)" % [d.id, b.size.z, d.size[2]])
		_free(v)
	return true


func t_garagem() -> bool:
	for d: Dictionary in _vehicles():
		var v := VehicleVisual.create(d.id, 0)
		var lib := VehicleMeshes.parts(v.model, 0)
		var opt: Dictionary = v.meta.look_options
		var bad: Array = []
		for w: Dictionary in opt.wheels:
			if not lib.has("wheel_" + String(w.id)):
				bad.append(w.id)
		for a: Dictionary in opt.accessories:
			if not lib.keys().any(func(k: String) -> bool: return k.trim_prefix("glass_").begins_with("acc_" + String(a.id))):
				bad.append(a.id)
		check(bad.is_empty() and (opt.colors as Array).size() > 2, "%s: toda opção da garagem tem malha %s" % [d.id, bad])
		_free(v)
	return true


func _free(v: VehicleVisual) -> void:
	if v.trailer:
		v.trailer.free()
	v.free()
