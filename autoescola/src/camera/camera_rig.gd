class_name CameraRig
extends Node3D
## Câmeras da sessão. Primeira pessoa usa o marcador `eye` do veículo; o olhar
## para os lados avisa o PlayerDriver, que é o que o examinador observa.

signal view_changed(view: StringName)

const VIEWS: Array[StringName] = [&"first", &"third", &"hood", &"parking", &"rear", &"free"]
const LOOK_AT_SIDE := deg_to_rad(38.0)      ## Virar a cabeça além disto conta como olhar.
const HEAD_LIMIT := Vector2(deg_to_rad(125.0), deg_to_rad(50.0))
const RECENTER_DELAY := 1.2
const FREE_SPEED := 14.0

var session: Session
var cam := Camera3D.new()
var view := &"first"
var fixed_target: Node3D                    ## Cenas de demonstração olham para cá.
var _look := Vector2.ZERO
var _glance := 0.0                          ## Botão de olhar para o lado: -1 a 1, com o tempo do pescoço.
var _idle := 0.0
var _yaw := 0.0
var _shake := 0.0
var _focus := 0.0
var _aim := Vector2.ZERO
var _reach := Vector3.ZERO
var _near := 0.0
var _free := Transform3D.IDENTITY
var _ray := PhysicsRayQueryParameters3D.new()


func setup(s: Session) -> void:
	session = s
	top_level = true
	cam.near = 0.06
	cam.far = 900.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.make_current()
	_ray.collision_mask = Layers.WORLD
	Events.camera_shake.connect(func(a: float) -> void: _shake = maxf(_shake, a))
	set_view(StringName(Settings.get_value("game/default_camera")))
	_yaw = session.vehicle.global_rotation.y


func set_view(v: StringName) -> void:
	view = v if v in VIEWS else &"first"
	_look = Vector2.ZERO
	if view == &"free":
		_free = cam.global_transform
	_show_cabin()
	view_changed.emit(view)


## Botão de câmera: alterna as vistas de dirigir. As outras ficam no menu do HUD.
func next_view() -> void:
	set_view({&"first": &"third", &"third": &"hood"}.get(view, &"first"))


func _show_cabin() -> void:
	var cabin := session.vehicle.part(&"cabin")
	if cabin:
		cabin.visible = true
	var head := session.vehicle.part(&"driver_head")
	if head:
		head.visible = view != &"first"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera"):
		next_view()


func _process(delta: float) -> void:
	var v := session.vehicle
	if v == null:
		return
	var add := Controls.consume_look()
	if view == &"free":
		_fly(add, delta)
		return
	if session.cabin.focused != "" and view == &"first":
		add = Vector2.ZERO
	_idle = 0.0 if add != Vector2.ZERO else _idle + delta
	_look -= add
	_look.x = clampf(_look.x, -HEAD_LIMIT.x if view == &"first" else -PI, HEAD_LIMIT.x if view == &"first" else PI)
	_look.y = clampf(_look.y, -HEAD_LIMIT.y, HEAD_LIMIT.y)
	if _idle > RECENTER_DELAY and v.speed_kmh > 3.0:
		_look = _look.lerp(Vector2.ZERO, 1.0 - exp(-3.0 * delta))
	var side := Input.get_action_strength("look_left") - Input.get_action_strength("look_right")
	_glance = move_toward(_glance, side, delta * 5.0)
	var yaw := _look.x + _glance * deg_to_rad(72.0)
	if Input.is_action_pressed("look_back"):
		yaw = PI if view != &"first" else deg_to_rad(125.0)
	# Encarar um espelho também é olhar para aquele lado.
	if view == &"first" and session.cabin.focused in ["espelho_l", "espelho_r"]:
		session.driver.note_look(&"left" if session.cabin.focused == "espelho_l" else &"right")
	if yaw > LOOK_AT_SIDE:
		session.driver.note_look(&"left")
	elif yaw < -LOOK_AT_SIDE:
		session.driver.note_look(&"right")
	var xf := v.get_global_transform_interpolated()
	match view:
		&"first":
			_first(xf, yaw, delta)
		&"hood":
			_place(xf * Transform3D(Basis(Vector3.UP, yaw), Vector3(0, v.size().y * 0.72, -v.size().z * 0.5 + 0.9)), 66.0)
		&"rear":
			_place(xf * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.35), Vector3(0, minf(v.size().y * 0.8, 1.3), v.size().z * 0.5 + 0.1)), 96.0)
		&"parking":
			_top(xf)
		_:
			_third(xf, yaw, delta)
	if _shake > 0.01:
		cam.h_offset = randf_range(-1, 1) * _shake * 0.05
		cam.v_offset = randf_range(-1, 1) * _shake * 0.05
		_shake = move_toward(_shake, 0.0, delta * 2.5)
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0


