class_name SandboxInspector
extends Control
## Barra do selecionado na base central: o que é, em que estado está e o que dá
## para fazer com esse tipo.

signal poses_requested(actor: Actor)

const BTN := Vector2(64, 66)
## O vão livre entre joystick e botões de ação não é centrado na tela.
const CENTER_SHIFT := -35.0

var mode: SandboxMode

var _panel := PanelContainer.new()
var _title: Label
var _row := HBoxContainer.new()
var _shown := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.add_theme_stylebox_override("panel", UiKit.panel_box(UiKit.INK, 0.82, 8))
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	_panel.add_child(column)
	_title = UiKit.label("", 18, UiKit.PAPER)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_row.add_theme_constant_override("separation", 4)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(_row)
	mode.selection.changed.connect(refresh)
	mode.touched.connect(refresh)
	mode.control_changed.connect(refresh)
	refresh()


func refresh() -> void:
	var list := mode.selection.items()
	visible = not list.is_empty() and mode.tools_active()
	if not visible:
		return
	var first := list[0]
	_title.text = SandboxReticle.describe(first) if list.size() == 1 else _summary(list)
	var specs := _specs(list)
	# Só refaz os botões quando o conjunto muda; senão atualiza no lugar.
	var signature := str(mode.world.uid_of(first)) + ",".join(specs.map(func(s: Array) -> String: return s[0] + s[1]))
	if signature != _shown:
		_shown = signature
		_rebuild(specs)
	else:
		for i in specs.size():
			(_row.get_child(i) as SandboxButton).set_state(specs[i][1], specs[i][0], specs[i][2])
	_panel.reset_size()
	var wide := _panel.get_combined_minimum_size()
	_panel.position = Vector2(CENTER_SHIFT - wide.x * 0.5, -wide.y - 10.0)


func _summary(list: Array[Node3D]) -> String:
	var kg := 0.0
	for e: Node3D in list:
		kg += SandboxItem.mass_of(e)
	return "%d selecionados  ·  %s" % [list.size(), ToolScale.mass_text(kg)]


## [ícone, rótulo, aceso, o que faz]
func _specs(list: Array[Node3D]) -> Array:
	var out: Array = []
	var first := list[0]
	if list.size() == 1 and first is Actor:
		var a := first as Actor
		if a != mode.game.player:
			out.append(["possess", "Assumir", false, mode.commands.possess.bind(a)])
			var brain := NpcBrain.of(a)
			var orders := brain.orders if brain else NpcBrain.Orders.OFF
			out.append(["mind", NpcBrain.ORDER_NAMES[orders], orders != NpcBrain.Orders.OFF, mode.commands.next_orders.bind(a)])
		out.append(["stand" if SandboxItem.is_ragdoll(a) else "ragdoll", "Levantar" if SandboxItem.is_ragdoll(a) else "Derrubar", false,
			mode.commands.toggle_ragdoll.bind(a)])
		out.append(["pose", "Poses", false, func() -> void: poses_requested.emit(a)])
		out.append(["seat", "Sair" if a.vehicle else "Sentar", a.vehicle != null, mode.commands.sit.bind(a)])
	elif list.size() == 1 and first is Vehicle:
		var v := first as Vehicle
		out.append(["drive", "Dirigir", false, mode.commands.drive.bind(v)])
		out.append(["wrench", "Consertar", false, mode.commands.repair.bind(v)])
		out.append(["flip", "Desvirar", false, mode.commands.flip.bind(v)])
	out.append(["freeze", "Congelar", list.any(SandboxItem.is_frozen), _flip.bind("freeze")])
	if list.size() > 1 or first is Prop:
		out.append(["physics", "Física", list.all(SandboxItem.has_physics), _flip.bind("physics")])
		out.append(["collision", "Colisão", list.all(SandboxItem.is_solid), _flip.bind("collision")])
	if list.any(func(e: Node3D) -> bool: return not mode.links.links_of(mode.world.uid_of(e)).is_empty()):
		out.append(["unlink", "Soltar", false, func() -> void: (mode.tools["weld"] as ToolLink).unlink(mode.selection.items())])
	out.append(["trash", "Excluir", false, func() -> void: ToolDelete.erase(mode, mode.selection.items())])
	out.append(["close", "Fechar", false, mode.selection.clear])
	return out


func _flip(tool_id: String) -> void:
	(mode.tools[tool_id] as ToolToggle).flip(mode.selection.items())


func _rebuild(specs: Array) -> void:
	for n: Node in _row.get_children():
		_row.remove_child(n)
		n.queue_free()
	for s: Array in specs:
		var b := SandboxButton.create(s[0], s[1], BTN)
		b.lit = s[2]
		b.pressed.connect(_run.bind(b))
		b.set_meta("run", s[3])
		_row.add_child(b)


func _run(b: SandboxButton) -> void:
	Sfx.ui()
	var run: Callable = b.get_meta("run")
	run.call()
	refresh()
