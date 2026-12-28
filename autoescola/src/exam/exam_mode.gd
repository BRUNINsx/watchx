class_name ExamMode
extends SessionMode
## Exame de direção e simulado. Segue a Res. 1.020 (arts. 45 a 47) e o MBEDV:
## pontos somados por infração, aprovação até o limite do perfil, sem falta
## eliminatória, e a prova segue até o fim mesmo passando do limite. O examinador
## só indica o caminho: não dá dica nem revela o resultado.

enum Phase { INTRO, PREPARE, DRIVE, PARK, END }

## Interrupção por imperícia reiterada (art. 46, I). O MBEDV não fixa número: o
## critério abaixo é do jogo e está explicado em docs/LEGISLACAO.md.
const STALLS_TO_STOP := 8
const PARK_NEAR := 45.0

var official := false
var phase := Phase.INTRO
var guide := RouteGuide.new()
var spot: Dictionary = {}
var parking: Dictionary = {}
var _stalls := 0
var _still := 0.0
var _last_text := ""
var _told_belt := false
var _reminded := 0.0


func setup(s: Session) -> void:
	super(s)
	official = s.config.kind == "exame"
	var route := s.route()
	spot = s.net.parking_by_id(route.get("park", ""))
	guide.setup(s.net, route.get("via", []))
	s.law.guide = guide
	guide.instruction.connect(func(t: String) -> void: _direct(t))
	s.vehicle.stalled.connect(_on_stalled)
	s.vehicle.fell.connect(func() -> void: _interrupt("A moto caiu." if s.vehicle.is_moto() else "O veículo capotou."))
	Events.player_crashed.connect(_on_crash)
	Events.infraction.connect(_on_infraction)
	if s.people and s.people.has_method("make_wait_at"):
		_prepare_crossing(s)


## Pelo menos uma travessia do percurso tem alguém querendo passar.
func _prepare_crossing(s: Session) -> void:
	for id in guide.path:
		for c: Array in s.net.crosswalks_of(id):
			if s.net.crosswalks[c[1]].group == &"" and s.config.get("peds", 0.0) > 0.0:
				s.people.make_wait_at(int(c[1]))
				return


func start() -> void:
	session.law.enabled = false
	if Climate.rain > 0.75:
		dialog.emit({"id": "chuva", "who": "examinador", "title": "Exame remarcado", "text":
			"Com esta chuva forte não iniciamos o exame. Ele será remarcado sem custo e sem contar como tentativa.",
			"buttons": [{"id": "ok", "label": "Entendi", "primary": true}]})
		return
	var who: String = Student.d.name if Student.created() else "candidato"
	var text := "Bom dia, %s. Eu vou indicar só o caminho. Dirija como no dia a dia, respeitando a sinalização. Você começa com zero ponto. Está pronto para começar?" % who
	if not official:
		text = "Este é o simulado, %s. Vou agir como o examinador, mas aviso cada infração na hora para você aprender. Está pronto?" % who
	dialog.emit({"id": "inicio", "who": _who(), "title": "Exame de direção" if official else "Simulado de exame", "text": text,
		"facts": _facts(), "buttons": [{"id": "pronto", "label": "Estou pronto", "primary": true}, {"id": "sair", "label": "Ainda não"}]})


func _who() -> StringName:
	return &"examinador" if official else &"instrutor"


func _facts() -> Array:
	var p := Law.practical(Student.state_id())
	return [["Aprovação", "até %d pontos" % int(p.max_points)],
		["Pesos", "leve %d, média %d, grave %d, gravíssima %d" % [p.weights.leve, p.weights.media, p.weights.grave, p.weights.gravissima]],
		["Regras", Law.state(Student.state_id()).name], ["Percurso", session.route().get("name", "")]]


func answer(box_id: String, button: String) -> void:
	match box_id:
		"inicio":
			if button == "sair":
				quit()
				return
			phase = Phase.PREPARE
			session.law.enabled = true
			session.law.reset_tracking()
			_direct("O exame começou. Prepare o veículo e, quando estiver pronto, pode sair." if official else "Começou. Prepare o veículo e pode sair.")
		"chuva":
			finish(_report("reagendado", ["Chuva forte: o MBEDV manda não iniciar o exame."]))
		"parou":
			finish(_report("nao_concluido", [_last_text]))
		"fim":
			var ok: bool = Law.verdict(session.law.records, Student.state_id()).approved
			finish(_report("aprovado" if ok else "reprovado", _comments()))


func _direct(text: String) -> void:
	_last_text = text
	_reminded = 0.0
	say(_who(), text)


func _physics_process(delta: float) -> void:
	if ended or not session.running or phase in [Phase.INTRO, Phase.END]:
		return
	var law := session.law
	_reminded += delta
	if phase == Phase.PREPARE:
		if law.moving > 1.0 and law.speed > 6.0:
			phase = Phase.DRIVE
	if phase == Phase.DRIVE:
		guide.update(law.lane, law.s, law.speed, delta)
		var near: bool = not spot.is_empty() and law.pos.distance_to(spot.pos) < PARK_NEAR and guide.remaining < 90.0
		if guide.done or near:
			phase = Phase.PARK
			if spot.is_empty():
				_direct("Terminamos o percurso. Estacione em local permitido, puxe o freio de mão e desligue o motor.")
			else:
				_direct("Estacione na vaga à frente, %s. Use quantas manobras precisar. Quando terminar, puxe o freio de mão e desligue o motor." % _spot_name())
	elif phase == Phase.PARK:
		_check_park(delta)


