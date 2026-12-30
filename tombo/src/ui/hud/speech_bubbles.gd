class_name SpeechBubbles
extends Control
## Balões de fala presos à cabeça de quem fala. Liga e desliga em
## Configurações > Jogo.

const POOL := 6
const FAR := 30.0
const POP := 0.14

var _items: Array[Dictionary] = []   # {box, who, left, age}


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in POOL:
		var box := Bubble.new()
		add_child(box)
		_items.append({"box": box, "who": null, "left": 0.0, "age": 0.0})
	set_process(false)


func _ready() -> void:
	Events.said.connect(_on_said)


func _on_said(who: Node3D, text: String, seconds: float) -> void:
	if not Settings.get_value("game/speech"):
		return
	# Quem já tem balão troca o texto; senão, usa o que está mais perto de sumir.
	var slot := _items[0]
	for it: Dictionary in _items:
		if it.left > 0.0 and is_instance_valid(it.who) and it.who == who:
			slot = it
			break
		if it.left < slot.left:
			slot = it
	slot.who = who
	slot.left = seconds
	slot.age = 0.0
	(slot.box as Bubble).say(text)
	set_process(true)


## Texto do balão de `who`, ou "" (testes e acessibilidade).
func text_of(who: Node3D) -> String:
	for it: Dictionary in _items:
		if it.left > 0.0 and is_instance_valid(it.who) and it.who == who:
			return (it.box as Bubble).label.text
	return ""


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var any := false
	var taken: Array[Rect2] = []
	for it: Dictionary in _items:
		var box: Bubble = it.box
		it.left -= delta
		it.age += delta
		if it.left <= 0.0 or cam == null or not is_instance_valid(it.who) or not (it.who as Node3D).is_inside_tree():
			box.visible = false
			it.left = minf(it.left, 0.0)
			continue
		any = true
		var head := _head_of(it.who)
		var d := cam.global_position.distance_to(head)
		box.visible = d < FAR and not cam.is_position_behind(head)
		if not box.visible:
			continue
		var s := clampf(9.0 / maxf(d, 1.0), 0.62, 1.0)
		box.scale = Vector2.ONE * s * (0.6 + 0.4 * smoothstep(0.0, POP, it.age))
		box.modulate.a = clampf(it.left / 0.25, 0.0, 1.0)
		var full := box.size * s
		var at := cam.unproject_position(head) - Vector2(full.x * 0.5, full.y + 16.0 * s)
		at.x = clampf(at.x, 6.0, maxf(size.x - full.x - 6.0, 6.0))
		at.y = clampf(at.y, 6.0, maxf(size.y - full.y - 6.0, 6.0))
		# Dois falando lado a lado: o segundo sobe.
		for r: Rect2 in taken:
			if r.intersects(Rect2(at, full)):
				at.y = r.position.y - full.y - 6.0
		taken.append(Rect2(at, full))
		box.position = at
	set_process(any)


func _head_of(who: Node3D) -> Vector3:
	if who is Actor:
		var a := who as Actor
		if a.mode == Actor.Mode.RAGDOLL and a.ragdoll.by_name.has("Head"):
			return (a.ragdoll.by_name["Head"] as Node3D).get_global_transform_interpolated().origin + Vector3.UP * 0.32
		if a.vehicle:
			return a.vehicle.get_global_transform_interpolated().origin + Vector3.UP * 1.9
		return a.get_global_transform_interpolated().origin + Vector3.UP * (a.capsule_height() + 0.28)
	return who.global_position + Vector3.UP * 2.0


## Papel com rabicho, no estilo da ficha de ensaio.
class Bubble extends PanelContainer:
	const WIDTH := 250.0

	var label := Label.new()

	func _init() -> void:
		visible = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var paper := StyleBoxFlat.new()
		paper.bg_color = UiKit.PAPER
		paper.set_corner_radius_all(12)
		paper.set_content_margin_all(8)
		paper.content_margin_left = 14
		paper.content_margin_right = 14
		add_theme_stylebox_override("panel", paper)
		label.add_theme_font_size_override("font_size", 20)
		label.add_theme_color_override("font_color", UiKit.INK)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(label)

	func say(text: String) -> void:
		label.text = text
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.custom_minimum_size.x = 0.0
		if label.get_minimum_size().x > WIDTH:
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.custom_minimum_size.x = WIDTH
		reset_size()
		queue_redraw()

	func _draw() -> void:
		var x := size.x * 0.5
		draw_colored_polygon(PackedVector2Array([Vector2(x - 9, size.y - 1), Vector2(x + 9, size.y - 1), Vector2(x, size.y + 12)]), UiKit.PAPER)
