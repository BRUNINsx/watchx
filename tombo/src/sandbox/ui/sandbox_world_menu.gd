class_name SandboxWorldMenu
extends SandboxDrawer
## Gaveta do mundo: gravidade, tempo, ocupação e limpeza.

var _stats: Label


func _init() -> void:
	title = "Mundo"


func _build() -> void:
	body.add_child(heading("Gravidade"))
	body.add_child(make_choice([["normal", "Normal"], ["lua", "Lua"], ["zero", "Zero"]], mode.physics.gravity,
			func(id: String) -> void: _change(mode.physics.set_gravity.bind(id))))
	body.add_child(heading("Tempo"))
	body.add_child(make_choice([["normal", "Normal"], ["lento", "Câmera lenta"], ["matrix", "Quase parado"]], mode.physics.time,
			func(id: String) -> void: _change(mode.physics.set_time.bind(id))))
	body.add_child(heading("Cena"))
	_stats = UiKit.label("", 20, UiKit.PAPER)
	body.add_child(_stats)
	_count()
	var thaw := make_button("thaw", "Descongelar tudo", Vector2(0, 64), SandboxButton.Look.CHIP)
	thaw.pressed.connect(func() -> void:
		ToolFreeze.thaw_all(mode)
		_count())
	body.add_child(thaw)
	body.add_child(make_risky("trash", "Limpar a cena inteira", Vector2(0, 64), func() -> void:
		mode.scene.start_over()
		close()))
	var note := UiKit.label("Limpar não tem desfazer, mas a cena atual fica guardada no salvamento automático.", 17, UiKit.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(note)


func _change(run: Callable) -> void:
	run.call()
	mode.touch()


func _count() -> void:
	var frozen := mode.world.entities().filter(SandboxItem.is_frozen).size()
	_stats.text = "%d de %d corpos\n%d de %d personagens\n%d ligações, %d congelados" % [mode.world.body_count(), Quality.body_limit(),
		mode.world.count("actor"), Quality.ragdoll_limit(), mode.links.all().size(), frozen]
