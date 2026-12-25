class_name SandboxActionPad
extends Control
## Botões da ferramenta na lateral direita, acima dos controles de ação do HUD.
## Principal e secundário são as ações do InputMap; os demais vêm da ferramenta.

const PRIMARY := 112.0
const SMALL := 72.0
const GAP := 8.0
## Cantos superiores direitos, medidos da borda direita e do topo.
const EXTRA_AT := [Vector2(16, 88), Vector2(96, 88), Vector2(176, 88), Vector2(216, 208), Vector2(256, 88)]

var mode: SandboxMode

var _primary: SandboxButton
var _secondary: SandboxButton
var _extras: Array[SandboxButton] = []
var _held: Array[String] = []     # ação extra que cada botão está segurando


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_primary = _make(Vector2(16, 168), PRIMARY, SandboxButton.Look.PRIMARY)
	_primary.action = "tool_primary"
	_secondary = _make(Vector2(16 + PRIMARY + GAP, 208), SMALL, SandboxButton.Look.SLOT)
	_secondary.action = "tool_secondary"
	for i in 5:
		var b := _make(EXTRA_AT[i], SMALL, SandboxButton.Look.SLOT)
		b.button_down.connect(_extra.bind(i, true))
		b.button_up.connect(_extra.bind(i, false))
		_extras.append(b)
		_held.append("")
	mode.tool_changed.connect(_bind_tool)
	_bind_tool(mode.tool)


func _make(at: Vector2, side: float, kind: SandboxButton.Look) -> SandboxButton:
	var b := SandboxButton.create("", "", Vector2.ONE * side, kind)
	b.steers_camera = true
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -at.x - side
	b.offset_right = -at.x
	b.offset_top = at.y
	b.offset_bottom = at.y + side
	add_child(b)
	return b


func _bind_tool(tool: SandboxTool) -> void:
	for t: SandboxTool in mode.tools.values():
		if t.changed.is_connected(_refresh):
			t.changed.disconnect(_refresh)
	tool.changed.connect(_refresh)
	_refresh()


## O rótulo depende da mira (Congelar/Descongelar): confere sempre, mas só
## redesenha quando muda.
func _process(_delta: float) -> void:
	_primary.set_state(mode.tool.primary_label(), mode.tool.icon)
	var second := mode.tool.secondary_label()
	_secondary.visible = not second.is_empty()
	_secondary.set_state(second, _secondary_icon())


func _secondary_icon() -> String:
	var tool := mode.tool
	if tool is ToolGun:
		return "freeze" if mode.gun.is_holding() else "near"
	if tool is ToolLink:
		return "close" if tool.secondary_label() == "Cancelar" else "unlink"
	return {"select": "close", "scale": "near", "impulse": "up", "paint": "reverse", "rotate": "undo"}.get(tool.id, "rotate")


func _refresh() -> void:
	var list := mode.tool.actions()
	for i in _extras.size():
		var b := _extras[i]
		b.visible = i < list.size()
		if not b.visible:
			continue
		b.set_state(list[i].label, list[i].icon, list[i].get("on", false))
		b.set_meta("id", list[i].id)


func _extra(i: int, down: bool) -> void:
	# A ação é a do instante do toque: o botão pode mudar de papel sob o dedo.
	if down:
		_held[i] = _extras[i].get_meta("id", "")
		mode.tool.action(_held[i], true)
		Sfx.ui()
	elif not _held[i].is_empty():
		mode.tool.action(_held[i], false)
		_held[i] = ""
