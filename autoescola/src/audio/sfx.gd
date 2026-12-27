extends Node
## Efeitos sonoros. Contrato: `ui(nome)` na interface, `at(nome, posição)` no
## mundo; `near(nome)` é o que se ouve de dentro do veículo, sem posição.
## Nomes e apelidos em data/sounds.json.

const EMITTERS := {"low": 10, "medium": 14, "high": 18, "ultra": 18}
const NEAR_VOICES := 10
const UI_VOICES := 5

## Gestos da cabine que usam o som da própria peça; os outros têm um só deles.
const CABIN_SHARED := {&"porta_abre": &"porta_abre", &"porta_fecha": &"porta_fecha", &"cavalete": &"cavalete_move", &"capacete": &"capacete_poe"}

var bank: SoundBank
var emitters: Array[AudioStreamPlayer3D] = []
var _worth: Dictionary = {}              ## emissor -> importância do que está tocando
var _stage := Node.new()                 ## Para junto com o jogo pausado.
var _near: AudioStreamPlayer
var _touched_ms := -1000
var _panel: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SoundMixer.build()
	Settings.changed.connect(func(key: String) -> void:
		if key.begins_with("audio/"):
			SoundMixer.refresh())
	bank = SoundBank.new(Catalog.all("sounds"))
	bank.prefetch(["ui"])
	_stage.name = "Stage"
	_stage.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_stage)
	for i in int(EMITTERS.get(Quality.preset, 14)):
		var e := AudioStreamPlayer3D.new()
		e.bus = &"Rua"
		e.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		_stage.add_child(e)
		emitters.append(e)
	_near = _choir(_stage, &"SFX", NEAR_VOICES)
	_panel = _choir(self, &"UI", UI_VOICES)


func ui(sound: StringName, volume_db := 0.0) -> void:
	_sing(_panel, sound, volume_db, 1.0)


func near(sound: StringName, volume_db := 0.0, pitch := 1.0) -> void:
	_sing(_near, sound, volume_db, pitch)


## Peça da cabine mexida com o dedo: trilho, espelho, certo, cinto_puxa...
func cabin(id: StringName) -> void:
	_touched_ms = Time.get_ticks_msec()
	near(CABIN_SHARED.get(id, StringName("cabine_" + id)))


## O dedo acabou de fazer barulho: quem reage ao estado do veículo não repete.
func hand_busy() -> bool:
	return Time.get_ticks_msec() - _touched_ms < 250


func at(sound: StringName, pos: Vector3, volume_db := 0.0, pitch := 1.0) -> void:
	var s := bank.find(sound)
	if s == null:
		return
	var ear := get_viewport().get_camera_3d()
	var loss := distance_db(ear.global_position.distance_to(pos), s.radius) if ear else 0.0
	if loss <= -60.0 or not s.ready_to_play():
		return
	var db := s.db + volume_db + loss
	# Importância = peso do som e o quanto ele chega ao ouvido.
	var worth := s.weight * 20.0 + db
	var e := _emitter_for(worth)
	if e == null:
		return
	_worth[e] = worth
	e.stream = s.any()
	e.max_distance = 0.0
	e.global_position = pos
	e.volume_db = db
	e.pitch_scale = pitch * s.pitch()
	e.play()


## Perda por distância: 6 dB cada vez que ela dobra a partir de 4 m, e some de vez
## ao chegar no raio do som. Conta própria porque a do motor também amplifica de perto.
static func distance_db(meters: float, radius: float) -> float:
	if meters >= radius:
		return -80.0
	var edge := 1.0 - meters / radius
	return -20.0 * log(maxf(meters, 4.0) / 4.0) / log(10.0) + 20.0 * log(clampf(edge * 4.0, 0.001, 1.0)) / log(10.0)


## Batida do veículo do jogador contra car | moto | ped | prop | world, em m/s.
func crash(kind: StringName, speed: float, pos: Vector3) -> void:
	var soft := -16.0 * (1.0 - clampf(speed / 8.0, 0.0, 1.0))
	if kind == &"ped":
		at(&"pessoa_bate", pos, soft)
		return
	if kind == &"prop" and speed < 7.0:
		at(&"plastico_bate", pos, soft)
		return
	if kind == &"world":
		at(&"muro_bate", pos, soft)
	var size := &"batida_fraca" if speed < 2.8 else (&"batida_media" if speed < 8.5 else &"batida_forte")
	at(size, pos, soft)
	if speed >= 8.5:
		at(&"vidro_quebra", pos, -3.0)


## Cala o que ficou da sessão que terminou.
func hush() -> void:
	for e in emitters:
		e.stop()
	_near.stop()
	_near.play()


func playing_count() -> int:
	return emitters.filter(func(e: AudioStreamPlayer3D) -> bool: return e.playing).size()


## Um tocador só, com várias vozes dentro: sem fila de nós para som sem posição.
func _choir(parent: Node, bus: StringName, voices: int) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var poly := AudioStreamPolyphonic.new()
	poly.polyphony = voices
	p.stream = poly
	p.bus = bus
	parent.add_child(p)
	p.play()
	return p


func _sing(choir: AudioStreamPlayer, sound: StringName, volume_db: float, pitch: float) -> void:
	var s := bank.find(sound)
	if s and s.ready_to_play():
		(choir.get_stream_playback() as AudioStreamPlaybackPolyphonic).play_stream(s.any(), 0.0, s.db + volume_db, pitch * s.pitch())


func _emitter_for(worth: float) -> AudioStreamPlayer3D:
	var least: AudioStreamPlayer3D = null
	for e in emitters:
		if not e.playing:
			return e
		if least == null or _worth[e] < _worth[least]:
			least = e
	return least if _worth[least] < worth else null
