extends Node
## Ficha do aluno: cadastro, etapas de cada categoria, provas, aulas, infrações e
## calendário simulado. É o único lugar que diz o que está liberado.

const FILE := "aluno.json"
const VERSION := 1
const HISTORY_MAX := 200
const DAYS_PER_LESSON := 1
const DAYS_PER_EXAM := 3
const RETRY := 5.0                 ## s até repetir uma gravação que falhou.

## Etapas do processo (Res. 1.020, art. 12 e art. 52), na ordem.
const STEP_NAMES := {
	"requerimento": "Requerimento de habilitação",
	"teorico_curso": "Curso teórico",
	"biometria": "Coleta biométrica",
	"psicologica": "Avaliação psicológica",
	"medico": "Exame de aptidão física e mental",
	"toxicologico": "Exame toxicológico",
	"teorico_exame": "Exame teórico",
	"praticas": "Aulas práticas",
	"exame": "Exame de direção",
	"permissao": "Permissão para Dirigir",
	"cnh": "Documento com a nova categoria",
}
## Etapas de quem é uma pessoa só: num primeiro processo de A e B ao mesmo tempo,
## vale a coleta ou o exame já feito no outro.
const PERSONAL_STEPS := ["biometria", "psicologica", "medico", "toxicologico"]
## Resolvidas com um toque na recepção: o jogo não simula consulta nem laboratório.
const DESK_STEPS := ["requerimento", "biometria", "psicologica", "medico", "toxicologico"]

var d: Dictionary = {}
var _dirty := false


func _enter_tree() -> void:
	load_file()


func _blank() -> Dictionary:
	return {"version": VERSION, "created": false, "name": "", "state": "BR", "age": 18, "look": {}, "day": 0,
		"cats": {}, "history": [], "infractions": [], "spent": 0, "fines": 0.0,
		"stats": {"km": 0.0, "seconds": 0.0, "sessions": 0, "approved": 0, "failed": 0, "crashes": 0},
		"theory_read": [], "garage": {}, "running_exam": {}}


func load_file() -> void:
	d = _blank()
	var saved := Save.read_json(FILE)
	for k: String in saved:
		if d.has(k) and typeof(saved[k]) == typeof(d[k]) or (d.get(k) is int and saved[k] is float):
			d[k] = saved[k]
	d.stats.merge(_blank().stats)      # Gravação antiga pode não ter todos os contadores.
	d.day = int(d.day)


func save() -> void:
	if not _dirty:
		_dirty = true
		_flush.call_deferred()
	Events.student_changed.emit()


func _flush() -> void:
	_dirty = false
	if not Save.write_json(FILE, d) and is_inside_tree():
		# Sem espaço ou disco ocupado: a vaga anterior continua boa; tenta de novo.
		await get_tree().create_timer(RETRY).timeout
		save()


func reset() -> void:
	d = _blank()
	save()


# --- Cadastro ---------------------------------------------------------------------

func created() -> bool:
	return d.created


func create(student_name: String, state_id: String, age: int, look: Dictionary) -> void:
	d = _blank()
	d.created = true
	d.name = student_name.strip_edges().substr(0, 24)
	d.state = state_id
	d.age = maxi(age, 18)
	d.look = look
	save()


func state_id() -> String:
	return d.state


func age() -> int:
	return int(d.age) + int(d.day) / 365


# --- Categorias -------------------------------------------------------------------

## Ficha da categoria; {} se nunca se matriculou.
func cat(id: String) -> Dictionary:
	return d.cats.get(id, {})


func enrolled(id: String) -> bool:
	return d.cats.has(id)


func licensed(id: String) -> bool:
	return int(cat(id).get("licensed_day", -1)) >= 0


func any_license() -> bool:
	return d.cats.keys().any(func(c: String) -> bool: return licensed(c))


