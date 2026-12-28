class_name Cabin
extends Node3D
## A cabine que o jogador usa com o dedo. Cada peça tem um gesto: puxar o cinto até
## o fecho, correr o banco, girar cada espelho olhando o reflexo, rodar a chave,
## levar a alavanca pelo H. As peças seguem o estado do veículo, então o botão do
## HUD, o controle Bluetooth e o dedo movem a mesma alavanca.

signal focus_changed(id: String)
signal item_done(id: String)

const REACH := 0.045               ## Raio de toque mínimo no mundo (m).
const FINGER := 46.0               ## Raio de toque mínimo na tela (px de 720 linhas).
const TAP_MOVE := 14.0
const TAP_TIME := 0.32
const BUSY_SPEED := 4.0            ## km/h: acima disto, banco e cinto ficam para depois.
const LABEL := {"porta": "Porta", "banco": "Banco", "cinto": "Cinto", "espelho_c": "Retrovisor interno", "espelho_l": "Espelho esquerdo",
	"espelho_r": "Espelho direito", "chave": "Chave", "partida": "Botão de partida", "freio_mao": "Freio de mão", "cambio": "Câmbio",
	"setas": "Seta e farol", "limpador": "Limpador", "alerta": "Pisca-alerta", "buzina": "Buzina", "vidro": "Vidro", "quebra_sol": "Quebra-sol",
	"capacete": "Capacete", "viseira": "Viseira", "cavalete": "Cavalete"}
const GESTURE := {"porta": "Puxe a porta para fechar.", "cinto": "Segure a lingueta e arraste até o fecho, embaixo e ao centro.",
	"cinto_on": "Toque no botão vermelho para soltar.", "chave": "Arraste para a direita: um clique liga o painel, mais um dá a partida.",
	"partida": "Pise no freio e aperte o botão.", "freio_mao": "Arraste para cima para puxar, para baixo para soltar.",
	"cambio": "Leve a alavanca até a marcha.", "setas": "Para baixo, seta à esquerda. Para cima, à direita. Toque: farol.",
	"limpador": "Toque para mudar a velocidade.", "vidro": "Arraste para baixo para abrir.", "quebra_sol": "Arraste para baixar.",
	"capacete": "Arraste o capacete para cima até a cabeça.", "viseira": "Arraste para baixo para fechar.", "cavalete": "Toque para recolher."}
## Peças que dá para usar dirigindo.
const KEYS := -1                   ## "Dedo" do teclado e do controle em `_touch`.
const DRIVING_OK := ["freio_mao", "cambio", "setas", "limpador", "alerta", "buzina", "vidro", "quebra_sol", "viseira", "espelho_c", "espelho_l", "espelho_r"]

var session: Session
var v: SimVehicle
var state := CabinState.new()
var _found := {}                   ## Ajuste com que a sessão começou.
var _strict := false               ## Exame e primeira aula: vem desajustado de propósito.
var gate := GearGate.new()
var belt: SeatBelt
var glasses := {}                  ## l|c|r -> MirrorGlass
var focused := ""
var by_keys := false               ## Cabine pelo teclado ou controle: ver CabinKeys.
var hot := {}
var key_pos := 0.0                 ## 0 desligada, 1 ligada, 2 partida (volta sozinha).
var push_button := false           ## Partida por botão no lugar da chave.
var helmet_t := 0.0
var visor_t := 0.0
var _outside := &""                ## Câmera externa em uso antes do foco: volta no fim.
var _meta: Dictionary = {}
var _spots := {}                   ## id -> posição de fábrica, quando não há peça no modelo
var _rest := {}                    ## parte -> Transform3D original
var _touch := {}                   ## índice do dedo -> {id, from, at, time, moved}
var _seat_grip := ""
var _overlay: ColorRect
var _helmet_prop: Node3D
var _turn := 0
var _crank := 0.0
var _lever := {"stalk_l": 0.0, "stalk_r": 0.0, "door": 0.0}
var _done := {}
var _tick_mirror := Vector2.ZERO


