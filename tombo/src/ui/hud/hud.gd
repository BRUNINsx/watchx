class_name Hud
extends Control
## Tela da partida. Monta as peças, troca os controles conforme quem o jogador
## comanda (corpo, veículo ou câmera) e hospeda o painel do modo.

const SLOW_TICK := 0.1

var game: Gameplay
var pads: TouchPads
var wheel: EmoteWheel
var pause_menu: PauseMenu
var result: ResultScreen
var panel_layer: Control

var _look: LookArea
var _info: HudInfo
var _numbers: ImpactNumbers
var _pads_wanted := true
var _tick := 0.0


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_look = LookArea.new()
	add_child(_look)
	add_child(SpeechBubbles.new())
	_numbers = ImpactNumbers.new()
	add_child(_numbers)
	var bare := SafeArea.new(Vector2.ZERO)
	add_child(bare)
	pads = TouchPads.new()
	bare.add_child(pads)
	var framed := SafeArea.new(Vector2(22, 16))
	add_child(framed)
	_info = HudInfo.new()
	framed.add_child(_info)
	panel_layer = _layer("ModePanel", bare)
	bare.move_child(panel_layer, -1)
	wheel = EmoteWheel.new()
	add_child(wheel)
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	result = ResultScreen.new()
	add_child(result)
	wheel.toggled.connect(func(_open: bool) -> void: _sync_pads())
	result.visibility_changed.connect(_sync_pads)
	Events.control_target_changed.connect(_on_target)
	Events.interact_prompt.connect(_on_prompt)
	Game.pause_changed.connect(func(_p: bool) -> void: pads.reset())


func _layer(n: String, parent: Control) -> Control:
	var c := Control.new()
	c.name = n
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


## Chamado pelo Gameplay antes da partida começar.
func bind(gameplay: Gameplay) -> void:
	game = gameplay
	_info.bind(gameplay)
	_numbers.game = gameplay
	wheel.game = gameplay
	var panel := gameplay.mode.make_hud_panel()
	if panel:
		panel_layer.add_child(panel)
		panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	gameplay.restarted.connect(func() -> void:
		pads.reset()
		result.hide())
	_on_target(gameplay.control_target)


## O modo esconde os controles enquanto abre algo que cobre a tela.
func set_pads_visible(on: bool) -> void:
	_pads_wanted = on
	_info.left.visible = on
	_sync_pads()


func _sync_pads() -> void:
	var on := _pads_wanted and not wheel.is_open() and not result.visible
	(pads.get_parent() as Control).visible = true
	pads.visible = on and not Controls.using_gamepad
	if not on:
		pads.reset()


func _on_target(target: Node3D) -> void:
	pads.use("car" if target is Vehicle else ("actor" if target is Actor else "fly"))
	_info.set_target(target)
	wheel.close()


func _on_prompt(text: String) -> void:
	pads.set_prompt(text)
	_info.set_prompt(text)


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0 or game == null:
		return
	_tick = SLOW_TICK
	var fallen := is_instance_valid(game.player) and game.player.mode == Actor.Mode.RAGDOLL
	pads.set_down(fallen)
	_info.slow_tick(fallen)


func _input(event: InputEvent) -> void:
	UiKit.track_navigation(event)
