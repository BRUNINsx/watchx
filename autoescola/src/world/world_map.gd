class_name WorldMap
extends Node3D
## Cenário da sessão: carrega o mapa gerado em art/world, dá colisão com o tipo de
## piso e liga o que muda sozinho (semáforos, noite, vegetação).

const DIR := "res://assets/world/"
const SHADER := preload("res://src/world/cenario.gdshader")
const CAMADA := 1 << 9               ## Camada visual do cenário: as luzes de poste pulam ela.
## Distância em que cada tipo de bloco some (m). 0 = nunca.
const ALCANCE := {"chao": 0.0, "predio": 0.0, "miudo": 230.0}
const SOMBRA := {"chao": false, "predio": true, "miudo": true}

var net: RoadNet
var map_id := ""
var data := {}                       ## <id>_cena.json
var material := ShaderMaterial.new()
var _miudos: Array[GeometryInstance3D] = []


func setup(session: Session) -> void:
	build(session.config.map, session.net)


func build(id: String, malha: RoadNet) -> void:
	map_id = id
	net = malha
	WeatherGlobals.ensure()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + id + "_cena.json"))
	data = parsed if parsed is Dictionary else {}
	_material()
	_malhas()
	_caixas()
	_muros()
	var luzes := SignalHeads.new()
	luzes.name = "Semaforos"
	add_child(luzes)
	luzes.setup(net)
	var postes := StreetLights.new()
	postes.name = "Postes"
	add_child(postes)
	postes.setup(data.get("postes", []))
	if not (data.get("arvores", []) as Array).is_empty():
		var verde := Vegetation.new()
		verde.name = "Vegetacao"
		add_child(verde)
		verde.setup(data.arvores, material)
	Climate.changed.connect(_noite)
	Quality.changed.connect(_qualidade)
	_noite()
	_qualidade()


func _material() -> void:
	material.shader = SHADER
	material.set_shader_parameter(&"cor", load(DIR + "cenario_cor.webp"))
	material.set_shader_parameter(&"relevo", load(DIR + "cenario_relevo.webp"))
	material.set_shader_parameter(&"luz", load(DIR + map_id + "_luz.webp"))
	var l: Array = data.get("limite", [-500, -500, 500, 500])
	material.set_shader_parameter(&"limite", Vector4(l[0], l[1], l[2] - l[0], l[3] - l[1]))


func _malhas() -> void:
	var cena: Node3D = (load(DIR + map_id + ".glb") as PackedScene).instantiate()
	cena.name = "Malhas"
	add_child(cena)
	for n: Node in cena.find_children("*", "", true, false):
		var tipo := String(n.name).get_slice("_", 0)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			mi.material_override = material
			mi.layers = CAMADA
			mi.visibility_range_end = ALCANCE.get(tipo, 0.0)
			mi.visibility_range_end_margin = 15.0 if mi.visibility_range_end > 0.0 else 0.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if SOMBRA.get(tipo, true) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if tipo == "miudo":
				_miudos.append(mi)
		elif n is StaticBody3D:
			_solido(n as StaticBody3D, StringName(tipo))


func _solido(b: StaticBody3D, piso: StringName) -> void:
	b.collision_layer = Layers.WORLD
	b.collision_mask = 0
	b.set_meta(&"surface", piso)


## Paredes, postes e muros: caixas num corpo por bloco de 128 m.
func _caixas() -> void:
	var corpos := {}
	for c: Array in data.get("caixas", []):
		var k := Vector2i(floori(c[0] / 128.0), floori(c[2] / 128.0))
		if not corpos.has(k):
			var b := StaticBody3D.new()
			_solido(b, &"concrete")
			add_child(b)
			corpos[k] = b
		_caixa(corpos[k], Vector3(c[0], c[1] + c[4] * 0.5, c[2]), Vector3(c[3], c[4], c[5]), c[6])


## Fim do mapa: parede invisível para ninguém cair do mundo.
func _muros() -> void:
	var l: Array = data.get("limite", [])
	if l.size() < 4:
		return
	var b := StaticBody3D.new()
	b.name = "Limite"
	_solido(b, &"grass")
	add_child(b)
	var w: float = l[2] - l[0]
	var d: float = l[3] - l[1]
	var c := Vector3((l[0] + l[2]) * 0.5, 20.0, (l[1] + l[3]) * 0.5)
	for s: float in [-1.0, 1.0]:
		_caixa(b, c + Vector3(s * w * 0.5, 0, 0), Vector3(1, 60, d), 0.0)
		_caixa(b, c + Vector3(0, 0, s * d * 0.5), Vector3(w, 60, 1), 0.0)


func _caixa(b: StaticBody3D, at: Vector3, size: Vector3, yaw: float) -> void:
	var s := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = size
	s.shape = forma
	s.transform = Transform3D(Basis(Vector3.UP, yaw), at)
	b.add_child(s)


func _noite() -> void:
	material.set_shader_parameter(&"noite", 1.0 if Climate.is_night() else 0.0)


func _qualidade() -> void:
	var perto := 170.0 if Quality.preset == "low" else 230.0
	for m in _miudos:
		m.visibility_range_end = perto
