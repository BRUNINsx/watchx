extends Node
## Áudio do jogo. Quem quer som chama por id (data/sounds.json); batidas chegam
## sozinhas por `Events.impact`. Tudo sai por vozes reaproveitadas.

const VOICES := 24
const VOICES_LOW := 14
const FLAT_VOICES := 8
## Batida mais fraca que isto passa pelo barramento abafado.
const SOFT_BELOW := 0.42
const QUIET_DB := -15.0
const SURFACE_FALLBACK := "concrete"
const SURFACES := {
	"asfalto": "asphalt", "concreto": "concrete", "terra": "dirt", "grama": "grass", "areia": "sand", "madeira": "wood",
	"telha": "tile", "neve": "snow", "gelo": "ice", "glass": "tile", "plastic": "wood", "rubber": "dirt", "mud": "dirt", "": "concrete",
}

## Alguém pisou: quem desenha poeira e pegada acompanha o som.
signal stepped(surface: String, pos: Vector3, loud: float)

## Som de fundo e música de cada mapa. Mapa sem música fica só com o ambiente.
const AMBIENCE := {"sertao": "vento_deserto", "serra_gelada": "vento_neve", "arena": "torcida"}
const DEFAULT_AMBIENCE := "cidade"
const MAP_MUSIC := {"sertao": "sertao", "serra_gelada": "serra_gelada", "arena": "arena"}
## Pontos numa tacada que levantam a arquibancada.
const CHEER_POINTS := 700

var library: SoundLibrary
var pool: VoicePool

var _flat: Array[AudioStreamPlayer] = []
var _ui: Array[AudioStreamPlayer] = []
var _music: MusicPlayer
var _ambience: MusicPlayer
var _impacts := ImpactSounds.new()
var _ears: EarRing
var _menu_music := false      # já começou nesta visita ao menu
var _stars := 0
var _last_star := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioBuses.setup()
	Settings.changed.connect(func(key: String) -> void:
		if key.begins_with("audio/"):
			AudioBuses.apply_all())
	library = SoundLibrary.new()
	# Pausar a partida cala o mundo; menu e música seguem.
	var world := Node.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	pool = VoicePool.new()
	pool.name = "Pool"
	world.add_child(pool)
	pool.setup(VOICES_LOW if Quality.preset == "low" else VOICES)
	for i in FLAT_VOICES:
		_flat.append(_flat_player(world, &"SFX"))
	for i in 5:
		_ui.append(_flat_player(self, &"UI"))
	_music = MusicPlayer.new()
	add_child(_music)
	_music.setup(&"Music")
	_ambience = MusicPlayer.new()
	world.add_child(_ambience)
	_ambience.setup(&"SFX")
	world.add_child(PlayerAudio.new())
	Events.impact.connect(_on_impact)
	Events.body_damaged.connect(_on_body_damaged)
	Events.score_event.connect(_on_score)
	_ears = EarRing.new()
	world.add_child(_ears)
	Events.control_target_changed.connect(func(_t: Node3D) -> void: _enter_match())


func _process(_delta: float) -> void:
	if library.load_some(4):
		return
	if Game.is_playing():
		return
	if _ambience.current != "":
		_ambience.play("", null, 0.0)
		pool.stop_all()
	if Game.mode == Game.Mode.MENU and not _menu_music:
		_menu_music = true
		music("menu")


func _physics_process(_delta: float) -> void:
	_impacts.flush()


# --- API ----------------------------------------------------------------------

## Som sem posição (2D). `volume` 0..1.
func play(id: String, volume := 1.0, pitch := 1.0) -> void:
	_play_flat(_flat, id, volume, pitch)


## Som no mundo. `intensity` 0..1 muda volume e, embaixo, abafa o timbre.
func play_3d(id: String, pos: Vector3, intensity := 1.0, pitch := 1.0) -> void:
	if id.begins_with("passo_"):
		stepped.emit(id.trim_prefix("passo_"), pos, intensity)
	var def := library.get_def(id)
	if def.is_empty() or intensity <= 0.02:
		return
	var reach := float(def.get("reach", 60.0))
	# Fraco morre antes: não vale gastar voz com o que ninguém ouve.
	var audible := reach * (0.35 + 0.65 * clampf(intensity, 0.0, 1.0))
	var ear := _ear()
	if ear != null and ear.global_position.distance_squared_to(pos) > audible * audible:
		return
	if not library.take_turn(def):
		return
	var k := clampf(intensity, 0.0, 1.0)
	var db := linear_to_db(float(def.get("volume", 1.0))) + lerpf(QUIET_DB, 0.0, pow(k, 0.7)) + randf_range(-1.0, 0.0)
	var bus: StringName = AudioBuses.SOFT if k < SOFT_BELOW else &"SFX"
	pool.play(library.pick(def), pos, db, pitch * library.pitch_for(def) * lerpf(0.94, 1.0, k), bus, reach, int(def.get("priority", 1)))


func ui(id := "ui_tap") -> void:
	if id == "ui_star":
		# Uma atrás da outra sobem de tom: 1ª, 2ª, 3ª.
		var now := Time.get_ticks_msec()
		_stars = _stars % 3 + 1 if now - _last_star < 2000 else 1
		_last_star = now
		star(_stars)
		return
	_play_flat(_ui, id, 1.0, 1.0)


