class_name ExamJournal
extends Node
## Diário da prova oficial: guarda na ficha do aluno como o exame está, a cada
## falta anotada. Se o aparelho fechar o jogo no meio, a próxima abertura dá o
## destino certo à prova em vez de fingir que ela não existiu.

var session: Session
var _open := false


func setup(s: Session) -> void:
	session = s
	name = "ExamJournal"
	s.add_child(self)
	s.mode.dialog.connect(_on_dialog)
	Events.infraction.connect(func(_r: Dictionary) -> void: _note())


func _process(_delta: float) -> void:
	# A prova só existe depois do "Estou pronto", quando a fiscalização liga;
	# enquanto a tela clareia a sessão ainda não corre.
	if not _open and session.running and session.law.enabled:
		_open = true
		_note()


## Interrompida pelo aparelho: quem já tinha estourado o limite reprova, como quem
## desiste pela pausa; os demais remarcam, porque a culpa não é do candidato.
func _note() -> void:
	if not _open or session.mode.ended:
		return
	if Law.verdict(session.law.records, Student.state_id()).approved:
		_write("reagendado", "O jogo fechou no meio do exame. A prova foi remarcada, sem custo e sem contar como tentativa.")
	else:
		_write("reprovado", "O jogo fechou no meio do exame, mas você já tinha passado do limite de pontos.")


## O resultado já está decidido quando a última caixa aparece.
func _on_dialog(box: Dictionary) -> void:
	match String(box.get("id", "")):
		"fim":
			_write("aprovado" if Law.verdict(session.law.records, Student.state_id()).approved else "reprovado", "O jogo fechou depois do fim do percurso. O resultado é o que a comissão anotou.")
			_open = false
		"parou":
			_write("nao_concluido", box.text)
			_open = false


func _write(result: String, why: String) -> void:
	var r := session.base_report()
	var vd := Law.verdict(session.law.records, Student.state_id())
	r.merge({"result": result, "points": vd.points, "max_points": vd.max, "official": true, "comments": [why]}, true)
	if result in ["aprovado", "reprovado"]:
		r.score = clampi(100 - int(vd.points) * 5, 0, 100)
	Student.hold_exam(r)