func setup(s: Session) -> void:
	session = s
	v = s.vehicle
	name = "Cabin"
	_meta = VehicleVisualLink.read_meta(v.spec.get("model", ""))
	v.add_child(self)
	state.height = float(Settings.get_value("game/driver_height"))
	state.setup(_meta, v.size(), v.is_moto())
	push_button = v.part(&"start_button") != null and not v.is_moto() or v.energy == &"eletrico"
	gate.setup(v.gear_count(), v.has_selector())
	_place_spots()
	if DisplayServer.get_name() != "headless" or s.config.get("hud", false):
		_build_glasses()
	if not v.is_moto():
		belt = SeatBelt.new()
		add_child(belt)
		belt.setup(_meta.get("cabin", {}).get("belt", {}), state.eye())
	else:
		_build_helmet()
	Settings.changed.connect(_on_setting)
	_initial()
	_sync_flags()
	_pose()


func _exit_tree() -> void:
	remember()
	if _overlay:
		_overlay.get_parent().queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and v:
		remember()


func _on_setting(key: String) -> void:
	if key == "game/driver_height":
		state.height = float(Settings.get_value(key))
		_sync_flags()


# --- Estado inicial ---------------------------------------------------------------

## No exame e na primeira aula o carro vem como o aluno anterior deixou. Nas outras
## vezes, volta como a pessoa ajustou, se ela quiser.
func _initial() -> void:
	_strict = session.config.kind == "exame" or session.config.get("lesson", "") in ["b_preparar", "a_equipar"]
	var saved: Dictionary = Save.read_json("cabine.json").get(String(v.spec.get("model", "")), {})
	if not _strict and Settings.get_value("game/keep_cabin") and not saved.is_empty():
		state.from_dict(saved)
	else:
		state.disturb(session.rng)
	v.belt = false
	if v.is_moto():
		v.helmet = false
		v.visor_closed = false
	_found = state.to_dict()


## Guarda o que a pessoa ajustou. O veículo que veio desajustado de propósito só conta
## depois de todo arrumado, para não apagar um ajuste bom.
func remember() -> void:
	if not Settings.get_value("game/keep_cabin") or state.to_dict() == _found:
		return
	if _strict and not (state.seat_ok() and state.mirrors_ok()):
		return
	var all := Save.read_json("cabine.json")
	all[String(v.spec.get("model", ""))] = state.to_dict()
	Save.write_json("cabine.json", all)


## Posição aproximada das peças que o modelo não traz separadas.
func _place_spots() -> void:
	var e := state.eye()
	_spots = {"porta": e + Vector3(-0.33, -0.42, -0.25), "banco": e + Vector3(0.0, -0.78, -0.1), "chave": e + Vector3(0.18, -0.36, -0.5),
		"partida": e + Vector3(0.22, -0.36, -0.55), "freio_mao": e + Vector3(0.34, -0.6, -0.05), "cambio": e + Vector3(0.36, -0.5, -0.32),
		"setas": e + Vector3(-0.17, -0.27, -0.45), "limpador": e + Vector3(0.17, -0.27, -0.45), "alerta": e + Vector3(0.34, -0.3, -0.62),
		"buzina": e + Vector3(0.0, -0.32, -0.42), "vidro": e + Vector3(-0.34, -0.36, -0.35), "quebra_sol": e + Vector3(0.0, 0.13, -0.3)}
	if v.is_moto():
		_spots = {"capacete": e + Vector3(0, -0.62, -0.42), "viseira": e + Vector3(0, 0.1, -0.35), "cavalete": e + Vector3(-0.25, -1.0, 0.0),
			"chave": e + Vector3(0, -0.42, -0.5), "partida": e + Vector3(0.3, -0.42, -0.42), "setas": e + Vector3(-0.3, -0.42, -0.42), "buzina": e + Vector3(-0.24, -0.45, -0.42)}


const PART_OF := {"porta": &"door_handle_in", "chave": &"key", "partida": &"start_button", "freio_mao": &"handbrake", "cambio": &"shifter",
	"setas": &"stalk_l", "limpador": &"stalk_r", "alerta": &"hazard", "buzina": &"wheel", "vidro": &"window_switch", "quebra_sol": &"sun_visor_l", "cavalete": &"stand"}


## Peças que existem neste veículo.
func ids() -> Array:
	var out: Array = ["capacete", "viseira", "cavalete", "chave", "partida", "setas", "buzina"] if v.is_moto() \
		else ["porta", "banco", "cinto", "partida" if push_button else "chave", "freio_mao", "cambio", "setas", "limpador", "alerta", "buzina", "vidro", "quebra_sol"]
	for f: String in state.face_ids():
		out.append("espelho_" + f)
	return out


