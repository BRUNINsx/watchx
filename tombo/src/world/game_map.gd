class_name GameMap
extends Node3D
## Base de todo mapa. Pontos de partida são Marker3D em grupos "spawn_<tipo>".
## Prepara sol, distância dos detalhes, e devolve quem sair do mapa.

const CHECK_EVERY := 0.4
const SHADOWS_PER_STEP := 12
## Até onde a miudeza aparece, por preset de qualidade.
const DETAIL_RANGE := {"low": 45.0, "medium": 62.0, "high": 90.0, "ultra": 120.0}

@export var map_id := ""
## Tudo que passar daqui (ou cair abaixo) volta para o ponto de partida.
@export var bounds := AABB(Vector3(-156, -7, -156), Vector3(312, 140, 322))

## Para onde volta quem sai do mapa. A fase troca pelo ponto dela.
var home_player := &"player"
var home_vehicle := &"vehicle"

var _clock := 0.0
var _sun: DirectionalLight3D
var _env: Environment
var _shadow_turn := 0
var _shadow_eye := Vector3.INF
var _details: Array[MeshInstance3D] = []


func _ready() -> void:
	_sun = get_node_or_null("Sun")
	var world_env := get_node_or_null("Env") as WorldEnvironment
	_env = world_env.environment if world_env else null
	_setup_meshes()
	_apply_quality()
	Quality.changed.connect(_apply_quality)


func _apply_quality() -> void:
	if _sun:
		Quality.setup_sun(_sun, _env)
	for mi in _details:
		mi.visibility_range_end = DETAIL_RANGE.get(Quality.preset, 62.0)


## No .glb: "_det" é miudeza (some de longe, sem sombra); "horizonte" só enfeita.
func _setup_meshes() -> void:
	for node: Node in find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.name.ends_with("_det"):
			_details.append(mi)
			mi.visibility_range_end_margin = 6.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif String(mi.name).begins_with("horizonte"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Ponto de partida do tipo pedido: "player", "vehicle", ou o nome usado pela
## fase ("ramp_start"...). `index` escolhe entre vários.
func get_spawn(kind: StringName, index := 0) -> Transform3D:
	var found: Array[Marker3D] = get_markers(StringName("spawn_" + kind))
	if found.is_empty():
		push_warning("GameMap %s: sem spawn '%s'" % [map_id, kind])
		return Transform3D(Basis(), Vector3(0, 1, 0))
	return found[clampi(index, 0, found.size() - 1)].global_transform


func get_markers(group: StringName) -> Array[Marker3D]:
	var out: Array[Marker3D] = []
	for node: Node in get_tree().get_nodes_in_group(group):
		if node is Marker3D and is_ancestor_of(node):
			out.append(node)
	out.sort_custom(func(a: Marker3D, b: Marker3D) -> bool: return a.name.naturalnocasecmp_to(b.name) < 0)
	return out


## Devolve o mapa ao estado inicial (objetos quebrados voltam).
func reset() -> void:
	DebrisPool.of(self).clear()
	for child: Node in get_children():
		if child.has_method("restore"):
			child.call("restore")


## Um punhado de objetos por passo: a volta completa leva uns 0,3 s.
func _tune_shadows() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	# Câmera pulou (reinício, troca de alvo): acerta todos de uma vez.
	var jumped := eye.distance_squared_to(_shadow_eye) > 36.0
	_shadow_eye = eye
	for i in (Prop.live.size() if jumped else mini(SHADOWS_PER_STEP, Prop.live.size())):
		_shadow_turn = (_shadow_turn + 1) % Prop.live.size()
		Prop.live[_shadow_turn].update_shadow(eye)


func _physics_process(delta: float) -> void:
	_tune_shadows()
	_clock += delta
	if _clock < CHECK_EVERY:
		return
	_clock = 0.0
	for node: Node in get_tree().get_nodes_in_group(&"vehicles"):
		var v := node as Vehicle
		if v and not bounds.has_point(v.global_position):
			v.teleport(get_spawn(home_vehicle))
	for node: Node in get_tree().get_nodes_in_group(&"actors"):
		var a := node as Actor
		if a and a.mode != Actor.Mode.SEATED and not bounds.has_point(a.focus_point()):
			a.teleport(get_spawn(home_player))
	for p: Prop in Prop.awake.values():
		if not bounds.has_point(p.global_position):
			_return_prop(p)


## Objeto do mapa volta ao lugar; o que o jogador criou só para de cair.
func _return_prop(p: Prop) -> void:
	if p.keep_on_break:
		p.restore()
	else:
		p.teleport(Transform3D(Basis(), get_spawn(home_player).origin + Vector3(0, 2, -3)))
