extends Node
## Efeitos sonoros. Quem quer som chama por id ou apelido (data/sounds.json):
## `ui(nome)` na interface, `at(nome, posição)` no mundo. Tudo sai por vozes
## reaproveitadas, sem criar nó durante a partida.

const VOICES := 20
const VOICES_LOW := 12
const FLAT_VOICES := 6
const UI_VOICES := 4
## Quem está abaixo disto (dB) não gasta voz.
const QUIET_DB := -38.0

var library: SoundLibrary
var pool: VoicePool
var _flat: Array[AudioStreamPlayer] = []
var _ui: Array[AudioStreamPlayer] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioBuses.setup()
	Settings.changed.connect(func(key: String) -> void:
		if key.begins_with("audio/"):
			AudioBuses.apply_all())
	library = SoundLibrary.new()
	# Pausar a partida cala o mundo; a interface segue.
	var world := Node.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	pool = VoicePool.new()
	pool.name = "Pool"
	world.add_child(pool)
	pool.setup(VOICES_LOW if Quality.preset == "low" else VOICES)
	for i in FLAT_VOICES:
		_flat.append(_player(world, &"SFX"))
	for i in UI_VOICES:
		_ui.append(_player(self, &"UI"))


## Carrega aos poucos, para a abertura do jogo não travar.
func _process(_delta: float) -> void:
	if not library.load_some(3):
		set_process(false)


# --- API ----------------------------------------------------------------------

## Som da interface, mesmo com o jogo pausado.
func ui(sound: StringName, volume_db := 0.0) -> void:
	_play_flat(_ui, sound, volume_db, 1.0)


## Som no mundo. Longe demais para se ouvir, nem começa.
func at(sound: StringName, pos: Vector3, volume_db := 0.0, pitch := 1.0) -> void:
	var def := library.get_def(String(sound))
	if def.is_empty() or volume_db < QUIET_DB:
		return
	var reach := float(def.get("reach", 60.0))
	var ear := get_viewport().get_camera_3d()
	if ear and ear.global_position.distance_squared_to(pos) > reach * reach:
		return
	if library.take_turn(def):
		pool.play(library.pick(def), pos, linear_to_db(float(def.get("volume", 1.0))) + volume_db,
			pitch * library.pitch_for(def), AudioBuses.STREET, reach, int(def.get("priority", 1)))


## Som sem posição, colado ao ouvido: painel, cinto, alavanca.
func flat(sound: StringName, volume_db := 0.0, pitch := 1.0) -> void:
	_play_flat(_flat, sound, volume_db, pitch)


## Batida do veículo do jogador: o tipo do obstáculo escolhe o timbre e a
## velocidade (m/s) escolhe leve, média ou forte.
func crash(kind: StringName, speed: float, pos: Vector3) -> void:
	var db := lerpf(-14.0, 0.0, clampf(speed / 9.0, 0.0, 1.0))
	match kind:
		&"ped":
			at(&"corpo", pos, db)
			return
		&"prop":
			at(&"plastico" if speed < 6.0 else &"lataria_leve", pos, db)
			return
		&"world":
			at(&"concreto", pos, db)
	if speed < 3.0:
		at(&"lataria_leve", pos, db)
	elif speed < 9.0:
		at(&"lataria_media", pos, db)
	else:
		at(&"lataria_forte", pos, db)
		at(&"vidro", pos, -4.0)
	if speed > 5.0:
		at(&"peca_solta", pos, db - 3.0)


## Corta o que sobrou da partida (fim de sessão, troca de tela).
func stop_world() -> void:
	pool.stop_all()
	for p in _flat:
		p.stop()


# --- Interno ------------------------------------------------------------------

func _play_flat(players: Array[AudioStreamPlayer], sound: StringName, volume_db: float, pitch: float) -> void:
	var def := library.get_def(String(sound))
	if def.is_empty() or not library.take_turn(def):
		return
	var p := _free_voice(players)
	p.stream = library.pick(def)
	p.volume_db = linear_to_db(float(def.get("volume", 1.0))) + volume_db
	p.pitch_scale = pitch * library.pitch_for(def)
	p.play()


func _free_voice(players: Array[AudioStreamPlayer]) -> AudioStreamPlayer:
	for p in players:
		if not p.playing:
			return p
	# Todas ocupadas: a mais antiga vai para o fim da fila e recomeça.
	var oldest: AudioStreamPlayer = players.pop_front()
	players.append(oldest)
	return oldest


func _player(parent: Node, bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	parent.add_child(p)
	return p
