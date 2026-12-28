extends Page
## Fontes legais, versão das regras, simplificações e créditos.

func title() -> String:
	return "Legislação e créditos"


func tone() -> Color:
	return Ui.BLUE


func compose() -> void:
	var c := roll(whole(Ui.col()), 12)
	var law := card(c, 8)
	law.add_child(Ui.title("Fontes legais"))
	for k: String in Law.sources():
		law.add_child(Ui.para(Law.sources()[k]))
	law.add_child(Ui.para("Versão das regras: %s." % Law.version(), Ui.T_BODY, Ui.BLACK, 700))
	var st := card(c, 8)
	var state := Law.state(Student.state_id())
	st.add_child(Ui.title("Seu estado"))
	st.add_child(Ui.para("%s (%s). %s" % [state.name, state.organ, Law.state_note(state.id)]))
	var sim := card(c, 8)
	sim.add_child(Ui.title("O que é simplificado"))
	for t: String in ["O jogo é um treino. Não substitui o curso, a aula com instrutor nem a consulta ao DETRAN.",
			"O tempo de aula é simulado: cada aula vale alguns minutos do curso.",
			"Biometria, avaliação psicológica e exames de saúde são resolvidos no balcão, sem conteúdo clínico.",
			"As taxas são valores do jogo. As questões teóricas são próprias, com o artigo citado.",
			"Depois de reprovar, o jogo pede um treino antes da nova prova. A lei permite tentar de novo no mesmo dia."]:
		sim.add_child(Ui.para(t))
	var cr := card(c, 8)
	cr.add_child(Ui.title("Créditos"))
	cr.add_child(Ui.para("Feito com Godot Engine %d.%d (licença MIT). Letra Overpass, de Red Hat e colaboradores (SIL Open Font License 1.1). Veículos, marcas e lugares são fictícios." % [Engine.get_version_info().major, Engine.get_version_info().minor]))
	c.add_child(Ui.para("Autoescola 3D, versão %s" % ProjectSettings.get_setting("application/config/version"), Ui.T_NOTE + 1, Ui.MUTED))