func _spot_name() -> String:
	match spot.get("kind", ""):
		"parallel":
			return "de frente para o meio-fio" if session.vehicle.is_moto() else "junto ao meio-fio"
		"angle":
			return "na vaga inclinada"
	return "na vaga demarcada"


func _check_park(delta: float) -> void:
	var v := session.vehicle
	var secured := not v.engine_on and (v.handbrake > 0.5 or v.is_moto() or v.selector == &"P")
	_still = _still + delta if v.speed_kmh < 0.5 and secured else 0.0
	if _still < 1.2:
		return
	if spot.is_empty():
		parking = {"center_in": true, "ids": ParkingCheck.anywhere(v, session.net, session.users), "tips": []}
	else:
		parking = ParkingCheck.at_spot(v, spot)
	if not parking.center_in:
		_still = -4.0
		_direct("A vaga é a indicada, um pouco adiante. Pode ligar e continuar.")
		return
	phase = Phase.END
	for id: String in parking.ids:
		session.law.commit(id, "", 0.0)
	session.law.enabled = false
	dialog.emit({"id": "fim", "who": _who(), "title": "Fim do percurso", "text":
		"O exame terminou. As anotações vão para a comissão, que decide o resultado." if official else "Terminamos o simulado. Vamos ver o relatório.",
		"buttons": [{"id": "ok", "label": "Ver o resultado", "primary": true}]})


func _on_stalled() -> void:
	if phase in [Phase.INTRO, Phase.END]:
		return
	_stalls += 1
	if _stalls >= STALLS_TO_STOP:
		_interrupt("O motor morreu %d vezes: a comissão entendeu que falta domínio dos comandos básicos." % _stalls)


func _on_crash(kind: StringName, speed: float, _other: Node) -> void:
	if phase in [Phase.INTRO, Phase.END]:
		return
	if kind == &"ped":
		_interrupt("Um pedestre foi atingido. O exame para aqui e o socorro foi chamado.")
	elif speed > 4.0:
		_interrupt("Houve uma colisão forte. Não há segurança para continuar.")


## Art. 46: exame não concluído, sem nota, com o motivo registrado.
func _interrupt(why: String) -> void:
	if phase == Phase.END or ended:
		return
	phase = Phase.END
	session.law.enabled = false
	_last_text = why
	say(_who(), why)
	dialog.emit({"id": "parou", "who": _who(), "title": "Exame interrompido" if official else "Simulado interrompido",
		"text": why + " O resultado é \"não concluído\", sem nota (Res. 1.020, art. 46). Você poderá treinar e marcar de novo.",
		"buttons": [{"id": "ok", "label": "Continuar", "primary": true}]})


## Irregularidade que põe em risco: manda parar, corrigir e seguir (MBEDV).
func _on_infraction(r: Dictionary) -> void:
	if r.id in ["167", "244_I", "169_porta"] and not _told_belt:
		_told_belt = true
		_direct({"167": "Pare em local seguro e coloque o cinto.", "244_I": "Pare em local seguro e coloque o capacete.",
			"169_porta": "Pare em local seguro e feche a porta."}[r.id])
	elif not official:
		say(&"instrutor", "%s. %s" % [r.title, r.how])


func quit() -> void:
	if phase == Phase.INTRO:
		super()
		return
	# Desistir com a pontuação já estourada não apaga os erros.
	if Law.verdict(session.law.records, Student.state_id()).approved:
		finish(_report("nao_concluido", ["Você saiu antes do fim do percurso."]))
	else:
		finish(_report("reprovado", ["Você saiu antes do fim, mas já tinha passado do limite de pontos."]))


func _comments() -> Array:
	var out: Array = []
	if not parking.is_empty():
		out.append("Estacionamento final correto." if parking.ids.is_empty() else " ".join(parking.tips))
	if _stalls > 0:
		out.append("O motor morreu %d vez%s. Isso não é infração, mas mostra falta de controle da embreagem." % [_stalls, "es" if _stalls > 1 else ""])
	if session.law.records.is_empty():
		out.append("Percurso sem nenhuma infração.")
	return out


func _report(result: String, comments: Array) -> Dictionary:
	var r := session.base_report()
	var vd := Law.verdict(session.law.records, Student.state_id())
	r.result = result
	r.points = vd.points
	r.max_points = vd.max
	r.comments = comments
	r.official = official
	if result != "nao_concluido" and result != "reagendado":
		r.score = clampi(100 - vd.points * 5, 0, 100)
	return r


func hud_state() -> Dictionary:
	var out := {"title": "Exame de direção" if official else "Simulado", "objective": _last_text, "detail": "",
		"progress": guide.progress() if phase >= Phase.DRIVE else 0.0, "coach": not official, "marker": null,
		"points": -1, "max_points": Law.max_points(Student.state_id()), "timer": -1, "step": 0, "steps": 0}
	if not official:
		out.points = session.law.points()
		if phase == Phase.PARK and not spot.is_empty():
			out.marker = spot.pos
	return out
