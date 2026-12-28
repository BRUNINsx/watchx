class_name TouchDeck
extends Control
## Os controles de toque do veículo e o destino de cada dedo: controle, peça da
## cabine ou olhar em volta, nessa ordem. Cada dedo fica com quem ele tocou primeiro.

const LOOK_RATE := 0.0042          ## rad por px arrastado.

var session: Session
var parts := {}                    ## id -> TouchPart
var _ghost := false                ## Controle físico em uso: sem peças, só olhar e cabine.
var _fingers := {}                 ## índice -> TouchPart | &"cabin" | &"look"


func setup(s: Session) -> void:
	session = s
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	rebuild()
	resized.connect(arrange)


## Refaz as peças: troca de veículo ou de preferência.
func rebuild() -> void:
	release_all()
	Ui.clear(self)
	parts.clear()
	var v := session.vehicle
	for id in wanted(v):
		var p := _make(id, v)
		p.id = id
		p.session = session
		parts[id] = p
		add_child(p)
	modulate.a = float(Settings.get_value("controls/opacity"))
	arrange()


## Só o que este veículo tem.
static func wanted(v: SimVehicle) -> Array[StringName]:
	var out: Array[StringName] = []
	match String(Settings.get_value("controls/steer_mode")):
		"wheel": out.append(&"wheel")
		"buttons": out.append_array([&"steer_left", &"steer_right"])
	out.append_array([&"look_left", &"look_right", &"throttle", &"brake", &"blinker_left", &"blinker_right", &"engine", &"lights"])
	if v.has_clutch():
		out.append(&"clutch")
	if v.is_moto():
		out.append_array([&"front_brake", &"lean", &"horn"])
	else:
		out.append_array([&"handbrake", &"wipers", &"hazard"])
	if v.has_selector():
		out.append(&"selector")
	elif v.shifts_by_hand():
		out.append_array([&"gate"] if not v.is_moto() and v.gear_count() <= 7 else [&"gear_up", &"gear_down"])
	return out


func _make(id: StringName, v: SimVehicle) -> TouchPart:
	if id == &"wheel":
		var w := PartWheel.new()
		w.bars = v.is_moto()
		return w
	if id == &"lean":
		return PartLean.new()
	if id in [&"throttle", &"brake", &"front_brake", &"clutch"]:
		var p := PartPedal.new()
		p.axis = id
		p.moto = v.is_moto()
		return p
	if id in [&"gate", &"selector"]:
		var g := PartGears.new()
		g.z_index = 1
		g.selector = id == &"selector"
		g.columns = session.cabin.gate.columns
		return g
	return _button(id)


func _button(id: StringName) -> PartButton:
	var b := PartButton.new()
	b.push = func() -> void: session.driver.do_action(id)
	b.thin = TouchLayout.default_of(id, session.vehicle.is_moto())[0] == 0
	match id:
		&"steer_left", &"steer_right":
			var to := -1.0 if id == &"steer_left" else 1.0
			b.push = func() -> void: Input.action_press(id)
			b.drop = func() -> void: Input.action_release(id)
			b.look_of = func(_v: SimVehicle) -> Array: return ["seta_esq" if to < 0.0 else "seta_dir", "night"]
		&"look_left", &"look_right":
			b.push = func() -> void: Input.action_press(id)
			b.drop = func() -> void: Input.action_release(id)
			var icon := "olhar_esq" if id == &"look_left" else "olhar_dir"
			var side := &"left" if id == &"look_left" else &"right"
			# Verde enquanto o olhar ainda vale para a saída.
			b.look_of = func(_v: SimVehicle) -> Array: return [icon, "go" if session.driver.looked_recently(side, PlayerDriver.LOOK_START) else "night"]
		&"horn":
			b.push = func() -> void: Input.action_press(id)
			b.drop = func() -> void: Input.action_release(id)
			b.look_of = func(_v: SimVehicle) -> Array: return ["buzina", "night"]
		&"gear_up", &"gear_down":
			var by := 1 if id == &"gear_up" else -1
			b.look_of = func(_v: SimVehicle) -> Array: return ["mais" if by > 0 else "menos", "night"]
		&"blinker_left":
			b.look_of = func(v: SimVehicle) -> Array: return ["seta_esq", "go" if v.blinker == -1 and _blink() else "night"]
		&"blinker_right":
			b.look_of = func(v: SimVehicle) -> Array: return ["seta_dir", "go" if v.blinker == 1 and _blink() else "night"]
		&"hazard":
			b.look_of = func(v: SimVehicle) -> Array: return ["pisca", "stop" if v.hazard and _blink() else "night"]
		&"lights":
			b.look_of = func(v: SimVehicle) -> Array: return [["farol_off", "farol_baixo", "farol_alto"][v.headlight], ["night", "go", "info"][v.headlight]]
		&"wipers":
			b.look_of = func(v: SimVehicle) -> Array: return ["limpador", "night" if v.wiper == 0 else "go"]
		&"engine":
			b.look_of = func(v: SimVehicle) -> Array: return ["motor", "go" if v.engine_on else "night"]
		&"handbrake":
			b.look_of = func(v: SimVehicle) -> Array: return ["freio_mao", "stop" if v.handbrake > 0.5 else "night"]
	return b


