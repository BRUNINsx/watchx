class_name UiCases
extends RefCounted
## Base dos casos de interface. Ficam fora do script principal porque o Godot
## compila o `--script` antes de os autoloads existirem.

var tree: TestBase
var root: Window


## Roda os `t_*` desta classe. `only` vem de `--only=`.
func run(host: TestBase) -> bool:
	tree = host
	root = host.root
	await frames(1)
	root.size = Vector2i(1280, 720)
	await frames(2)
	var only := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--case="):
			only = arg.trim_prefix("--case=")
	for m: Dictionary in get_method_list():
		var n: String = m.name
		if n.begins_with("t_") and (only.is_empty() or n == only):
			print(n)
			var ok: Variant = await call(n)
			if ok != true:
				check(false, "%s não terminou (erro em execução?)" % n)
	return true


func check(cond: bool, label: String) -> void:
	tree.check(cond, label)


func near(actual: float, expected: float, tol: float, label: String) -> void:
	tree.near(actual, expected, tol, label)


func frames(count: int) -> void:
	for i in count:
		await tree.process_frame


# --- Dedos --------------------------------------------------------------------

func touch(index: int, at: Vector2, down: bool, canceled := false) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = down
	e.canceled = canceled
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await tree.process_frame


func drag(index: int, from: Vector2, to: Vector2) -> void:
	send_drag(index, from, to)
	await tree.process_frame


func send_drag(index: int, from: Vector2, to: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = to
	e.relative = to - from
	e.screen_relative = e.relative
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func tap(c: Control, index := 0) -> void:
	var at := c.get_global_rect().get_center()
	await touch(index, at, true)
	await touch(index, at, false)


func press_action(action: String) -> void:
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await tree.process_frame


# --- Árvore -------------------------------------------------------------------

static func all_of(node: Node, type: Variant, out: Array[Node] = []) -> Array[Node]:
	if is_instance_of(node, type):
		out.append(node)
	for c: Node in node.get_children():
		all_of(c, type, out)
	return out


## Botões que o jogador vê e pode apertar mas que não fazem nada.
static func dead_buttons(node: Node) -> Array[String]:
	var out: Array[String] = []
	for b: BaseButton in all_of(node, BaseButton):
		if b.is_visible_in_tree() and not b.disabled and not _is_wired(b):
			out.append("%s '%s'" % [b.get_path(), b.get("text")])
	return out


static func _is_wired(b: BaseButton) -> bool:
	for s: String in ["pressed", "toggled", "button_down"]:
		for c: Dictionary in b.get_signal_connection_list(s):
			# Som e animação de toque do UiKit não contam como ação.
			var method := String((c.callable as Callable).get_method())
			if method != "tap_sound" and not method.begins_with("_press_"):
				return true
	return false


static func find_button(node: Node, text: String) -> Button:
	for b: Button in all_of(node, Button):
		if b.is_visible_in_tree() and b.text == text:
			return b
	return null
