class_name ServiceKit
extends Node3D
## Pintura e luzes de um veículo de serviço (ambulância ou viatura fictícia).
## As faixas são coladas na lataria: cada ponto vem de um raio lançado na malha.

const KINDS := {
	&"ambulancia": {"stripes": [["#c81e26", 0.38, 0.46, -0.40, 0.42]], "cross": true, "lamps": ["#ff2a30", "#ff2a30"], "text": ""},
	&"viatura": {"stripes": [["#f2c318", 0.50, 0.57, -0.40, 0.40], ["#20242b", 0.38, 0.49, -0.40, 0.40]], "cross": false, "lamps": ["#ff2a30", "#2a62ff"], "text": "TRÂNSITO"},
}
const COLS := 14
const LIFT := 0.008

static var _paint := {}             ## "tipo|veículo" -> [malha, ponto do letreiro, normal, altura do teto]

var kind := &""
var working := true                 ## Luzes de emergência ligadas.
var _lamps: Array[StandardMaterial3D] = []
var _t := 0.0


## Veste o corpo; a peça fica guardada nele e some quando o corpo é devolvido.
static func dress(b: TrafficBody, what: StringName, lights_on := true) -> void:
	b.repaint("#f4f5f4")
	var k: ServiceKit = b.get_node_or_null(NodePath(String(what)))
	if k == null:
		k = ServiceKit.new()
		k.name = what
		k._build(b, what)
		b.add_child(k)
	k.visible = true
	k.working = lights_on
	b.kit = k


func _build(b: TrafficBody, what: StringName) -> void:
	kind = what
	var spec: Dictionary = KINDS[what]
	var key := "%s|%s" % [what, b.vehicle_id]
	if not _paint.has(key):
		_paint[key] = _measure(b, spec)
	var made: Array = _paint[key]
	var skin := MeshInstance3D.new()
	skin.mesh = made[0]
	add_child(skin)
	if spec.text != "" and made[1] != Vector3.ZERO:
		for side: float in [-1.0, 1.0]:
			var t := Label3D.new()
			t.text = spec.text
			t.font_size = 72
			t.outline_size = 0
			t.pixel_size = 0.0021
			t.modulate = Color("#f4f5f4")
			t.shaded = true
			t.double_sided = false
			add_child(t)
			var out: Vector3 = made[2] * Vector3(side, 1, 1)
			t.transform = Transform3D(Basis.looking_at(-out, Vector3.UP), made[1] * Vector3(side, 1, 1) + out * 0.02)
	for i in 2:
		var lamp := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.46, 0.10, 0.20)
		lamp.mesh = box
		lamp.position = Vector3(-0.25 if i == 0 else 0.25, float(made[3]) + 0.05, float(made[4]))
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(String(spec.lamps[i])).darkened(0.25)
		m.emission_enabled = true
		m.emission = Color(String(spec.lamps[i]))
		m.emission_energy_multiplier = 0.1
		lamp.material_override = m
		add_child(lamp)
		_lamps.append(m)


static func _measure(b: TrafficBody, spec: Dictionary) -> Array:
	var shells: Array = []          # [malha de triângulos, transformação até o corpo]
	for n: Node in b.visual.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.visible or String(mi.name).begins_with("glass"):
			continue
		var xf := mi.transform
		var up := mi.get_parent() as Node3D
		while up != b.visual:
			xf = up.transform * xf
			up = up.get_parent() as Node3D
		shells.append([mi.mesh.generate_triangle_mesh(), xf])
	var size := TrafficPool.size_of(b.vehicle_id)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bands: Array = spec.stripes.duplicate()
	if spec.cross:
		bands.append_array([["#1d5fae", 0.53, 0.78, 0.205, 0.235], ["#1d5fae", 0.62, 0.69, 0.165, 0.275]])
	for row: Array in bands:
		for side: float in [-1.0, 1.0]:
			_band(st, shells, side, Color(String(row[0])), size.y * float(row[1]), size.y * float(row[2]), size.z * float(row[3]), size.z * float(row[4]))
	st.generate_normals()
	var mesh := st.commit()
	if mesh.get_surface_count() > 0:
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 0.45
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_material(0, mat)
	var door := _hit(shells, Vector3(3, size.y * 0.435, size.z * 0.02), Vector3.LEFT)
	var roof := _hit(shells, Vector3(0.2, 6, size.z * 0.04), Vector3.DOWN)
	return [mesh, door.get("position", Vector3.ZERO), door.get("normal", Vector3.RIGHT), roof.get("position", Vector3(0, size.y, 0)).y, size.z * 0.04]


static func _band(st: SurfaceTool, shells: Array, side: float, color: Color, y0: float, y1: float, z0: float, z1: float) -> void:
	st.set_color(color)
	var last: Array = []
	for i in COLS + 1:
		var z := lerpf(z0, z1, float(i) / COLS)
		var now: Array = []
		for y: float in [y0, (y0 + y1) * 0.5, y1]:
			var h := _hit(shells, Vector3(3 * side, y, z), Vector3(-side, 0, 0))
			# Vão de roda e canto: o raio passa direto ou entra fundo demais.
			if h.is_empty() or absf(h.position.x) < 0.45:
				now.clear()
				break
			now.append(h.position + Vector3(side * LIFT, 0, 0))
		if now.size() == 3 and last.size() == 3:
			for k in 2:
				var q: Array = [last[k], last[k + 1], now[k + 1], now[k]]
				for v: int in ([0, 1, 2, 0, 2, 3] if side > 0.0 else [0, 2, 1, 0, 3, 2]):
					st.add_vertex(q[v])
		last = now


static func _hit(shells: Array, from: Vector3, dir: Vector3) -> Dictionary:
	var best := {}
	for s: Array in shells:
		var back: Transform3D = (s[1] as Transform3D).affine_inverse()
		var h: Dictionary = (s[0] as TriangleMesh).intersect_ray(back * from, (back.basis * dir).normalized())
		if h.is_empty():
			continue
		var p: Vector3 = (s[1] as Transform3D) * (h.position as Vector3)
		if best.is_empty() or p.distance_squared_to(from) < best.position.distance_squared_to(from):
			var n: Vector3 = ((s[1] as Transform3D).basis * (h.normal as Vector3)).normalized()
			best = {"position": p, "normal": n if n.dot(dir) < 0.0 else -n}
	return best


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_t = fmod(_t + dt, 0.6)
	var left := _t < 0.3
	var pulse := working and fmod(_t, 0.15) < 0.09
	_lamps[0].emission_energy_multiplier = 5.0 if left and pulse else 0.1
	_lamps[1].emission_energy_multiplier = 5.0 if not left and pulse else 0.1
