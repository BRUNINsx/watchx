class_name PartGears
extends TouchPart
## Alavanca: H com as mesmas canaletas da cabine, ou a linha P R N D. Tocar na
## posição ou arrastar até ela pede a marcha ao veículo.

var selector := false
var columns: Array = []
var current: Variant = 0
var _aim := Vector2(-1, -1)


func began(at: Vector2) -> void:
	moved(at)


func moved(at: Vector2) -> void:
	_aim = at
	queue_redraw()


func ended() -> void:
	var to: Variant = slot_at(_aim)
	_aim = Vector2(-1, -1)
	queue_redraw()
	var v := session.vehicle
	if to == null or to == current:
		return
	if selector:
		if not v.set_selector(to):
			Events.toast.emit("Pise no freio para mover a alavanca.")
	else:
		shift(session, to)


## Com a ajuda ligada, quem pisa na embreagem é o jogo.
static func shift(s: Session, to: int) -> void:
	if s.driver.clutch_help:
		s.driver._shift_to = to
		s.driver._shift_t = PlayerDriver.CLUTCH_HELP_SHIFT
	elif not s.vehicle.shift_to(to):
		Events.toast.emit("Pise na embreagem até o fim para trocar a marcha." if s.vehicle.has_clutch() else "Reduza antes de trocar.")
		Controls.vibrate(40)


func slot_at(at: Vector2) -> Variant:
	if not Rect2(Vector2.ZERO, size).grow(40).has_point(at):
		return null
	if selector:
		return ["P", "R", "N", "D"].map(func(t: String) -> StringName: return StringName(t))[clampi(int(at.x / size.x * 4.0), 0, 3)]
	if absf(at.y - size.y * 0.5) < size.y * 0.13:
		return 0
	var g: int = columns[clampi(int(at.x / size.x * columns.size()), 0, columns.size() - 1)][0 if at.y < size.y * 0.5 else 1]
	return null if g == GearGate.NONE else g


func sync(v: SimVehicle, _delta: float) -> void:
	var now: Variant = v.selector if selector else v.gear
	if now != current:
		current = now
		queue_redraw()


func _spot(slot: Variant) -> Vector2:
	if selector:
		return Vector2(size.x * (["P", "R", "N", "D"].find(String(slot)) + 0.5) / 4.0, size.y * 0.5)
	for i in columns.size():
		for k in 2:
			if columns[i][k] == slot:
				return Vector2(size.x * (i + 0.5) / columns.size(), size.y * (0.22 if k == 0 else 0.78))
	return size * 0.5


func _draw() -> void:
	plate(Rect2(Vector2.ZERO, size))
	var slots: Array = [&"P", &"R", &"N", &"D"]
	if not selector:
		slots = []
		var mid := size.y * 0.5
		var step := size.x / columns.size()
		draw_line(Vector2(step * 0.5, mid), Vector2(size.x - step * 0.5, mid), Color(Ui.WHITE, 0.45), 5.0)
		for i in columns.size():
			for g: int in columns[i]:
				if g != GearGate.NONE:
					slots.append(g)
					draw_line(Vector2(step * (i + 0.5), mid), _spot(g), Color(Ui.WHITE, 0.45), 5.0)
	var aim: Variant = slot_at(_aim) if held else null
	if not selector and current == 0:
		_knob(size * 0.5, "N", Ui.WHITE, Ui.BLACK)
	for s: Variant in slots:
		var on: bool = s == (aim if aim != null else current)
		var name_of := "R" if s is int and s == -1 else str(s)
		_knob(_spot(s), name_of, (Ui.YELLOW if aim != null else Ui.WHITE) if on else Ui.NIGHT, Ui.BLACK if on else Ui.WHITE)


func _knob(at: Vector2, text: String, fill: Color, ink: Color) -> void:
	draw_circle(at, 25.0, fill, true, -1.0, true)
	word(text, at, 28, ink)