## {ok, reasons: [texto]}: pode abrir o processo desta categoria?
func can_enroll(id: String) -> Dictionary:
	var why: Array[String] = []
	if enrolled(id):
		return {"ok": false, "reasons": ["Você já está matriculado nesta categoria."]}
	var r := Law.requirement(id, d.state)
	if age() < int(r.min_age):
		why.append("Idade mínima de %d anos." % int(r.min_age))
	if r.has("any_of"):
		var ok := false
		var parts: Array[String] = []
		for q: Dictionary in r.any_of:
			var since := int(cat(q.cat).get("licensed_day", -1))
			ok = ok or (since >= 0 and int(d.day) - since >= int(q.days))
			parts.append("%d ano%s na categoria %s" % [int(q.days) / 365, "s" if int(q.days) > 365 else "", q.cat])
		if not ok:
			why.append("É preciso ter " + " ou ".join(parts) + ".")
	if r.has("max_gravissimas_12m"):
		var n := _recent_gravissimas()
		if n > int(r.max_gravissimas_12m):
			why.append("Você tem %d infrações gravíssimas nos últimos 12 meses (máximo: %d)." % [n, int(r.max_gravissimas_12m)])
	return {"ok": why.is_empty(), "reasons": why}


func _recent_gravissimas() -> int:
	var n := 0
	for i: Dictionary in d.infractions:
		if i.gravity == "gravissima" and i.get("licensed", false) and int(d.day) - int(i.day) < 365:
			n += 1
	return n


func enroll(id: String) -> bool:
	if not can_enroll(id).ok:
		return false
	d.cats[id] = {"process": _process_now(id), "steps": ["requerimento"], "minutes": 0, "lessons": {}, "theory_tries": 0, "exam_tries": 0,
		"theory_best": 0, "sims": 0, "licensed_day": -1, "definitive": false}
	save()
	return true


## Qual processo a lei manda para quem está nesta situação: mudança (C, D, E),
## adição (já tem Permissão ou CNH), autorização de ciclomotor ou primeira habilitação.
func _process_now(id: String) -> String:
	if Catalog.get_def("categories", id).process == "change":
		return "change"
	if not _held_cnh(id).is_empty():
		return "add"
	return "acc" if id == "ACC" else "first"


## Fica gravado na matrícula: ser aprovado em B não muda o processo de A em curso.
func process_kind(id: String) -> String:
	var c := cat(id)
	return _process_now(id) if c.is_empty() else String(c.get("process", Catalog.get_def("categories", id).process))


func process(id: String) -> Array:
	return Law.rules(d.state).process[process_kind(id)]


## Outras categorias da CNH ou da Permissão. A ACC sozinha não é CNH.
func _held_cnh(id: String) -> Array:
	return d.cats.keys().filter(func(o: String) -> bool: return o != id and o != "ACC" and licensed(o))