## Onde está a peça, no espaço do veículo.
func point(id: String) -> Vector3:
	if id.begins_with("espelho_"):
		return state.face(id.right(1)).origin
	if id == "cinto" and belt:
		return belt.buckle_point() if v.belt else belt.tongue_point()
	if id == "capacete" and _helmet_prop:
		return _helmet_prop.position
	if id == "cambio" and v.part(&"shifter"):
		return _local(v.part(&"shifter")) + Vector3(0, 0.17, 0)
	if id == "freio_mao" and v.part(&"handbrake"):
		return _local(v.part(&"handbrake")) + Vector3(0, 0.05, -0.14)
	var n := v.part(PART_OF[id]) if PART_OF.has(id) else null
	return _local(n) if n and id != "buzina" else _spots.get(id, state.eye() + Vector3.FORWARD)


func _local(n: Node3D) -> Vector3:
	return v.global_transform.affine_inverse() * n.global_position


func eye() -> Vector3:
	return state.eye()


# --- Lista de preparação ----------------------------------------------------------

## [{id, label, done, hint}] do que precisa estar certo antes de sair.
func items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var list: Array = ["capacete", "viseira"] if v.is_moto() else ["porta", "banco"]
	for f: String in ["c", "l", "r"]:
		if f in state.face_ids():
			list.append("espelho_" + f)
	list.append("cavalete" if v.is_moto() else "cinto")
	for id: String in list:
		out.append({"id": id, "label": LABEL[id], "done": is_done(id), "hint": _hint_for(id)})
	return out


func is_done(id: String) -> bool:
	match id:
		"porta": return not v.door_open
		"banco": return state.seat_ok()
		"cinto": return v.belt
		"capacete": return v.helmet
		"viseira": return v.visor_closed
		"cavalete": return not v.stand_down
	return state.mirror_ok(id.right(1)) if id.begins_with("espelho_") else true


func hint() -> String:
	return _hint_for(focused) if focused != "" else ""


func _hint_for(id: String) -> String:
	if id == "banco":
		return state.seat_hint()
	if id.begins_with("espelho_"):
		return state.mirror_hint(id.right(1))
	return GESTURE["cinto_on"] if id == "cinto" and v.belt else GESTURE.get(id, "")


## Botões do painel de ajuste fino da peça em foco.
func actions() -> Array[Dictionary]:
	if focused == "banco":
		return [{"id": "frente", "label": "Para a frente", "hold": true}, {"id": "tras", "label": "Para trás", "hold": true},
			{"id": "encosto_sobe", "label": "Encosto reto", "hold": true}, {"id": "encosto_deita", "label": "Encosto deitado", "hold": true},
			{"id": "sobe", "label": "Mais alto", "hold": true}, {"id": "desce", "label": "Mais baixo", "hold": true}]
	if focused.begins_with("espelho_"):
		return [{"id": "esq", "label": "Para a esquerda", "hold": true}, {"id": "dir", "label": "Para a direita", "hold": true},
			{"id": "cima", "label": "Para cima", "hold": true}, {"id": "baixo", "label": "Para baixo", "hold": true}]
	return []


func act(id: String, delta: float) -> void:
	match id:
		"frente": _slide(-0.09 * delta)
		"tras": _slide(0.09 * delta)
		"encosto_sobe": state.recline = maxf(state.recline - 0.35 * delta, CabinState.RECLINE.x)
		"encosto_deita": state.recline = minf(state.recline + 0.35 * delta, CabinState.RECLINE.y)
		"sobe": state.lift = minf(state.lift + 0.05 * delta, CabinState.LIFT.y)
		"desce": state.lift = maxf(state.lift - 0.05 * delta, CabinState.LIFT.x)
		"esq": _turn_mirror(Vector2(-0.16 * delta, 0))
		"dir": _turn_mirror(Vector2(0.16 * delta, 0))
		"cima": _turn_mirror(Vector2(0, -0.16 * delta))
		"baixo": _turn_mirror(Vector2(0, 0.16 * delta))
	_sync_flags()


