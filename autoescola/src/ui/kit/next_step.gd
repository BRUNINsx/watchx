class_name NextStep
extends RefCounted
## Responde "o que eu faço agora?": a categoria em andamento, a etapa que falta e
## qual tela resolve. O botão Iniciar e a recepção usam a mesma resposta.


## Categorias em que o aluno está matriculado, na ordem oficial.
static func enrolled() -> Array:
	return Catalog.ids("categories").filter(func(c: String) -> bool: return Student.enrolled(c))


## A matrícula mais recente ainda sem habilitação; senão, a última conquistada; senão "".
static func current_cat() -> String:
	var out := ""
	for id: String in Student.d.cats:
		if not Student.licensed(id):
			out = id
	if out.is_empty() and not Student.d.cats.is_empty():
		out = Student.d.cats.keys().back()
	return out


## {title, detail, button, screen, args}
static func of(cat: String) -> Dictionary:
	if cat.is_empty():
		return _to("Matrícula", "Escolha a categoria e faça a matrícula na recepção.", "Ir à autoescola", "school")
	var step := Student.current_step(cat)
	var name: String = Student.STEP_NAMES.get(step, "")
	match step:
		"":
			return _to("Habilitação concluída", "Pratique no modo livre ou comece outra categoria.", "Ver as categorias", "school", {"cat": cat})
		"teorico_curso":
			for m in Catalog.all("theory"):
				if m.id not in Student.d.theory_read:
					return _to(name, "Próximo módulo: %s" % m.title, "Continuar o curso", "reader", {"module": m.id})
			return _to(name, "Leia os módulos do curso.", "Abrir aulas teóricas", "theory")
		"teorico_exame":
			var t := Law.theory(Student.state_id())
			return _to(name, "%d questões, %d minutos, mínimo de %d acertos." % [int(t.questions), int(t.minutes), int(t.pass)], "Fazer o exame teórico", "quiz", {"official": true, "cat": cat})
		"praticas":
			for l in Student.lessons_for(cat):
				if not Student.lesson_state(cat, l.id).passed:
					return _to(name, "Próxima aula: %s" % l.title, "Ir para a aula", "lessons", {"cat": cat, "lesson": l.id})
			return _to(name, "Complete a carga mínima repetindo aulas.", "Abrir aulas práticas", "lessons", {"cat": cat})
		"exame":
			if not Student.can_take_exam(cat).ok:
				return _to(name, "Treine antes de marcar uma nova prova.", "Voltar às aulas", "lessons", {"cat": cat})
			return _to(name, "Prova em via pública com o examinador ao lado.", "Marcar o exame", "practice", {"kind": "exame", "cat": cat})
	return _to(name, "Resolvida no balcão da recepção.", "Ir à recepção", "school", {"cat": cat})


static func _to(title: String, detail: String, button: String, screen: String, args := {}) -> Dictionary:
	return {"title": title, "detail": detail, "button": button, "screen": screen, "args": args}


## Todos os módulos já lidos e aulas cumpridas não tiram o aluno do caminho: quantas etapas ficaram para trás.
static func progress(cat: String) -> Vector2i:
	var done := 0
	var all := Student.steps(cat)
	for s in all:
		done += int(s.done)
	return Vector2i(done, all.size())