## [{id, title, done, open, info}] na ordem legal. `open`: é a etapa que falta agora.
func steps(id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var blocked := false
	for s: String in process(id):
		var done := step_done(id, s)
		out.append({"id": s, "title": STEP_NAMES[s], "done": done, "open": not done and not blocked,
			"info": _step_info(id, s)})
		blocked = blocked or not done
	return out


func step_done(id: String, step: String) -> bool:
	var c := cat(id)
	if c.is_empty():
		return false
	match step:
		"teorico_curso":
			return theory_course_done()
		"teorico_exame":
			# Quem já passou no teórico para A ou B não refaz ao adicionar a outra.
			return "teorico_exame" in c.steps or _theory_passed_elsewhere(id)
		"praticas":
			return int(c.minutes) >= Law.lesson_minutes(id, d.state)
		"exame":
			return licensed(id)
		"permissao", "cnh":
			return licensed(id)
	return step in c.steps or step in PERSONAL_STEPS and _done_elsewhere(id, step)


## Exame médico ainda válido se aproveita sempre (Res. 1.020, arts. 52, § 1º, e 62,
## parágrafo único). O resto, só entre dois primeiros processos.
func _done_elsewhere(id: String, step: String) -> bool:
	var fresh := process_kind(id) in ["first", "acc"]
	for other: String in d.cats:
		var o: Dictionary = d.cats[other]
		if other == id or step not in o.steps:
			continue
		if step == "medico":
			if o.has("medico_day") and int(d.day) - int(o.medico_day) < _medical_days():
				return true
		elif fresh and process_kind(other) in ["first", "acc"]:
			return true
	return false


func _medical_days() -> int:
	for band: Array in Law.rules(d.state).medical_years:
		if age() < int(band[0]):
			return int(band[1]) * 365
	return 0


func _theory_passed_elsewhere(id: String) -> bool:
	for other: String in d.cats:
		if other != id and "teorico_exame" in d.cats[other].steps:
			return true
	return false


func _step_info(id: String, step: String) -> String:
	var c := cat(id)
	match step:
		"teorico_curso":
			return "%d de %d módulos" % [d.theory_read.size(), Catalog.all("theory").size()]
		"praticas":
			var need := Law.lesson_minutes(id, d.state)
			return "Dispensada para ACC" if need == 0 else "%d de %d min simulados" % [int(c.get("minutes", 0)), need]
		"teorico_exame":
			return "Mínimo de %d acertos em %d" % [int(Law.theory(d.state).pass), int(Law.theory(d.state).questions)]
		"exame":
			return "Aprovação com até %d pontos" % Law.max_points(d.state)
	return ""


func current_step(id: String) -> String:
	for s in steps(id):
		if s.open:
			return s.id
	return ""


## Etapas de balcão (biometria, exames de saúde).
func do_desk_step(id: String, step: String) -> bool:
	if step not in DESK_STEPS or current_step(id) != step:
		return false
	d.cats[id].steps.append(step)
	if step == "medico":
		d.cats[id].medico_day = int(d.day)
	_pass(1)
	save()
	return true


# --- Teoria -----------------------------------------------------------------------

func mark_theory_read(module_id: String) -> void:
	if module_id not in d.theory_read:
		d.theory_read.append(module_id)
		save()


func theory_course_done() -> bool:
	var all := Catalog.ids("theory")
	return not all.is_empty() and all.all(func(m: String) -> bool: return m in d.theory_read)


func can_take_theory(id: String) -> bool:
	return current_step(id) == "teorico_exame"


func next_fee(id: String, kind: String) -> int:
	return Law.attempt_fee(kind, int(cat(id).get("theory_tries" if kind == "teorico" else "exam_tries", 0)) + 1, d.state)


## Resultado do exame teórico oficial simulado. Devolve true se aprovou.
func record_theory(id: String, right: int, total: int, wrong_ids: Array) -> bool:
	var c: Dictionary = d.cats[id]
	d.spent += next_fee(id, "teorico")
	c.theory_tries = int(c.theory_tries) + 1
	c.theory_best = maxi(int(c.theory_best), right)
	var ok := right >= int(Law.theory(d.state).pass)
	if ok:
		c.steps.append("teorico_exame")
	_pass(DAYS_PER_EXAM)
	_push_history({"kind": "teorico", "cat": id, "result": "aprovado" if ok else "reprovado", "right": right,
		"total": total, "wrong": wrong_ids})
	save()
	return ok


# --- Prática ----------------------------------------------------------------------

func lessons_for(id: String) -> Array[Dictionary]:
	return Catalog.all("lessons").filter(func(l: Dictionary) -> bool: return id in l.cats)


## {best: 0..100, times, passed}
func lesson_state(id: String, lesson_id: String) -> Dictionary:
	return cat(id).get("lessons", {}).get(lesson_id, {"best": 0, "times": 0, "passed": false})


## Uma aula abre quando a anterior da mesma categoria foi concluída.
func lesson_open(id: String, lesson_id: String) -> bool:
	if not enrolled(id):
		return false
	var step := current_step(id)
	if step not in ["praticas", "exame", ""]:
		return false
	for l in lessons_for(id):
		if l.id == lesson_id:
			return true
		if not l.get("optional", false) and not lesson_state(id, l.id).passed:
			return false
	return false


## Aulas que treinam os erros recentes desta categoria, da mais útil para a menos.
func suggestions(id: String, max_count := 3) -> Array[Dictionary]:
	var errors := {}
	var seen := 0
	for h: Dictionary in d.history:
		if h.get("cat", "") != id or not h.has("infractions"):
			continue
		for i: Dictionary in h.infractions:
			errors[i.id] = int(errors.get(i.id, 0)) + int(i.weight)
		seen += 1
		if seen >= 5:
			break
	return lessons_against(id, errors, max_count)


## Aulas da categoria que treinam estas faltas ({id: peso}), da mais útil para a menos.
func lessons_against(id: String, errors: Dictionary, max_count := 3) -> Array[Dictionary]:
	var score := {}
	for error: String in errors:
		for l: Dictionary in _lessons_for_error(id, error):
			score[l.id] = int(score.get(l.id, 0)) + int(errors[error])
	var out := lessons_for(id).filter(func(l: Dictionary) -> bool: return score.has(l.id))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return score[a.id] > score[b.id])
	return out.slice(0, max_count)


