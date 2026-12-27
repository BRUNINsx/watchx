class_name SessionMode
extends Node
## Regra de uma sessão. O HUD lê `hud_state()` a cada quadro e mostra `dialog`.

## {id, who, title, text, buttons: [{id, label, primary?}], facts?: [[nome, valor]]}
## O HUD mostra a caixa, pausa a direção e chama `answer(id, botão)`.
signal dialog(box: Dictionary)
signal finished(report: Dictionary)

var session: Session
var ended := false


func setup(s: Session) -> void:
	session = s


func start() -> void:
	pass


## {title, objective, detail, progress (0..1 ou -1), step, steps,
##  marker (Vector3 ou null: ponto a mostrar no mundo), coach (bool: pode dar dica),
##  points (ou -1), max_points, timer (s restantes ou -1)}
func hud_state() -> Dictionary:
	return {}


func answer(_box_id: String, _button: String) -> void:
	pass


## Instrutor ou examinador fala: legenda, voz e registro.
func say(who: StringName, text: String) -> void:
	Events.said.emit(who, text)
	Voice.speak(who, text)


## O jogador pediu para sair pela pausa.
func quit() -> void:
	ended = true
	Game.finish_session({})


func finish(report: Dictionary) -> void:
	if ended:
		return
	ended = true
	session.running = false
	finished.emit(report)
	if not session.config.get("detached", false):   # Testes sobem a sessão sem o jogo em volta.
		Game.finish_session(report)
