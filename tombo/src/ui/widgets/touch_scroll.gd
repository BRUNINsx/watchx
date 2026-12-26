class_name TouchScroll
extends ScrollContainer
## Lista que rola com o dedo, com embalo. A do motor depende de o toque virar mouse
## (desligado aqui por causa do multitoque) e de nenhum botão da lista reter o toque.
## Aqui os filhos deixam o toque passar, e arrastar cancela o clique que começou.

const DEAD_ZONE := 12.0
const FRICTION := 4.0              ## Quanto do embalo se perde por segundo.
const STOP_SPEED := 25.0           ## px/s
const MAX_SPEED := 5200.0

var _finger := -1
var _start := Vector2.ZERO
var _dragging := false
var _pos := 0.0
var _speed := 0.0
var _last_us := 0


## `sideways`: faixa de abas que corre para os lados, sem barra.
static func make(sideways := false) -> TouchScroll:
	var s := TouchScroll.new()
	if sideways:
		s.vertical_scroll_mode = SCROLL_MODE_DISABLED
		s.horizontal_scroll_mode = SCROLL_MODE_SHOW_NEVER
	else:
		s.horizontal_scroll_mode = SCROLL_MODE_DISABLED
		s.size_flags_vertical = SIZE_EXPAND_FILL
	return s


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	child_entered_tree.connect(_adopt)


func _ready() -> void:
	set_process(false)


func _adopt(node: Node) -> void:
	if node is ScrollContainer or node is ScrollBar:
		return
	if node is Control and (node as Control).mouse_filter == MOUSE_FILTER_STOP:
		(node as Control).mouse_filter = MOUSE_FILTER_PASS
	if not node.child_entered_tree.is_connected(_adopt):
		node.child_entered_tree.connect(_adopt)
	# Há peça que decide o filtro no próprio _ready.
	if not node.is_node_ready() and not node.ready.is_connected(_adopt.bind(node)):
		node.ready.connect(_adopt.bind(node), CONNECT_ONE_SHOT)
	for c: Node in node.get_children():
		_adopt(c)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_touch(event as InputEventScreenTouch)
		accept_event()
	elif event is InputEventScreenDrag:
		if (event as InputEventScreenDrag).index == _finger:
			_drag(event as InputEventScreenDrag)
		accept_event()


func _touch(e: InputEventScreenTouch) -> void:
	if e.pressed:
		if _finger >= 0:
			return
		_finger = e.index
		_start = Vector2.ZERO
		_dragging = false
		_pos = _offset()
		# Tocar numa lista em movimento só a segura.
		if absf(_speed) > 120.0:
			_cancel_clicks()
		_speed = 0.0
		_last_us = Time.get_ticks_usec()
		set_process(false)
	elif e.index == _finger:
		_finger = -1
		# Parou o dedo antes de soltar: sem embalo.
		if _dragging and not e.canceled and Time.get_ticks_usec() - _last_us < 90000 and absf(_speed) > STOP_SPEED:
			_last_us = Time.get_ticks_usec()
			set_process(true)
		else:
			_speed = 0.0
		_dragging = false


func _drag(e: InputEventScreenDrag) -> void:
	var move := e.relative
	if not _dragging:
		_start += move
		var along := absf(_axis(_start))
		if along < DEAD_ZONE or along < absf(_start.x + _start.y - _axis(_start)):
			return
		_dragging = true
		_cancel_clicks()
	var step := -_axis(move)
	_move(step)
	var now := Time.get_ticks_usec()
	var dt := maxf((now - _last_us) / 1000000.0, 0.004)
	_last_us = now
	_speed = clampf(lerpf(_speed, step / dt, 0.4), -MAX_SPEED, MAX_SPEED)


## Relógio de verdade: a câmera lenta do Sandbox não pode frear a lista.
func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := minf((now - _last_us) / 1000000.0, 0.05)
	_last_us = now
	var before := _offset()
	# Alguém mudou a posição por fora (outra categoria, foco do controle): vale a dele.
	if absf(before - _pos) > 1.0:
		_speed = 0.0
		set_process(false)
		return
	_move(_speed * dt)
	_speed *= exp(-FRICTION * dt)
	var stuck := _pos != clampf(_pos, 0.0, _limit()) or (_offset() == before and absf(_speed) * 0.05 > 2.0 and (before <= 0.0 or before >= _limit()))
	if absf(_speed) < STOP_SPEED or stuck:
		_speed = 0.0
		set_process(false)


func _move(step: float) -> void:
	_pos = clampf(_pos + step, 0.0, _limit())
	if vertical_scroll_mode == SCROLL_MODE_DISABLED:
		scroll_horizontal = roundi(_pos)
	else:
		scroll_vertical = roundi(_pos)


func _cancel_clicks() -> void:
	propagate_notification(NOTIFICATION_SCROLL_BEGIN)


func _axis(v: Vector2) -> float:
	return v.x if vertical_scroll_mode == SCROLL_MODE_DISABLED else v.y


func _offset() -> float:
	return scroll_horizontal if vertical_scroll_mode == SCROLL_MODE_DISABLED else scroll_vertical


func _limit() -> float:
	var bar: ScrollBar = get_h_scroll_bar() if vertical_scroll_mode == SCROLL_MODE_DISABLED else get_v_scroll_bar()
	return maxf(bar.max_value - bar.page, 0.0)