func _slide(by: float) -> void:
	var before := state.slide
	state.slide = clampf(state.slide + by, CabinState.SLIDE.x, CabinState.SLIDE.y)
	# O trilho tem dentes: um clique a cada 1,5 cm.
	if int(before / 0.015) != int(state.slide / 0.015):
		_sound(&"trilho")


func _turn_mirror(by: Vector2) -> void:
	if not focused.begins_with("espelho_"):
		return
	state.turn_mirror(focused.right(1), by)
	_tick_mirror += by.abs()
	if _tick_mirror.x + _tick_mirror.y > 0.05:
		_tick_mirror = Vector2.ZERO
		_sound(&"espelho")


## Faz tudo de uma vez: robôs dos testes e demonstração do instrutor.
func auto(id := "") -> void:
	if id in ["", "banco"] and not v.is_moto():
		state.fit() if id == "" else _fit_seat()
	for f: String in state.face_ids():
		if id in ["", "retrovisores", "espelho_" + f]:
			state.aim_mirror(f)
	if id in ["", "porta"] and v.kind != &"bus":
		v.door_open = false
	if id in ["", "cinto"] and not v.is_moto():
		v.belt = true
	if v.is_moto():
		if id in ["", "capacete"]: v.helmet = true
		if id in ["", "viseira"]: v.visor_closed = v.helmet
		if id in ["", "cavalete"]: v.stand_down = false
	_sync_flags()


func _fit_seat() -> void:
	state.slide = state.ideal_slide()
	state.recline = 0.12


func _sync_flags() -> void:
	v.seat_adjusted = state.seat_ok()
	v.mirrors_adjusted = state.mirrors_ok()
	for i in items():
		if i.done and not _done.get(i.id, true):
			item_done.emit(i.id)
			_sound(&"certo")
		_done[i.id] = i.done


# --- Foco -------------------------------------------------------------------------

func can_use(id: String) -> bool:
	return v.speed_kmh < BUSY_SPEED or id in DRIVING_OK


func focus(id: String) -> void:
	if id not in ids():
		return
	if not can_use(id):
		Events.toast.emit("Pare o veículo para mexer nisso.")
		return
	if session.camera and session.camera.view != &"first":
		_outside = session.camera.view         # De fora, o gesto não teria onde pegar.
		session.camera.set_view(&"first")
	focused = id
	focus_changed.emit(id)


func unfocus() -> void:
	key_drop()
	by_keys = false
	focused = ""
	if _outside != &"":
		session.camera.set_view(_outside)
		_outside = &""
	focus_changed.emit("")


## Para onde a cabeça vira quando há uma peça em foco (espaço do veículo).
func focus_point() -> Vector3:
	if focused == "cinto" and belt:
		return belt.tongue_point().lerp(belt.buckle_point(), 0.85 * belt.pull) + Vector3(0.04, -0.04, -0.03)
	if focused == "banco":
		return state.eye() + Vector3(0.05, -0.35, -0.75)
	return point(focused)


# --- Toque ------------------------------------------------------------------------

func touch_began(at: Vector2, index: int) -> bool:
	if session.driver.controls_locked or session.camera.view != &"first":
		return false
	var id := pick(at)
	if id.is_empty():
		return false
	if not can_use(id):
		Events.toast.emit("Pare o veículo para mexer nisso.")
		return true
	by_keys = false
	_hold(id, at, index)
	hot = {"id": id, "label": LABEL[id], "pos": at}
	return true


func _hold(id: String, at: Vector2, index: int) -> void:
	_touch[index] = {"id": id, "from": at, "at": at, "time": 0.0, "moved": 0.0}
	_grab(id)


func touch_moved(at: Vector2, index: int) -> void:
	if not _touch.has(index):
		return
	var t: Dictionary = _touch[index]
	var by: Vector2 = at - t.at
	t.at = at
	t.moved += by.length()
	hot["pos"] = at
	if t.moved > TAP_MOVE * _px():
		_drag(t.id, by / _px(), t)


func touch_ended(at: Vector2, index: int) -> void:
	if not _touch.has(index):
		return
	var t: Dictionary = _touch[index]
	_touch.erase(index)
	hot = {}
	if t.moved <= TAP_MOVE * _px() and t.time < TAP_TIME:
		_tap(t.id)
	_release(t.id)
	_sync_flags()


