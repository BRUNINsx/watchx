class_name PlayerAudio
extends Node3D
## Sons presos ao corpo do jogador: vento no ouvido em queda ou arremesso,
## arrasto no chão e o apito da queda longa.

const WHISTLE_AFTER := 1.1       ## s caindo rápido
const WHISTLE_SPEED := 13.0

var _wind: AudioStreamPlayer
var _drag: AudioStreamPlayer
var _falling := 0.0
var _whistled := false
var _emote := ""
var _dancing := false
var _ours := false        # fomos nós que ligamos a música


func _ready() -> void:
	_wind = _player("vento")
	_drag = _player("arrasto_corpo")


func _process(delta: float) -> void:
	var actor: Actor = Game.gameplay.player if Game.is_playing() and is_instance_valid(Game.gameplay.player) else null
	_dance_music(actor)
	if actor == null or actor.mode == Actor.Mode.SEATED:
		_mix(_wind, 0.0, 1.0, delta)
		_mix(_drag, 0.0, 1.0, delta)
		_falling = 0.0
		return
	var v := actor.focus_velocity()
	var speed := v.length()
	# Um fio de vento já no pique da corrida; cheio só em queda ou voo.
	var run := 0.10 * clampf((speed - 6.5) / 2.5, 0.0, 1.0)
	_mix(_wind, maxf(run, pow(clampf((speed - 9.0) / 22.0, 0.0, 1.0), 1.3) * 0.8), 0.85 + 0.4 * clampf(speed / 35.0, 0.0, 1.0), delta)
	var on_floor := actor.mode == Actor.Mode.RAGDOLL and absf(v.y) < 1.2
	_mix(_drag, clampf((speed - 1.5) / 9.0, 0.0, 1.0) * 0.55 * float(on_floor), 0.85 + 0.3 * clampf(speed / 12.0, 0.0, 1.0), delta)
	if v.y < -WHISTLE_SPEED:
		_falling += delta
		if _falling > WHISTLE_AFTER and not _whistled:
			_whistled = true
			Sfx.play("assobio_queda", 0.7)
	elif v.y > -3.0:
		_falling = 0.0
		_whistled = false


## Dançou, tocou: a faixa de dança dura enquanto o jogador dança.
func _dance_music(actor: Actor) -> void:
	var id := actor.emotes.current if actor and actor.mode == Actor.Mode.EMOTE and actor.emotes else ""
	if id != _emote:
		_emote = id
		_dancing = Catalog.get_def("emotes", id).get("kind", "") == "danca"
	if _dancing and Sfx.current_music() != "danca":
		Sfx.music("danca")
	elif not _dancing and _ours and Sfx.current_music() == "danca":
		Sfx.music(Sfx.map_music())
	_ours = _dancing


func _mix(p: AudioStreamPlayer, target: float, pitch: float, delta: float) -> void:
	var g := lerpf(db_to_linear(p.volume_db), target, 1.0 - exp(-delta * 8.0))
	if g < 0.012 and target <= 0.0:
		p.stop()
		p.volume_db = -60.0
		return
	p.volume_db = linear_to_db(maxf(g, 0.001))
	p.pitch_scale = pitch
	if not p.playing:
		p.play(randf() * p.stream.get_length() * 0.9)


func _player(id: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = Sfx.library.stream_at(Sfx.library.get_def(id), 0)
	p.bus = &"SFX"
	p.volume_db = -60.0
	add_child(p)
	return p
