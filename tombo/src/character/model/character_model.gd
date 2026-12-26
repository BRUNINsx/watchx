class_name CharacterModel
extends Node3D
## Visual do voluntário: veste peças de `data/cosmetics.json` sobre o esqueleto,
## troca cores por instância (um material só) e anima rosto, piscadas e olhar.
## A frente é -Z deste nó. Animação e ragdoll mexem em `skeleton()`.

const SCENE := "res://assets/characters/voluntario.tscn"
const PARTS := "res://assets/characters/voluntario.glb"          # superfície com o nome do material
const MATERIALS := "res://assets/characters/mat/%s.tres"
const EXTRAS := "res://assets/characters/acessorios.glb"         # peças antigas, com atlas próprio
const EXTRAS_MATERIAL := "res://assets/characters/voluntario.tres"
const DEFAULT_LOOK := {
	"skin": "#b9774a", "hair": "cabelo_curto", "hair_color": "#3a2116", "hat": "sem_chapeu", "face": "sem_rosto",
	"top": "colete", "top_color": "#ffb31a", "bottom": "calca", "bottom_color": "#3b5486",
	"shoes": "tenis", "shoes_color": "#e5402f", "height": 1.0, "build": 1.0,
}
const SKINS: Array[String] = ["#f3c7a3", "#e5ab80", "#d2935f", "#b9774a", "#96592f", "#784423", "#573019", "#3f2413"]
const HAIR_COLORS: Array[String] = ["#14100e", "#3a2116", "#6b3e20", "#a8662c", "#d9a441", "#b23a1e", "#8f8f96", "#2f6fd6", "#e0559a", "#3fa35a"]
const CLOTH_COLORS: Array[String] = ["#ffb31a", "#e5402f", "#1f9e8f", "#2f6fd6", "#7a4fd0", "#f4f1e8", "#23262e", "#4fa84a", "#f27d2c", "#e0559a"]
const PANTS_COLORS: Array[String] = ["#3b5486", "#23262e", "#8a7350", "#5d6470", "#2f5d4a", "#7c3b36"]
const SHOE_COLORS: Array[String] = ["#e5402f", "#23262e", "#f4f1e8", "#2f6fd6", "#ffb31a", "#7a4a26"]

## Rosto por expressão: peso de cada morfo do nó Rosto.
const FACES := {
	"neutro": {},
	"feliz": {"boca_feliz": 1.0, "sobr_alta": 0.35, "sorriso": 0.6},
	"susto": {"boca_susto": 1.0, "sobr_alta": 1.0, "arregalado": 1.0},
	"dor": {"boca_dor": 1.0, "sobr_brava": 1.0, "piscar": 1.0},
	"tonto": {"boca_tonto": 1.0, "sobr_torta": 1.0, "semi": 0.7},
	"riso": {"boca_riso": 1.0, "sobr_alta": 0.7, "sorriso": 1.0},
	"confiante": {"boca_confiante": 1.0, "sobr_torta": 0.9, "semi": 0.3},
	"surpreso": {"boca_surpreso": 1.0, "sobr_alta": 0.9, "arregalado": 0.6},
	"triste": {"boca_triste": 1.0, "sobr_triste": 1.0, "semi": 0.35},
	"bravo": {"boca_bravo": 1.0, "sobr_brava": 1.0, "semi": 0.25},
}
const LIDS: Array[String] = ["piscar", "semi", "arregalado", "sorriso"]
const BLINK_TIME := 0.16

## Pisca e mexe o olhar sozinho. Desligar para figurantes distantes.
@export var alive := true:
	set(v):
		alive = v
		set_process(v)

var look := {}
var expression := "neutro"

static var _parts := {}      # nome da malha -> Mesh
static var _skin: Skin

var _base_expression := "neutro"
var _expression_left := 0.0
var _blink_in := 1.5
var _blink_t := -1.0
var _gaze_in := 1.0
var _shape_index := {}
var _uv_sel := Vector4.ZERO
var _shadow: MeshInstance3D

@onready var _rig: Node3D = $Rig
@onready var _skeleton: Skeleton3D = $Rig/Skeleton3D
@onready var _face: MeshInstance3D = $Rig/Skeleton3D/Rosto


static func create(with_look := {}) -> CharacterModel:
	var m: CharacterModel = (load(SCENE) as PackedScene).instantiate()
	m.look = with_look
	return m


func _ready() -> void:
	_load_parts()
	_set_part("Rosto", "rosto")
	for i in _face.get_blend_shape_count():
		_shape_index[String((_face.mesh as ArrayMesh).get_blend_shape_name(i))] = i
	apply_look(look)
	set_expression("neutro")
	set_process(alive)