## O mesmo gesto do dedo, feito por tecla ou botão: segura a peça e arrasta aos
## poucos (`by` em px de 720 linhas); vetor zero é um toque.
func key_grab(id: String) -> void:
	if can_use(id) and not session.driver.controls_locked:
		_hold(id, Vector2.ZERO, KEYS)


func key_drag(by: Vector2) -> void:
	if _touch.has(KEYS):
		_drag(_touch[KEYS].id, by, _touch[KEYS])


func key_drop() -> void:
	if _touch.has(KEYS):
		var id: String = _touch[KEYS].id
		_touch.erase(KEYS)
		_release(id)
		_sync_flags()


func key_tap(id: String) -> void:
	key_grab(id)
	if _touch.has(KEYS):
		_tap(id)
		key_drop()


## Peça sob o dedo: a mais perto na tela, à frente do olho e fora do HUD.
func pick(at: Vector2) -> String:
	var cam := session.camera.cam
	var best := ""
	var best_d := INF
	for id: String in ids():
		var p := v.global_transform * point(id)
		if cam.is_position_behind(p):
			continue
		var on := cam.unproject_position(p)
		var meters := cam.global_position.distance_to(p)
		var reach := _radius(id) / (meters * tan(deg_to_rad(cam.fov * 0.5))) * get_viewport().get_visible_rect().size.y * 0.5
		var d := on.distance_to(at) / maxf(reach, FINGER * _px())
		if d < 1.0 and d < best_d:
			best_d = d
			best = id
	return best


func _radius(id: String) -> float:
	if id.begins_with("espelho_"):
		var s := state.face_size(id.right(1))
		return maxf(s.x, s.y) * 0.55
	return {"buzina": 0.07, "capacete": 0.17, "banco": 0.12, "porta": 0.08, "cambio": 0.06}.get(id, REACH)


func _px() -> float:
	return get_viewport().get_visible_rect().size.y / 720.0


func _grab(id: String) -> void:
	if id.begins_with("espelho_") or id in ["banco", "cinto"]:
		focus(id)
	match id:
		"buzina": v.horn = true
		"cinto":
			if not v.belt:
				_sound(&"cinto_puxa")
		"cambio":
			if v.has_clutch() and gate.gear() != v.gear:
				gate.pos = gate.seat_of(v.gear)


func _drag(id: String, by: Vector2, t: Dictionary) -> void:
	match id:
		"espelho_c", "espelho_l", "espelho_r":
			_turn_mirror(Vector2(by.x, by.y) * 0.0016)
			_sync_flags()
		"banco":
			_slide(by.y * 0.0006)
			_sync_flags()
		"cinto":
			if not v.belt:
				belt.pull = clampf(belt.pull + (by.x * 0.6 + by.y * 0.8) / 330.0, 0.0, 1.0)
				if belt.pull >= 0.97:
					v.belt = true
					_sound(&"cinto_clique")
					Controls.vibrate(25)
					_sync_flags()
					if not by_keys:
						unfocus.call_deferred()
		"chave":
			_turn_key(by.x / 90.0)
		"freio_mao":
			var was := v.handbrake
			v.handbrake = clampf(v.handbrake - by.y / 170.0, 0.0, 1.0)
			if int(was * 7.0) != int(v.handbrake * 7.0):
				_sound(&"catraca")
		"cambio":
			gate.push(by / 85.0)
			_try_gear()
		"setas":
			_lever.stalk_l = clampf(_lever.stalk_l + by.y / 60.0, -1.0, 1.0)
			if absf(_lever.stalk_l) > 0.7 and not t.has("used"):
				t.used = true
				var side := -1 if _lever.stalk_l > 0.0 else 1
				v.blinker = 0 if v.blinker == side or v.blinker == -side else side
				_sound(&"alavanca")
		"vidro":
			state.window = clampf(state.window + by.y / 220.0, 0.0, 1.0)
		"quebra_sol":
			state.visor = clampf(state.visor + by.y / 140.0, 0.0, 1.0)
		"porta":
			if v.door_open:
				_lever.door += by.length() / 160.0
				if _lever.door >= 1.0:
					_close_door()
		"capacete":
			if not v.helmet:
				helmet_t = clampf(helmet_t - by.y / 260.0, 0.0, 1.0)
				if helmet_t >= 0.92:
					v.helmet = true
					_sound(&"capacete")
					_sync_flags()
		"viseira":
			if v.helmet:
				visor_t = clampf(visor_t + by.y / 200.0, 0.0, 1.0)
				v.visor_closed = visor_t > 0.92
				_sync_flags()


