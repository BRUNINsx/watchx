class_name ToolExplode
extends SandboxTool
## Explosão no ponto da mira. Desfazer devolve as peças para onde estavam.

const SIZES := [["Média", "media"], ["Grande", "grande"], ["Pequena", "pequena"]]

var size := 0


func _init() -> void:
	id = "explode"
	title = "Explosão"
	icon = "explode"
	hint = "Bum no ponto da mira"


func primary_label() -> String:
	return "Explodir"


func actions() -> Array[Dictionary]:
	return [{"id": "size", "icon": "power", "label": SIZES[size][0]}]


func action(_action_id: String, pressed: bool) -> void:
	if pressed:
		size = (size + 1) % SIZES.size()
		changed.emit()


func primary_pressed() -> void:
	if not mode.aim.hit:
		say("Aponte para um lugar")
		return
	var at := mode.aim.position + mode.aim.normal * 0.2
	var hit: Array[Node3D] = []
	for e: Node3D in mode.physics.in_blast(at, SIZES[size][1]):
		if e != mode.game.player:
			hit.append(e)
	mode.undo.begin("Explosão", mode.world.uids_of(hit))
	mode.physics.explode(at, SIZES[size][1])
	mode.undo.commit()
	mode.touch()
	Controls.vibrate(40)