## Estrela 1, 2 ou 3 do resultado: cada uma toca mais aguda.
func star(index: int) -> void:
	var def := library.get_def("ui_star")
	_start(_free(_ui), library.stream_at(def, index - 1), float(def.volume), 1.0)


## Troca a música com fusão. "" silencia.
func music(id: String) -> void:
	if id.is_empty():
		_music.play("", null, 0.0)
		return
	var def := library.get_def(id)
	if not def.is_empty():
		_music.play(def.id, library.stream_at(def, 0), float(def.volume))


func current_music() -> String:
	return _music.current


## Passo ou pouso na superfície dada (nome do contrato, em inglês ou português).
func footstep(surface: StringName, pos: Vector3, intensity := 1.0, pitch := 1.0) -> void:
	var s := String(surface)
	s = SURFACES.get(s, s)
	play_3d("passo_" + (s if library.has("passo_" + s) else SURFACE_FALLBACK), pos, intensity, pitch)


## Estouro perto do ouvido: zumbido e mundo abafado por uns segundos.
## `strength` 0..1; 0 limpa.
func deafen(strength: float) -> void:
	if strength > 0.0:
		_ears.trigger(strength)
	else:
		_ears.cancel()


## Laço preso a um nó (Physics Gun, fogo, máquina). Quem chama libera ou para.
func loop_3d(id: String, parent: Node3D, volume := 1.0, offset := Vector3.ZERO) -> AudioStreamPlayer3D:
	var def := library.get_def(id)
	if def.is_empty():
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = library.stream_at(def, 0)
	p.bus = &"SFX"
	p.unit_size = VoicePool.UNIT_SIZE
	p.max_distance = float(def.get("reach", 50.0))
	p.volume_db = linear_to_db(maxf(float(def.volume) * volume, 0.001))
	parent.add_child(p)
	p.position = offset
	p.play()
	return p


## O Vehicle chama no próprio _ready: cria motor, pneus e vento ligados a ele.
func attach_vehicle(vehicle: Vehicle) -> void:
	if vehicle.has_node(^"VehicleAudio"):
		return
	var node := VehicleAudio.new()
	node.name = "VehicleAudio"
	node.vehicle = vehicle
	vehicle.add_child(node)


# --- Interno ------------------------------------------------------------------

func _on_impact(info: Impact) -> void:
	_impacts.push(info)
	if info.kind == Impact.Kind.VEHICLE and info.intensity < 0.3 and is_instance_valid(info.source):
		var node := info.source.get_node_or_null(^"VehicleAudio") as VehicleAudio
		if node:
			node.note_scrape(0.3)


func _on_body_damaged(_region: StringName, _amount: float, fractured: bool) -> void:
	if fractured and Game.is_playing() and is_instance_valid(Game.gameplay.player):
		play_3d("osso", Game.gameplay.player.focus_point(), 1.0)


## Primeira posse de controle numa partida: sai a música do menu, entra o mapa.
func _enter_match() -> void:
	_menu_music = false
	var map := String(Game.session.get("map", "")) if Game.is_playing() else ""
	var tune: String = MAP_MUSIC.get(map, "")
	if _music.current in ["menu", ""] or _music.current in MAP_MUSIC.values():
		music(tune)
	var id: String = AMBIENCE.get(map, DEFAULT_AMBIENCE)
	if _ambience.current != id:
		var def := library.get_def(id)
		_ambience.play(id, library.stream_at(def, 0), float(def.volume))


## Música que o mapa toca quando nada mais pede música.
func map_music() -> String:
	return MAP_MUSIC.get(String(Game.session.get("map", "")), "") if Game.is_playing() else ""


func _on_score(_label: String, points: int) -> void:
	if points >= CHEER_POINTS and _ambience.current == "torcida":
		play("torcida_vibra", clampf(points / 2500.0, 0.45, 1.0))


func _play_flat(players: Array[AudioStreamPlayer], id: String, volume: float, pitch: float) -> void:
	var def := library.get_def(id)
	if not def.is_empty() and volume > 0.0 and library.take_turn(def):
		_start(_free(players), library.pick(def), float(def.get("volume", 1.0)) * volume, pitch * library.pitch_for(def))


func _start(p: AudioStreamPlayer, stream: AudioStream, volume: float, pitch: float) -> void:
	p.stream = stream
	p.volume_db = linear_to_db(maxf(volume, 0.001))
	p.pitch_scale = pitch
	p.play()


func _free(players: Array[AudioStreamPlayer]) -> AudioStreamPlayer:
	for p: AudioStreamPlayer in players:
		if not p.playing:
			return p
	# Todos ocupados: a voz mais antiga vai para o fim da fila e recomeça.
	var oldest: AudioStreamPlayer = players.pop_front()
	players.append(oldest)
	return oldest


func _flat_player(parent: Node, bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	parent.add_child(p)
	return p


func _ear() -> Node3D:
	var vp := get_viewport()
	return vp.get_camera_3d() if vp else null
