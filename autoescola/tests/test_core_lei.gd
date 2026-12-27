extends TestBase
## Legislação como dado e etapas do aluno.

func t_pesos_da_resolucao() -> bool:
	var law := root.get_node("Law")
	check(law.weight("leve") == 1 and law.weight("media") == 2 and law.weight("grave") == 4 and law.weight("gravissima") == 6, "pesos 1, 2, 4 e 6")
	check(law.max_points("SP") == 10, "limite de 10 pontos")
	var g := [law.record("208_vermelho"), law.record("196")]
	check(law.verdict(g).points == 10 and law.verdict(g).approved, "10 pontos ainda aprova")
	g.append(law.record("169_porta"))
	check(not law.verdict(g).approved, "11 pontos reprova")
	return true


func t_infracoes_completas() -> bool:
	var law := root.get_node("Law")
	var bad := 0
	for i: Dictionary in law.infractions():
		if i.title == "" or i.why == "" or i.how == "" or not law.GRAVITY_NAMES.has(i.gravity) or i.cats.is_empty():
			bad += 1
	check(law.infractions().size() > 100 and bad == 0, "todas as infrações têm texto, gravidade e categoria")
	near(law.fine("218_III"), 880.41, 0.01, "multa de 218 III é três vezes a gravíssima")
	return true


func t_processo_do_aluno() -> bool:
	var st := root.get_node("Student")
	st.create("Aluno", "SP", 18, {})
	check(not st.can_enroll("C").ok and not st.can_enroll("E").ok, "C e E pedem tempo de habilitação")
	check(st.enroll("B"), "matrícula em B")
	check(not st.can_take_exam("B").ok, "exame fechado sem as etapas")
	st.d.cats.B.licensed_day = 0
	st.advance(366)
	check(st.can_enroll("C").ok, "um ano de B abre a C")
	check(st.can_enroll("D").reasons.size() == 2, "D pede 21 anos e dois anos de B")
	return true