## Falta sem aula própria nesta categoria: as de estacionamento (art. 181) vão para as
## aulas de vaga; as outras, para as aulas na rua, onde a situação aparece.
func _lessons_for_error(id: String, error: String) -> Array:
	var all := lessons_for(id)
	var own := all.filter(func(l: Dictionary) -> bool: return error in l.get("trains", []))
	if own.is_empty() and error.begins_with("181_"):
		own = all.filter(func(l: Dictionary) -> bool:
			return l.get("trains", []).any(func(t: String) -> bool: return t.begins_with("181_")))
	return own if not own.is_empty() else all.filter(func(l: Dictionary) -> bool: return l.get("map", "") == "cidade")


func can_simulate(id: String) -> bool:
	return enrolled(id) and current_step(id) in ["praticas", "exame", ""] and int(cat(id).get("minutes", 0)) >= Law.lesson_minutes(id, d.state) / 2


## {ok, reasons}: exame de direção liberado? Depois de reprovar, é preciso
## treinar: concluir uma aula ou um simulado antes de marcar de novo.
func can_take_exam(id: String) -> Dictionary:
	var why: Array[String] = []
	if licensed(id):
		return {"ok": false, "reasons": ["Você já foi aprovado nesta categoria."]}
	for s in steps(id):
		if s.id == "exame":
			break
		if not s.done:
			why.append("Falta: %s." % String(s.title).to_lower())
	if not enrolled(id):
		why = ["Faça a matrícula na categoria."]
	elif bool(cat(id).get("needs_training", false)):
		why.append("Refaça uma aula ou um simulado antes de marcar nova prova.")
	var limit := int(Law.practical(d.state).max_attempts)
	if limit > 0 and int(cat(id).get("exam_tries", 0)) >= limit:
		why.append("Limite de tentativas deste perfil atingido.")
	return {"ok": why.is_empty(), "reasons": why}


## Guarda o relatório de qualquer sessão de direção (formato em ARQUITETURA.md).
func record_session(r: Dictionary) -> void:
	var st: Dictionary = d.stats
	st.km += float(r.get("km", 0))
	st.seconds += float(r.get("seconds", 0))
	st.sessions += 1
	st.crashes += int(r.get("crashes", 0))
	var id: String = r.get("cat", "")
	var c: Dictionary = d.cats.get(id, {})
	for i: Dictionary in r.get("infractions", []):
		d.infractions.append({"id": i.id, "gravity": i.gravity, "day": int(d.day), "kind": r.kind, "licensed": r.kind == "livre" and licensed(id) and _public_road(r)})
	while d.infractions.size() > HISTORY_MAX * 3:
		d.infractions.pop_front()
	match String(r.kind):
		"aula":
			if not c.is_empty():
				var s: Dictionary = lesson_state(id, r.lesson).duplicate()
				s.times = int(s.times) + 1
				s.best = maxi(int(s.best), int(r.get("score", 0)))
				if r.result == "concluida":
					s.passed = true
					c.minutes = int(c.minutes) + int(Catalog.get_def("lessons", r.lesson).get("minutes", 20))
					c.needs_training = false
				c.lessons[r.lesson] = s
			_pass(DAYS_PER_LESSON)
		"simulado":
			if not c.is_empty() and r.result != "nao_concluido":
				c.sims = int(c.sims) + 1
				c.needs_training = false
			_pass(DAYS_PER_LESSON)
		"exame":
			if not c.is_empty():
				_record_exam(id, c, r)
			_pass(DAYS_PER_EXAM)
		"livre":
			for i: Dictionary in r.get("infractions", []):
				d.fines += Law.fine(i.id)
	_push_history(r)
	save()


func _record_exam(id: String, c: Dictionary, r: Dictionary) -> void:
	if r.result == "reagendado":
		return                          # Chuva forte: remarca sem custo e sem contar tentativa.
	d.spent += next_fee(id, "exame")
	c.exam_tries = int(c.exam_tries) + 1
	if r.result == "aprovado":
		c.licensed_day = int(d.day)
		_issue(id, c)
		d.stats.approved += 1
	elif r.result in ["reprovado", "nao_concluido"]:
		c.needs_training = true
		d.stats.failed += 1