func _tap(id: String) -> void:
	match id:
		"porta":
			if v.door_open:
				_close_door()
			elif v.speed_kmh < 0.5 and v.kind != &"bus":
				v.door_open = true
				_sound(&"porta_abre")
		"cinto":
			if v.belt:
				v.belt = false
				_sound(&"cinto_solta")
			else:
				Events.toast.emit(GESTURE.cinto)
		"chave":
			if v.engine_on:
				key_pos = 0.0
				v.stop_engine()
			elif key_pos < 0.5:
				key_pos = 1.0
			else:
				key_pos = 2.0
				_crank = 0.35
				_start()
			_sound(&"chave")
		"partida":
			if v.engine_on:
				v.stop_engine()
				key_pos = 0.0
			else:
				key_pos = 1.0
				_start()
			_sound(&"botao")
		"freio_mao":
			v.handbrake = 0.0 if v.handbrake > 0.5 else 1.0
			_sound(&"catraca")
		"setas":
			v.headlight = (v.headlight + 1) % 3
			_sound(&"alavanca")
		"limpador":
			v.wiper = (v.wiper + 1) % 3
			_sound(&"alavanca")
		"alerta":
			v.hazard = not v.hazard
			_sound(&"botao")
		"cavalete":
			if v.speed_kmh < 0.5:
				v.stand_down = not v.stand_down
				_sound(&"cavalete")
		"capacete":
			if v.helmet and v.speed_kmh < 0.5:
				v.helmet = false
				v.visor_closed = false
				_sound(&"capacete")
			elif not v.helmet:
				Events.toast.emit(GESTURE.capacete)
		"viseira":
			if v.helmet:
				v.visor_closed = not v.visor_closed
				_sound(&"viseira")


func _release(id: String) -> void:
	match id:
		"buzina": v.horn = false
		"cambio":
			# Solta no meio do caminho: volta para o ponto morto ou para a marcha de antes.
			if v.has_selector():
				gate.pos.y = gate.selector_y(v.selector)
			else:
				gate.pos = gate.seat_of(v.gear)


func _close_door() -> void:
	_lever.door = 0.0
	v.door_open = false
	_sound(&"porta_fecha")
	_sync_flags()


func _turn_key(by: float) -> void:
	var was := roundi(key_pos)
	key_pos = clampf(key_pos + by, 0.0, 2.0)
	var now := roundi(key_pos)
	if now == was:
		return
	_sound(&"chave")
	if now == 0 and v.engine_on:
		v.stop_engine()
	elif now == 2 and not v.engine_on:
		_crank = 0.35
		_start()


func _start() -> void:
	if not v.start_engine():
		Events.toast.emit("Pise na embreagem ou ponha em ponto morto." if v.has_clutch() else "Pise no freio com o câmbio em P ou N.")


func _try_gear() -> void:
	if v.has_selector():
		var s := gate.selector()
		if s != v.selector and not v.set_selector(s):
			gate.pos.y = gate.selector_y(v.selector)
			Events.toast.emit("Pise no freio para mover a alavanca.")
		elif s == v.selector:
			_sound(&"cambio")
		return
	var g := gate.gear()
	if g == GearGate.NONE or g == v.gear:
		return
	if not v.shift_to(g):
		# Arranhou: a alavanca é empurrada de volta para o meio.
		gate.pos.y = signf(gate.pos.y) * 0.45
		Controls.vibrate(40)
	else:
		_sound(&"cambio")


func _sound(id: StringName) -> void:
	if Sfx.has_method(&"cabin"):
		Sfx.call(&"cabin", id)


# --- A cada quadro ----------------------------------------------------------------

