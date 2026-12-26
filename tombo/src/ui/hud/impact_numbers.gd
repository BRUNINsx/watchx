class_name ImpactNumbers
extends Control
## Força das batidas no lugar em que aconteceram, em km/h de impacto. Só para o
## jogador e o que ele dirige; liga e desliga em Configurações > Jogo.

const POOL := 10
const LIFE := 0.95
const MIN_SPEED := 4.0
const SAME_SPOT := 0.18

var game: Gameplay
var _items: Array[Dictionary] = []   # {label, pos, left}
var _last := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in POOL:
		var l := UiKit.label("", 30, UiKit.PAPER, true)
		HudInfo.outline(l, 8)
		l.visible = false
		add_child(l)
		_items.append({"label": l, "pos": Vector3.ZERO, "left": 0.0})
	set_process(false)


func _ready() -> void:
	Events.impact.connect(_on_impact)


func _on_impact(info: Impact) -> void:
	if game == null or info.speed < MIN_SPEED or not Settings.get_value("game/show_damage_numbers"):
		return
	if not _is_mine(info.source) and not _is_mine(info.other):
		return
	# Ragdoll batendo em sequência: um número por instante, não uma chuva.
	var now := Time.get_ticks_msec() * 0.001
	if now - _last < SAME_SPOT:
		return
	_last = now
	var slot := _items[0]
	for it: Dictionary in _items:
		if it.left < slot.left:
			slot = it
	var l: Label = slot.label
	l.text = "%d km/h" % roundi(info.speed * 3.6)
	l.add_theme_font_size_override("font_size", int(lerpf(24.0, 46.0, info.intensity)))
	l.add_theme_color_override("font_color", BodyDoll.color_for(info.intensity * 1.3))
	slot.pos = info.position
	slot.left = LIFE
	set_process(true)


## Sem tipo no parâmetro: o que bateu pode já ter sido apagado neste quadro.
func _is_mine(n: Variant) -> bool:
	return is_instance_valid(n) and (n == game.player or (n is Vehicle and n == game.control_target))


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var any := false
	for it: Dictionary in _items:
		if it.left <= 0.0:
			continue
		it.left -= delta
		any = true
		var l: Label = it.label
		l.visible = it.left > 0.0 and cam != null and not cam.is_position_behind(it.pos)
		if l.visible:
			var t: float = 1.0 - it.left / LIFE
			l.position = cam.unproject_position(it.pos) - l.size * 0.5 + Vector2(0, -60.0 * t)
			l.modulate.a = clampf(it.left / 0.3, 0.0, 1.0)
	set_process(any)