static func _blink() -> bool:
	return Time.get_ticks_msec() % 700 < 400


func arrange() -> void:
	for id: StringName in parts:
		var r := TouchLayout.place(id, session.vehicle.is_moto(), size)
		(parts[id] as TouchPart).position = r.position
		(parts[id] as TouchPart).size = r.size


## Ajustando a cabine parado, volante e pedais saem da frente.
func show_driving(on: bool) -> void:
	for id: StringName in parts:
		var p: TouchPart = parts[id]
		if p.visible != (on and not _ghost):
			p.visible = on and not _ghost
			if not p.visible and p.held:
				_drop_part(p)


func set_ghost(on: bool) -> void:
	_ghost = on
	show_driving(true)


func update(delta: float) -> void:
	if visible:
		for p: TouchPart in parts.values():
			p.sync(session.vehicle, delta)


# --- Dedos --------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event)
		else:
			_up(event.position, event.index)
		accept_event()
	elif event is InputEventScreenDrag:
		_drag(event)
		accept_event()


## Segurar parado faz o Android mandar um segundo "encostou" do mesmo dedo, sem soltar
## antes (`long_press`). O dono do dedo não muda; se mudasse, o antigo ficaria pisado.
func _press(event: InputEventScreenTouch) -> void:
	if event.long_press:
		return
	if _fingers.has(event.index):
		_up(event.position, event.index)
	_down(event.position, event.index)


func _down(at: Vector2, index: int) -> void:
	# A alavanca aberta passa por cima das vizinhas.
	var order := parts.keys()
	order.sort_custom(func(a: StringName, b: StringName) -> bool: return a in [&"gate", &"selector"] and b not in [&"gate", &"selector"])
	for id: StringName in order:
		var p: TouchPart = parts[id]
		if p.visible and not p.held and p.hits(at - p.position):
			_fingers[index] = p
			p.hold(true)
			p.began(at - p.position)
			return
	_fingers[index] = &"cabin" if session.cabin.touch_began(at, index) else &"look"


func _drag(event: InputEventScreenDrag) -> void:
	var owner_of: Variant = _fingers.get(event.index)
	if owner_of is TouchPart:
		if is_instance_valid(owner_of) and owner_of.held:
			owner_of.moved(event.position - owner_of.position)
	elif owner_of == &"cabin":
		session.cabin.touch_moved(event.position, event.index)
	elif owner_of == &"look":
		Controls.add_look(event.relative * LOOK_RATE)


func _up(at: Vector2, index: int) -> void:
	var owner_of: Variant = _fingers.get(index)
	_fingers.erase(index)
	if owner_of is TouchPart:
		if is_instance_valid(owner_of):
			_drop_part(owner_of)
	elif owner_of == &"cabin":
		session.cabin.touch_ended(at, index)


func _drop_part(p: TouchPart) -> void:
	if p.held:
		p.hold(false)
		p.ended()


## Diálogo, pausa ou troca de veículo: ninguém fica preso apertado.
func release_all() -> void:
	for index: int in _fingers.keys():
		_up(Vector2.ZERO, index)
	_fingers.clear()
