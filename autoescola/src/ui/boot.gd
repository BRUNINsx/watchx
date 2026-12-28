extends Control
## Primeira imagem do jogo: uma placa de "bem-vindo", como as de entrada de cidade,
## enquanto a cena do menu carrega em segundo plano.

const HOLD := 0.6

var _shown := 0.0


func _ready() -> void:
	var made := Ui.panel(SignBox.make(Ui.GREEN, Ui.WHITE, 0, 26, 6), 4)
	made[0].set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(made[0])
	var words: BoxContainer = made[1]
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(Ui.centered(Ui.label("Bem-vindo à", Ui.T_HEAD, Ui.WHITE)))
	words.add_child(Ui.centered(Ui.title("Autoescola 3D", 96, Ui.WHITE)))
	words.add_child(Ui.centered(Ui.label("Simulador brasileiro de formação de condutores", 26, Ui.WHITE)))
	ResourceLoader.load_threaded_request(Game.MENU_SCENE)


func _process(delta: float) -> void:
	_shown += delta
	if _shown > HOLD and ResourceLoader.load_threaded_get_status(Game.MENU_SCENE) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		set_process(false)
		Game.goto_menu()
