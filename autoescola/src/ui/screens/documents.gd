extends Page
## Documentos conquistados: cartões do jogo, que não imitam o documento oficial.

func title() -> String:
	return "Documentos"


func tone() -> Color:
	return Ui.BLUE


func compose() -> void:
	var c := roll(whole(Ui.col(12)), 14)
	var any := false
	for id: String in NextStep.enrolled():
		if Student.licensed(id):
			any = true
			c.add_child(LicenseCard.make(id))
	var bad := Student.permit_breaches()
	if not bad.is_empty():
		notice(c, "Você cometeu %s no modo livre durante a Permissão. De verdade, confirmada a infração, a CNH seria cancelada e o processo recomeçaria (Res. 1.020, arts. 49 e 51). O jogo só avisa." % Fmt.count(bad.size(), "infração impeditiva", "infrações impeditivas"))
	if any:
		c.add_child(Ui.para("Cartões fictícios, desenhados para o jogo. Não têm valor legal nem reproduzem o documento oficial.", Ui.T_NOTE + 1, Ui.MUTED))
	else:
		nothing_yet(c, "Você ainda não tem documento. A Permissão para Dirigir sai quando você é aprovado no exame de direção.", "Ver as etapas", go.bind("school"))
	var log := card(c, 6)
	log.add_child(Ui.title("Gastos simulados"))
	_line(log, "Taxas de exame", Fmt.money(float(Student.d.spent)))
	_line(log, "Multas no modo livre", Fmt.money(float(Student.d.fines)))
	log.add_child(Ui.para("Valores do jogo, sem relação com a tabela de um DETRAN. As multas seguem o CTB, art. 258.", Ui.T_NOTE, Ui.MUTED))


func _line(parent: Control, what: String, value: String) -> void:
	var r := Ui.row()
	parent.add_child(r)
	r.add_child(Ui.para(what))
	r.add_child(Ui.label(value))
