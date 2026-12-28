class_name WorldMap
extends Node3D
## Cenário da sessão: carrega o mapa gerado em art/world, dá colisão com o tipo de
## piso e liga o que muda sozinho (semáforos, noite, vegetação).

const DIR := "res://assets/world/"
const SHADER := preload("res://src/world/cenario.gdshader")
const CAMADA := 1 << 9               ## Camada visual do cenário: as luzes de poste pulam ela.
## Distância em que cada tipo de bloco some (m). 0 = nunca.
const ALCANCE := {"miudo": 230.0}
const SEM_SOMBRA := ["chao", "fundo"]

var net: RoadNet
var map_id := ""
var data := {}                       ## <id>_cena.json
var material := ShaderMaterial.new()


func setup(session: Session) -> void:
	build(session.config.map, session.net, session.start_transform().origin)


## `foco` = onde o jogador começa: as regiões em volta já nascem carregadas.
func build(id: String, malha: RoadNet, foco := Vector3.ZERO) -> void:
	map_id = id
	net = malha
	WeatherGlobals.ensure()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + id + "_cena.json"))
	data = parsed if parsed is Dictionary else {}
	_material()
	vestir((load(DIR + id + ".glb") as PackedScene).instantiate() as Node3D)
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
	var regioes := MapRegions.new()
	regioes.name = "Regioes"
	add_child(regioes)
	regioes.setup(self, data.get("regioes", []), foco)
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


## Põe na cena um pedaço do mapa com material, sombra, alcance e tipo de piso.
func vestir(cena: Node3D, dono: Node = self) -> void:
	for n: Node in cena.find_children("*", "", true, false):
		var tipo := String(n.name).get_slice("_", 0)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			mi.material_override = material
			mi.layers = CAMADA
			if tipo in SEM_SOMBRA:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if ALCANCE.has(tipo):
				mi.add_to_group(&"mapa_miudo")
				mi.visibility_range_end = _alcance()
				mi.visibility_range_end_margin = 15.0
		elif n is StaticBody3D:
			_solido(n as StaticBody3D, StringName(tipo))
	dono.add_child(cena)


func _alcance() -> float:
	return 170.0 if Quality.preset == "low" else float(ALCANCE.miudo)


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
	for n: Node in get_tree().get_nodes_in_group(&"mapa_miudo"):
		(n as MeshInstance3D).visibility_range_end = _alcance()