## Documento da nova categoria. Mudança para C, D ou E já sai como CNH (art. 61). Na
## adição, quem tem CNH recebe CNH; quem está na Permissão recebe outra com a mesma
## validade da anterior (art. 65, § 3º).
func _issue(id: String, c: Dictionary) -> void:
	c.permit_day = int(c.licensed_day)
	c.definitive = process_kind(id) == "change"
	for other: String in _held_cnh(id):
		var o: Dictionary = d.cats[other]
		c.definitive = c.definitive or bool(o.definitive)
		c.permit_day = mini(int(c.permit_day), int(o.get("permit_day", o.licensed_day)))
	_ripen()


func _public_road(r: Dictionary) -> bool:
	return bool(Catalog.get_def("maps", r.get("map", "")).get("traffic", true))


## Prova oficial em andamento, para o caso de o aparelho fechar o jogo. {} limpa.
func hold_exam(r: Dictionary) -> void:
	if d.running_exam.is_empty() and r.is_empty():
		return
	d.running_exam = r
	save()


## Ao abrir o jogo: registra a prova que ficou pela metade e devolve o relatório.
func settle_exam() -> Dictionary:
	var r: Dictionary = d.running_exam
	if not r.is_empty():
		d.running_exam = {}
		record_session(r)
	return r


func _push_history(r: Dictionary) -> void:
	var e := r.duplicate(true)
	e.day = int(d.day)
	d.history.push_front(e)
	if d.history.size() > HISTORY_MAX:
		d.history.resize(HISTORY_MAX)


## Notas (0..100) das últimas sessões avaliadas, da mais antiga para a mais nova.
func evolution(id := "", count := 20) -> Array[float]:
	var out: Array[float] = []
	for h: Dictionary in d.history:
		if out.size() >= count:
			break
		if h.has("score") and (id.is_empty() or h.get("cat", "") == id):
			out.push_front(float(h.score))
	return out


# --- Calendário -------------------------------------------------------------------

## Tempo passa no jogo só quando o jogador pede ou faz uma atividade: serve para
## cumprir a Permissão de um ano e a carência das categorias C, D e E.
func advance(days: int) -> void:
	_pass(days)
	save()


func _pass(days: int) -> void:
	d.day += days
	_ripen()


## Um ano de Permissão vira documento definitivo, sem pedido (Res. 1.020, art. 50).
func _ripen() -> void:
	for id: String in d.cats:
		var c: Dictionary = d.cats[id]
		if int(c.licensed_day) >= 0 and not c.definitive and int(d.day) >= permit_until(id):
			c.definitive = true


## Dia em que a Permissão desta categoria vence.
func permit_until(id: String) -> int:
	var c := cat(id)
	return int(c.get("permit_day", c.get("licensed_day", 0))) + int(Law.rules(d.state).permit_days)


## Infrações no modo livre que, durante a Permissão, custariam a CNH: grave,
## gravíssima ou mais de uma média (Res. 1.020, arts. 49 e 51). O jogo só avisa.
func permit_breaches() -> Array:
	var ends := -1                  # O documento é um só: a Permissão mais antiga manda.
	for id: String in d.cats:
		if licensed(id):
			ends = permit_until(id) if ends < 0 else mini(ends, permit_until(id))
	var seen: Array = d.infractions.filter(func(i: Dictionary) -> bool: return i.get("licensed", false) and int(i.day) < ends)
	var medium := seen.filter(func(i: Dictionary) -> bool: return i.gravity == "media")
	var out := seen.filter(func(i: Dictionary) -> bool: return i.gravity in ["grave", "gravissima"])
	return out + medium if medium.size() > 1 else out


# --- Veículos ---------------------------------------------------------------------

## No modo livre o aluno usa os veículos das categorias em que está matriculado;
## sem matrícula nenhuma, os da autoescola ficam na pista fechada.
func vehicle_unlocked(vehicle_id: String) -> bool:
	var v := Catalog.get_def("vehicles", vehicle_id)
	if v.is_empty():
		return false
	if v.get("school", false):
		return enrolled(v.cat) or licensed(v.cat)
	return licensed(v.cat) or (v.cat == "ACC" and licensed("A")) or (v.cat in ["B", "C"] and licensed("D")) or (v.cat == "B" and licensed("C"))


## Cor, rodas e acessórios escolhidos na garagem.
func garage(vehicle_id: String) -> Dictionary:
	return d.garage.get(vehicle_id, {})


func set_garage(vehicle_id: String, look: Dictionary) -> void:
	d.garage[vehicle_id] = look
	save()