func skeleton() -> Skeleton3D:
	return _skeleton if _skeleton else $Rig/Skeleton3D


## Escala uniforme do corpo (altura). O ragdoll multiplica formas e juntas por ela.
func body_scale() -> float:
	return clampf(float(look.get("height", 1.0)), 0.9, 1.1)


## Veste e pinta. Chave ausente ou id desconhecido cai no padrão.
func apply_look(new_look: Dictionary) -> void:
	look = DEFAULT_LOOK.duplicate()
	look.merge(new_look, true)
	if not is_node_ready():
		return
	var defs := {}
	for slot: String in ["hair", "hat", "face", "top", "bottom", "shoes"]:
		var def := Catalog.get_def("cosmetics", String(look[slot]))
		if def.get("slot", "") != slot:
			look[slot] = DEFAULT_LOOK[slot]
			def = Catalog.get_def("cosmetics", String(look[slot]))
		defs[slot] = def
	var hat_mesh := String(defs.hat.mesh)
	var hair_mesh := String(defs.hair.mesh)
	if hat_mesh and hair_mesh:
		hair_mesh += "_chapeu"   # versão achatada que cabe dentro do chapéu
	_set_part("Hair", hair_mesh)
	_set_part("Hat", hat_mesh)
	_set_part("Face", defs.face.mesh)
	_set_part("Top", defs.top.mesh)
	_set_part("Bottom", defs.bottom.mesh)
	_set_part("Shoes", defs.shoes.mesh)
	_set_part("Bracos", defs.top.get("arms", ""))
	_set_part("Pernas", defs.bottom.get("legs", ""))

	var skin := _color("skin")
	var hair := _color("hair_color")
	_paint("Rosto", skin, hair, 0.52, 1.0)
	_paint("Bracos", skin, skin, 0.55, 1.0)
	_paint("Pernas", skin, skin, 0.55, 1.0)
	_paint("Hair", hair, hair, 0.5)
	_paint("Top", _color("top_color"), Color.WHITE, 0.85)
	_paint("Bottom", _color("bottom_color"), Color.WHITE, 0.9)
	_paint("Shoes", _color("shoes_color"), skin, 0.7, 2.0)   # chinelo mostra o pé
	for slot: String in ["hat", "face"]:
		var def: Dictionary = defs[slot]
		var c := Color.from_string(String(look.get(slot + "_color", def.get("color", ""))), Color.WHITE)
		_paint(slot.capitalize(), c, Color.from_string(String(def.get("color2", "")), c), float(def.get("roughness", 0.8)))
	_rig.scale = Vector3.ONE * body_scale()
	_dress_shadow()


## A sombra vem de um corpo só; as peças vestidas não projetam.
func _dress_shadow() -> void:
	var worn: Array[Mesh] = []
	for node: Node in _skeleton.get_children():
		var mi := node as MeshInstance3D
		if mi == null or mi == _shadow:
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh and _parts.has("sombra_" + String(mi.get_meta(&"part", ""))):   # rosto e óculos não têm
			worn.append(_parts["sombra_" + String(mi.get_meta(&"part"))])
	if _shadow == null:
		_shadow = MeshInstance3D.new()
		_shadow.name = "Sombra"
		_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_shadow.skin = _skin
		_skeleton.add_child(_shadow)
		_shadow.skeleton = NodePath("..")
	_shadow.mesh = ShadowBody.mesh_for(worn)


