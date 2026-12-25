class_name SandboxPoses
extends SandboxDrawer
## Poses, danças e gestos do personagem selecionado. Fica aberta para
## experimentar; congelar depois guarda a pose na cena.

const KINDS := {"pose": "Poses", "danca": "Danças", "gesto": "Gestos", "reacao": "Reações"}

var actor: Actor


func _init() -> void:
	title = "Poses e danças"


func _build() -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	body.add_child(top)
	var stop := make_button("stop", "Parar", Vector2(0, 64), SandboxButton.Look.CHIP)
	stop.pressed.connect(_play.bind(""))
	var freeze := make_button("freeze", "Congelar assim", Vector2(0, 64), SandboxButton.Look.CHIP)
	freeze.pressed.connect(func() -> void:
		if is_instance_valid(actor):
			(mode.tools["freeze"] as ToolFreeze).flip([actor] as Array[Node3D]))
	for b: SandboxButton in [stop, freeze]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(b)
	var scroll := make_scroll()
	body.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	scroll.add_child(column)
	var emotes := Catalog.all("emotes")
	if emotes.is_empty():
		column.add_child(UiKit.label("Nenhuma pose instalada", 20, UiKit.MUTED))
	for kind: String in KINDS:
		var some := emotes.filter(func(e: Dictionary) -> bool: return e.get("kind", "") == kind)
		if some.is_empty():
			continue
		column.add_child(heading(KINDS[kind]))
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 8)
		column.add_child(grid)
		for e: Dictionary in some:
			var b := make_button("", e.get("name", e.id), Vector2(190, 64), SandboxButton.Look.CHIP)
			b.pressed.connect(_play.bind(String(e.id)))
			grid.add_child(b)


func _play(id: String) -> void:
	if is_instance_valid(actor):
		mode.commands.emote(actor, id)