func _place(xf: Transform3D, fov: float) -> void:
	cam.global_transform = xf.orthonormalized()
	cam.fov = fov


## O olho acompanha o banco e a altura da pessoa. Com uma peça em foco, a cabeça
## vira para ela e se aproxima um pouco.
func _first(xf: Transform3D, yaw: float, delta: float) -> void:
	var cabin := session.cabin
	var at := cabin.eye()
	var pitch := _look.y - 0.03
	var want := 0.0
	if cabin.focused != "":
		var to := cabin.focus_point() - at
		_aim = Vector2(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
		_reach = to
		want = 1.0
	_focus = move_toward(_focus, want, delta * 3.2)
	var f := smoothstep(0.0, 1.0, _focus)
	yaw = lerp_angle(yaw, _aim.x, f)
	pitch = lerpf(pitch, _aim.y, f)
	# Virar a cabeça também desloca o olho, como no banco de verdade.
	at += Vector3(-sin(yaw) * 0.09 * (1.0 - f), 0, 0)
	if cabin.focused.begins_with("espelho_") or cabin.focused == "":
		_near = move_toward(_near, 0.0, delta * 2.0)   # Aproximar mudaria o reflexo.
	else:
		_near = move_toward(_near, 0.18, delta * 0.8)
	at += _reach * _near * f
	var fov := lerpf(74.0, 52.0 if cabin.focused.begins_with("espelho_") else 64.0, f)
	_place(xf * Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch), at), fov)


func _third(xf: Transform3D, yaw: float, delta: float) -> void:
	var size := session.vehicle.size()
	var forward := -xf.basis.z
	var target_yaw := atan2(-forward.x, -forward.z)
	_yaw = lerp_angle(_yaw, target_yaw, 1.0 - exp(-4.5 * delta))
	var dist := 3.2 + size.z * 0.72
	var height := size.y * 0.75 + 0.9
	var trailer := session.vehicle.trailer_body
	if trailer:
		# Recua até ver o conjunto inteiro, por cima do reboque.
		dist = trailer.global_position.distance_to(xf.origin) * 2.0 + 9.0
		height = size.y + 3.0
	var pivot := xf.origin + Vector3.UP * height
	var b := Basis(Vector3.UP, _yaw + yaw) * Basis(Vector3.RIGHT, _look.y - (0.2 if trailer else 0.13))
	var want := pivot + b.z * dist
	_ray.from = pivot
	_ray.to = want
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit:
		want = hit.position + hit.normal * 0.25
	_place(Transform3D(b, want), 62.0)


## De cima, com a frente do veículo para o alto da tela: mostra a vaga.
func _top(xf: Transform3D) -> void:
	var forward := -xf.basis.z
	var yaw := atan2(-forward.x, -forward.z)
	var h := session.vehicle.size().z * 1.6 + 5.0
	_place(Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI * 0.5), xf.origin + Vector3.UP * h), 60.0)


func _fly(add: Vector2, delta: float) -> void:
	var e := _free.basis.get_euler()
	e = Vector3(clampf(e.x - add.y, -1.5, 1.5), e.y - add.x, 0)
	_free.basis = Basis.from_euler(e)
	var move := Vector3(Controls.steer(), 0, Controls.pedal(&"brake") - Controls.pedal(&"throttle"))
	_free.origin += _free.basis * move * FREE_SPEED * delta
	_place(_free, 70.0)
