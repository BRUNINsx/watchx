class_name SandboxHighlight
extends RefCounted
## Realce do que está na mira, selecionado ou preso no feixe. Um material por
## papel, aplicado como camada por cima (material_overlay).

enum Role { HOVER, SELECTED, HELD, ANCHOR }

const SHADER := preload("res://src/sandbox/fx/outline.gdshader")

var _materials: Dictionary = {}
var _hover: Node3D
var _marked: Dictionary = {}   # nó -> Role


func _init() -> void:
	_materials[Role.HOVER] = _make(UiKit.PAPER, 0.05, 0.0)
	_materials[Role.SELECTED] = _make(UiKit.CYAN, 0.16, 0.0)
	_materials[Role.HELD] = _make(UiKit.CYAN, 0.22, 1.0)
	_materials[Role.ANCHOR] = _make(UiKit.YELLOW, 0.2, 1.0)


func set_hover(e: Node3D) -> void:
	if e == _hover:
		return
	var old := _hover
	_hover = e
	_refresh(old)
	_refresh(e)


## `marks`: nó -> Role. Substitui o conjunto inteiro.
func set_marks(marks: Dictionary) -> void:
	var old := _marked
	_marked = marks
	for e: Variant in old:
		if not marks.has(e):
			_refresh(e)
	for e: Variant in marks:
		if old.get(e, -1) != marks[e]:
			_refresh(e)


func clear() -> void:
	set_hover(null)
	set_marks({})


func _refresh(e: Variant) -> void:
	if not is_instance_valid(e):
		return
	var mat: Material = null
	if _marked.has(e):
		mat = _materials[_marked[e]]
	elif e == _hover:
		mat = _materials[Role.HOVER]
	for n: Node in (e as Node3D).find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_overlay = mat


func _make(color: Color, fill: float, pulse: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("fill", fill)
	m.set_shader_parameter("pulse", pulse)
	return m
