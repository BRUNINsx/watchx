class_name FreeMode
extends SessionMode
## Modo livre: sem examinador. A fiscalização mostra multas simuladas com o
## motivo; estacionar errado também conta.

const PARK_SETTLE := 3.0

var _parked := 0.0
var _judged := false
var sandbox: Sandbox                ## Só com config.sandbox.


func setup(s: Session) -> void:
	super(s)
	Events.infraction.connect(func(r: Dictionary) -> void:
		Events.toast.emit("%s · multa simulada de %s" % [r.title, brl(Law.fine(r.id))]))
	Events.player_crashed.connect(_on_crash)
	Events.speed_camera.connect(func(who: Node3D, kmh: float, limit: float) -> void:
		if who == s.vehicle:
			Events.toast.emit("Radar: %d km/h onde o limite é %d. O auto de infração chega pelo correio." % [roundi(kmh), roundi(limit)]))
	s.vehicle.fell.connect(_fell)
	if s.config.get("sandbox", false):
		sandbox = Sandbox.new()
		s.add_child(sandbox)
		sandbox.setup(s)


static func brl(value: float) -> String:
	var t := ("%.2f" % value).replace(".", ",")
	return "R$ " + (t if value < 1000.0 else t.insert(t.length() - 6, "."))


func start() -> void:
	if session.in_closed_area():
		say(&"sistema", "Pista fechada: treine à vontade.")


func _physics_process(delta: float) -> void:
	if ended or not session.running:
		return
	var v := session.vehicle
	if v.speed_kmh > 3.0:
		_judged = false
	var off := v.speed_kmh < 0.4 and not v.engine_on and (v.handbrake > 0.5 or v.is_moto() or v.selector == &"P")
	_parked = _parked + delta if off else 0.0
	if _parked > PARK_SETTLE and not _judged and session.meters > 20.0:
		_judged = true
		var bad := ParkingCheck.anywhere(v, session.net, session.users)
		for id in bad:
			session.law.commit(id, "", 0.0)
		if bad.is_empty():
			Events.toast.emit("Bem estacionado.")


func _on_crash(kind: StringName, _speed: float, _other: Node) -> void:
	if kind == &"ped":
		say(&"sistema", "Um pedestre foi atingido. O socorro foi chamado. Na vida real, pare, sinalize e ligue 192 (CTB, art. 304).")


func _fell() -> void:
	dialog.emit({"id": "caiu", "who": "sistema", "title": "A moto caiu" if session.vehicle.is_moto() else "O veículo capotou",
		"text": "Volte para a via mais próxima e continue.", "buttons": [{"id": "ok", "label": "Continuar", "primary": true}]})


func answer(box_id: String, _button: String) -> void:
	if box_id == "caiu":
		session.recover_vehicle()


func quit() -> void:
	var r := session.base_report()
	r.result = "fim"
	r.points = 0
	for i: Dictionary in session.law.records:
		r.points += Law.cnh_points(i.gravity)
	r.max_points = -1
	r.fines = session.law.records.reduce(func(a: float, i: Dictionary) -> float: return a + Law.fine(i.id), 0.0)
	r.comments = []
	if session.elapsed < 10.0:
		super()
	else:
		finish(r)


func hud_state() -> Dictionary:
	return {"title": "Modo livre", "objective": "", "detail": "", "progress": -1.0, "marker": null, "coach": true, "points": -1,
		"max_points": -1, "timer": -1, "step": 0, "steps": 0, "warn": ""}