func _process(delta: float) -> void:
	for t: Dictionary in _touch.values():
		t.time += delta
	if not holding("cinto") and belt:
		belt.pull = move_toward(belt.pull, 1.0 if v.belt else 0.0, delta * (6.0 if v.belt else 2.2))
	if not holding("setas"):
		_lever.stalk_l = move_toward(_lever.stalk_l, -v.blinker * 0.8, delta * 9.0)
	if _crank > 0.0:
		_crank -= delta
	elif not holding("chave"):
		var on := 1.0 if v.engine_on or key_pos >= 0.5 else 0.0
		key_pos = move_toward(key_pos, on, delta * 6.0)
	if not holding("cambio"):
		if v.has_selector():
			gate.pos.y = lerpf(gate.pos.y, gate.selector_y(v.selector), 1.0 - exp(-16.0 * delta))
		else:
			gate.pos = _along_gate(gate.pos, gate.seat_of(v.gear), delta * 9.0)
	if v.is_moto():
		if not holding("capacete"):
			helmet_t = move_toward(helmet_t, 1.0 if v.helmet else 0.0, delta * 2.5)
		if not holding("viseira"):
			visor_t = move_toward(visor_t, 1.0 if v.visor_closed else 0.0, delta * 4.0)
	if focused != "" and not can_use(focused):
		unfocus()
	_pose()
	_draw_mirrors()


func holding(id: String) -> bool:
	return _touch.values().any(func(t: Dictionary) -> bool: return t.id == id)


## Troca pelo HUD: a alavanca faz o caminho do H, não corta em diagonal.
func _along_gate(from: Vector2, to: Vector2, step: float) -> Vector2:
	if absf(from.x - to.x) > 0.02:
		return Vector2(from.x, move_toward(from.y, 0.0, step)) if absf(from.y) > 0.02 else Vector2(move_toward(from.x, to.x, step), 0.0)
	return Vector2(to.x, move_toward(from.y, to.y, step))


func _pose() -> void:
	_set_part(&"driver_seat", Vector3(0, state.lift, state.slide), Vector3.ZERO)
	_set_part(&"seat_back", Vector3.ZERO, Vector3(state.recline - 0.12, 0, 0))
	_set_part(&"key", Vector3.ZERO, Vector3(0, 0, -key_pos * 0.7))
	_set_part(&"start_button", Vector3(0, 0, -0.003 if holding("partida") else 0.0), Vector3.ZERO)
	_set_part(&"handbrake", Vector3.ZERO, Vector3(v.handbrake * 0.42, 0, 0))
	_set_part(&"shifter", Vector3.ZERO, Vector3(gate.pos.y * 0.2, 0, -gate.pos.x * 0.17))
	_set_part(&"stalk_l", Vector3.ZERO, Vector3(0, 0, _lever.stalk_l * 0.16))
	_set_part(&"stalk_r", Vector3.ZERO, Vector3(0, 0, v.wiper * 0.12))
	_set_part(&"pedal_clutch", Vector3.ZERO, Vector3(v.input.clutch * 0.38, 0, 0))
	_set_part(&"pedal_brake", Vector3.ZERO, Vector3(v.input.brake * 0.3, 0, 0))
	_set_part(&"pedal_throttle", Vector3.ZERO, Vector3(v.input.throttle * 0.3, 0, 0))
	_set_part(&"window_l", Vector3(0, -state.window * 0.36, 0), Vector3.ZERO)
	_set_part(&"sun_visor_l", Vector3.ZERO, Vector3(state.visor * 1.7, 0, 0))
	_set_part(&"stand", Vector3.ZERO, Vector3(0, 0, 0.0 if v.stand_down else -1.1))
	for f: String in state.face_ids():
		var a: Vector2 = state.mirrors[f]
		_set_part(StringName("mirror_" + f), Vector3.ZERO, Vector3(a.y, a.x, 0) if f == "c" else Vector3.ZERO)
		if glasses.has(f):
			(glasses[f] as MirrorGlass).transform = state.face(f)
			(glasses[f] as MirrorGlass).set_glow(0.8 if focused == "espelho_" + f else 0.0)
	if belt:
		belt.refresh(state.eye())
	if _overlay:
		var m: ShaderMaterial = _overlay.material
		var first := session.camera and session.camera.view == &"first"
		_overlay.visible = first and helmet_t > 0.02
		m.set_shader_parameter("worn", smoothstep(0.0, 1.0, helmet_t))
		m.set_shader_parameter("visor", visor_t)
		m.set_shader_parameter("aspect", get_viewport().get_visible_rect().size.aspect())
		_helmet_prop.visible = helmet_t < 0.85
		_helmet_prop.position = (_spots.capacete as Vector3).lerp(state.eye() + Vector3(0, 0.12, -0.05), helmet_t)


