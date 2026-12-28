class_name PartGears
extends TouchPart
## Alavanca: fechada, é só o pomo com a marcha. Ao tocar, abre ao lado o H (as mesmas
## canaletas da cabine) ou a linha P R N D; arrastar até a posição ou tocar nela
## pede a marcha ao veículo. Sem uso, fecha sozinha.

const STAY := 3.0                  ## Segundos aberta à espera do segundo toque.

var selector := false
var columns: Array = []
var current: Variant = null       ## null até a primeira leitura do veículo
var open := false
var _aim := Vector2.INF
var _since := 0.0
var _was_open := false


## O quadro aberto, no espaço da peça: acima do pomo e virado para o meio da tela.
func board() -> Rect2:
	var box := Vector2(300, 88) if selector else Vector2(86.0 * columns.size(), 190)
	var right := position.x + size.x * 0.5 > get_parent_control().size.x * 0.5
	return Rect2(Vector2(size.x - box.x if right else 0.0, -box.y - 8.0), box)


func hits(at: Vector2) -> bool:
	return super(at) or open and board().has_point(at)


func began(at: Vector2) -> void:
	_was_open = open
	open = true
	moved(at)


func moved(at: Vector2) -> void:
	_aim = at
	queue_redraw()


func ended() -> void:
	var to: Variant = slot_at(_aim)
	_aim = Vector2.INF
	_since = 0.0
	open = to == null and not _was_open
	queue_redraw()
	if to == null or to == current:
		return
	if not selector:
		shift(session, to)
	elif not session.vehicle.set_selector(to):
		Events.toast.emit("Pise no freio para mover a alavanca.")


## Com a ajuda ligada, quem pisa na embreagem é o jogo.
static func shift(s: Session, to: int) -> void:
	if s.driver.clutch_help:
		s.driver._shift_to = to
		s.driver._shift_t = PlayerDriver.CLUTCH_HELP_SHIFT
	elif not s.vehicle.shift_to(to):
		Events.toast.emit("Pise na embreagem até o fim para trocar a marcha." if s.vehicle.has_clutch() else "Reduza antes de trocar.")
		Controls.vibrate(40)


## Marcha sob o ponto (espaço da peça); null fora do quadro.
func slot_at(at: Vector2) -> Variant:
	var b := board()
	if not b.has_point(at):
		return null
	var p := (at - b.position) / b.size
	if selector:
		return [&"P", &"R", &"N", &"D"][mini(int(p.x * 4.0), 3)]
	if absf(p.y - 0.5) < 0.13:
		return 0
	var g: int = columns[mini(int(p.x * columns.size()), columns.size() - 1)][0 if p.y < 0.5 else 1]
	return null if g == GearGate.NONE else g


func sync(v: SimVehicle, delta: float) -> void:
	var now: Variant = v.selector if selector else v.gear
	if now != current:
		current = now
		queue_redraw()
	if open and not held:
		_since += delta
		if _since > STAY:
			open = false
			queue_redraw()


static func name_of(slot: Variant) -> String:
	return str(slot) if slot is StringName else "R" if slot == -1 else "N" if slot == 0 else str(slot)


## Centro da posição no quadro (espaço da peça).
func spot(slot: Variant) -> Vector2:
	var b := board()
	if selector:
		return b.position + Vector2(b.size.x * ([&"P", &"R", &"N", &"D"].find(slot) + 0.5) / 4.0, b.size.y * 0.5)
	for i in columns.size():
		for k in 2:
			if columns[i][k] == slot:
				return b.position + b.size * Vector2((i + 0.5) / columns.size(), 0.22 if k == 0 else 0.78)
	return b.get_center()


func _draw() -> void:
	if current == null:
		return
	plate(Rect2(Vector2.ZERO, size))
	draw_circle(size * 0.5, 29.0, Ui.WHITE, true, -1.0, true)
	word(name_of(current), size * 0.5, 34, Ui.BLACK)
	if open:
		_draw_board()


func _draw_board() -> void:
	var b := board()
	draw_style_box(SignBox.make(Color(Ui.NIGHT, 0.8), Ui.WHITE, 12, 4, 2.0), b)
	var slots: Array = [&"P", &"R", &"N", &"D"]
	if not selector:
		slots = [0]
		var mid := b.get_center().y
		var step := b.size.x / columns.size()
		draw_line(Vector2(b.position.x + step * 0.5, mid), Vector2(b.end.x - step * 0.5, mid), Color(Ui.WHITE, 0.45), 5.0)
		for pair: Array in columns:
			for g: int in pair:
				if g != GearGate.NONE:
					slots.append(g)
					draw_line(Vector2(spot(g).x, mid), spot(g), Color(Ui.WHITE, 0.45), 5.0)
	var aim: Variant = slot_at(_aim) if held else null
	for s: Variant in slots:
		var on: bool = s == (current if aim == null else aim)
		draw_circle(spot(s), 26.0, (Ui.WHITE if aim == null else Ui.YELLOW) if on else Ui.NIGHT, true, -1.0, true)
		word(name_of(s), spot(s), 28, Ui.BLACK if on else Ui.WHITE)
