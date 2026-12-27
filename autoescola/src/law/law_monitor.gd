class_name LawMonitor
extends Node
## Fiscaliza o veículo do jogador e registra infrações (em construção).

var session: Session
var records: Array[Dictionary] = []


func setup(s: Session) -> void:
	session = s


func commit(id: String, note := "") -> void:
	var r := Law.record(id, note, Student.state_id())
	r.time = session.elapsed
	records.append(r)
	Events.infraction.emit(r)
