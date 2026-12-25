extends Objective
## Quebrar ou derrubar objetos do grupo `alvo_<nome>`.
## {group, action: "break" | "knock", count: 0 = todos}

const CHECK_EVERY := 0.15
const KNOCK_TILT := 0.72      ## cosseno: ~44° fora do eixo original
const KNOCK_MOVE := 1.6

var _targets: Array[Dictionary] = []   # {node, up, pos, hit}
var _total := 0
var _count := 0
var _wait := 0.05


func step(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = CHECK_EVERY
	# A lista só fecha depois do mapa se refazer (reinício recria os objetos).
	if _targets.is_empty():
		_collect()
	for t: Dictionary in _targets:
		if not t.hit and _is_down(t):
			t.hit = true
			_count += 1
	if _total > 0:
		report(_count, _goal())


func text() -> String:
	return "%s  %d/%d" % [super(), mini(_count, _goal()), _goal()] if _total > 0 else super()


func _goal() -> int:
	var wanted := int(def.get("count", 0))
	return _total if wanted <= 0 else mini(wanted, _total)


func _collect() -> void:
	for node: Node in runner.get_tree().get_nodes_in_group(String(def.group)):
		if node is Node3D and not node.is_queued_for_deletion():
			var n := node as Node3D
			_targets.append({"node": n, "up": n.global_basis.y.normalized(), "pos": n.global_position, "hit": false})
	_total = _targets.size()
	if _total == 0:
		push_warning("Fase %s: grupo '%s' vazio no mapa" % [runner.level_id, def.group])
		_wait = 1.0


func _is_down(t: Dictionary) -> bool:
	# Objeto quebrado sai da cena: sumiu, contou.
	if not is_instance_valid(t.node) or (t.node as Node).is_queued_for_deletion() or not (t.node as Node).is_inside_tree():
		return true
	var node: Node3D = t.node
	if node is Prop and (node as Prop).health <= 0.0:
		return true
	if String(def.get("action", "break")) == "break":
		return false
	return node.global_basis.y.normalized().dot(t.up) < KNOCK_TILT or node.global_position.distance_to(t.pos) > KNOCK_MOVE