## Soma o movimento à posição de fábrica da peça. Sem a peça, não faz nada.
func _set_part(part: StringName, move: Vector3, turn: Vector3) -> void:
	var n := v.part(part)
	if n == null:
		return
	if not _rest.has(part):
		_rest[part] = n.transform
	n.transform = (_rest[part] as Transform3D) * Transform3D(Basis.from_euler(turn), move)


# --- Espelhos ---------------------------------------------------------------------

func _build_glasses() -> void:
	for f: String in state.face_ids():
		var g := MirrorGlass.new()
		add_child(g)
		g.setup(f, state.face_size(f), state.face_round(f), get_viewport())
		glasses[f] = g
	var art := v.find_children("*", "VehicleVisual", true, false)
	for n: Node in art:
		(n as VehicleVisual).split_for_mirrors()
	_mirror_pixels()
	Quality.changed.connect(_mirror_pixels)


func _mirror_pixels() -> void:
	var wide: int = {"low": 192, "medium": 288, "high": 448, "ultra": 640}[Quality.preset]
	for g: MirrorGlass in glasses.values():
		g.set_pixels(wide)


## Um espelho por quadro, dando a vez a quem está na tela. O que está em foco
## redesenha sempre: é onde o jogador está olhando.
func _draw_mirrors() -> void:
	if glasses.is_empty() or session.camera == null or session.camera.view != &"first":
		return
	var cam := session.camera.cam
	var limit := Quality.mirror_count()
	if limit == 0 and focused.begins_with("espelho_"):
		limit = 1                  # Para ajustar é preciso ver.
	var seen: Array = []
	for f: String in glasses:
		var g: MirrorGlass = glasses[f]
		g.set_wet(Climate.rain)
		if cam.is_position_in_frustum(g.global_position):
			seen.append(f)
	if seen.is_empty() or limit == 0:
		return
	if focused.begins_with("espelho_") and focused.right(1) in seen:
		var near: MirrorGlass = glasses[focused.right(1)]
		near.set_sight(true)
		near.refresh(cam.global_position)
		return
	# Aparelho no limite: espelhos um quadro sim, outro não.
	if Quality.strained() and Engine.get_process_frames() % 2 == 1:
		return
	if seen.size() > limit:
		seen.sort_custom(func(a: String, b: String) -> bool: return _off_center(cam, a) < _off_center(cam, b))
		seen.resize(limit)
	_turn += 1
	var next: MirrorGlass = glasses[seen[_turn % seen.size()]]
	next.set_sight(Quality.mirror_shadows())
	next.refresh(cam.global_position)


func _off_center(cam: Camera3D, f: String) -> float:
	return (-cam.global_basis.z).angle_to((glasses[f] as MirrorGlass).global_position - cam.global_position)


# --- Moto -------------------------------------------------------------------------

func _build_helmet() -> void:
	_helmet_prop = Node3D.new()
	_helmet_prop.name = "HelmetProp"
	var shell := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.135
	ball.height = 0.27
	ball.radial_segments = 24
	ball.rings = 12
	shell.mesh = ball
	shell.scale = Vector3(0.95, 1.0, 1.12)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.86, 0.12, 0.09)
	paint.roughness = 0.22
	paint.clearcoat_enabled = true
	shell.material_override = paint
	_helmet_prop.add_child(shell)
	var glass := MeshInstance3D.new()
	var band := SphereMesh.new()
	band.radius = 0.137
	band.height = 0.12
	band.radial_segments = 24
	band.rings = 6
	glass.mesh = band
	glass.scale = Vector3(0.93, 1.0, 1.1)
	glass.position = Vector3(0, 0.012, -0.012)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.03, 0.035, 0.045)
	dark.roughness = 0.08
	dark.metallic = 0.4
	glass.material_override = dark
	_helmet_prop.add_child(glass)
	add_child(_helmet_prop)
	_helmet_prop.position = _spots.capacete
	var layer := CanvasLayer.new()
	layer.layer = -1
	session.add_child(layer)
	_overlay = ColorRect.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://src/cabin/helmet_view.gdshader")
	_overlay.material = m
	layer.add_child(_overlay)