## Aparência variada para figurantes, sempre com peças que combinam entre si.
func random_look(rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var out := {}
	for slot: String in ["hair", "hat", "face", "top", "bottom", "shoes"]:
		var ids: Array[String] = []
		for def: Dictionary in Catalog.all("cosmetics"):
			if def.slot == slot:
				ids.append(def.id)
		out[slot] = ids[rng.randi() % ids.size()]
	# Chapéu e óculos em parte da multidão, não em todos.
	if rng.randf() < 0.6:
		out.hat = "sem_chapeu"
	if rng.randf() < 0.65:
		out.face = "sem_rosto"
	out.skin = SKINS[rng.randi() % SKINS.size()]
	# Cor natural na maioria; fantasia de vez em quando.
	out.hair_color = HAIR_COLORS[rng.randi() % (HAIR_COLORS.size() if rng.randf() < 0.2 else 7)]
	out.top_color = CLOTH_COLORS[rng.randi() % CLOTH_COLORS.size()]
	out.bottom_color = PANTS_COLORS[rng.randi() % PANTS_COLORS.size()]
	out.shoes_color = SHOE_COLORS[rng.randi() % SHOE_COLORS.size()]
	out.height = snappedf(rng.randf_range(0.93, 1.07), 0.01)
	out.build = snappedf(rng.randf_range(0.92, 1.12), 0.01)
	return out


# --- Rosto --------------------------------------------------------------------

## neutro, feliz, susto, dor, tonto (e riso, confiante, surpreso, triste, bravo).
## Com `seconds` > 0 a expressão é passageira e volta para a anterior.
func set_expression(id: String, seconds := 0.0) -> void:
	if not FACES.has(id):
		push_warning("CharacterModel: expressão desconhecida '%s'" % id)
		return
	if seconds <= 0.0:
		_base_expression = id
	_expression_left = seconds
	expression = id
	_apply_face(0.0)


func _process(delta: float) -> void:
	if _expression_left > 0.0:
		_expression_left -= delta
		if _expression_left <= 0.0:
			set_expression(_base_expression)
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink_in = randf_range(2.0, 5.5)
		_blink_t = 0.0
	if _blink_t >= 0.0:
		_blink_t += delta / BLINK_TIME
		_apply_face(sin(minf(_blink_t, 1.0) * PI))
		if _blink_t >= 1.0:
			_blink_t = -1.0
	_gaze_in -= delta
	if _gaze_in <= 0.0:
		_gaze_in = randf_range(0.8, 3.0)
		_look_at_cell(Vector2(randf_range(-1, 1), randf_range(-0.5, 0.5)) if randf() < 0.55 else Vector2.ZERO)


func _apply_face(blink: float) -> void:
	var f: Dictionary = FACES[expression]
	if f.get("piscar", 0.0) > 0.0:
		blink = 1.0
	for shape: String in _shape_index:
		var w := float(f.get(shape, 0.0))
		if shape == "piscar":
			w = blink
		elif shape in LIDS:
			w *= 1.0 - blink
		_face.set_blend_shape_value(_shape_index[shape], w)
	_look_at_cell(Vector2.ZERO)


## Olhar em -1..1: desliza a íris no globo do olho.
func _look_at_cell(gaze: Vector2) -> void:
	if expression == "tonto":
		gaze = Vector2(0.9, -0.7)   # olho perdido
	_uv_sel.z = -gaze.x * 0.012
	_uv_sel.w = gaze.y * 0.009
	_face.set_instance_shader_parameter("uv_sel", _uv_sel)


# --- Peças ---------------------------------------------------------------------

static func _load_parts() -> void:
	if not _parts.is_empty():
		return
	for path: String in [PARTS, EXTRAS]:
		var scene: Node = (load(path) as PackedScene).instantiate()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			if not mi.name.begins_with("sombra_"):
				if path == EXTRAS:
					mi.mesh.surface_set_material(0, load(EXTRAS_MATERIAL))   # a superfície 1, se houver, é a lente
				else:
					for i in mi.mesh.get_surface_count():
						mi.mesh.surface_set_material(i, load(MATERIALS % mi.mesh.surface_get_material(i).resource_name))
			_parts[String(mi.name)] = mi.mesh
			if _skin == null:
				_skin = mi.skin
		scene.free()


func _set_part(node: String, mesh_name: String) -> void:
	var mi: MeshInstance3D = _skeleton.get_node(node)
	mi.mesh = _parts.get(mesh_name)
	mi.set_meta(&"part", mesh_name)
	mi.skin = _skin
	mi.visible = mi.mesh != null
	if mi.mesh == null and mesh_name != "":
		push_error("CharacterModel: malha '%s' não existe em %s" % [mesh_name, PARTS])


## `skin`: 1 = a tinta A é pele, 2 = a tinta B é pele (sombra quente no shader).
func _paint(node: String, a: Color, b: Color, roughness: float, skin := 0.0) -> void:
	var mi: MeshInstance3D = _skeleton.get_node(node)
	mi.set_instance_shader_parameter("tint_a", a)
	mi.set_instance_shader_parameter("tint_b", b)
	# `build` engorda pela normal no shader: os ossos (e o ragdoll) não mudam.
	var fat := (clampf(float(look.build), 0.9, 1.15) - 1.0) * 0.11
	mi.set_instance_shader_parameter("corpo", Vector3(fat, roughness, skin))


func _color(key: String) -> Color:
	return Color.from_string(String(look[key]), Color.from_string(DEFAULT_LOOK[key], Color.WHITE))
