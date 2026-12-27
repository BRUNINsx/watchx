extends Node
## Efeitos e música (autoload Som).

var _som := {}
var _vozes: Array[AudioStreamPlayer] = []
var _i := 0
var _mus: Array[AudioStreamPlayer] = []
var _atual := ""
var _quando := {}
var _amb: AudioStreamPlayer
const VAR := ["golpe", "corte", "vento", "bloqueio", "passo"]


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for n in ["pancada", "explosao", "parry", "quebra", "dash", "carga", "raio", "fogo", "gelo", "queda", "tique", "toque", "ganhou", "raro", "vitoria", "derrota", "gongo", "torcida", "impacto", "tensao", "coracao", "saque", "moeda"]: _som[n] = [load("res://assets/som/%s.wav" % n)]
	for n in VAR: _som[n] = [1, 2, 3].map(func(q): return load("res://assets/som/%s_%d.wav" % [n, q]))
	_amb = AudioStreamPlayer.new(); var am: AudioStreamOggVorbis = load("res://assets/som/ambiente.ogg"); am.loop = true; _amb.stream = am; _amb.volume_db = -60; add_child(_amb); _amb.play()
	for i in 14: var p := AudioStreamPlayer.new(); add_child(p); _vozes.append(p)
	for i in 2: var p := AudioStreamPlayer.new(); p.volume_db = -60; add_child(p); _mus.append(p)


func toca(n: String, vol := 1.0, tom := 1.0) -> void:
	if not Salvo.snd or vol < 0.03: return
	var t := Time.get_ticks_msec()
	if t - _quando.get(n, -999) < 35: return  # oito golpes no mesmo quadro não viram um estouro
	_quando[n] = t
	var p := _vozes[_i]; _i = (_i + 1) % _vozes.size()
	p.stream = _som[n].pick_random(); p.volume_db = linear_to_db(vol * 0.8); p.pitch_scale = tom * randf_range(0.95, 1.06); p.play()


func musica(n: String) -> void:
	if n == _atual: return
	_atual = n; _mus.reverse()
	var s: AudioStreamOggVorbis = load("res://assets/som/%s.ogg" % n); s.loop = true
	_mus[0].stream = s; _mus[0].volume_db = -40; _mus[0].play()


func _process(dt: float) -> void:
	_amb.volume_db = move_toward(_amb.volume_db, -17.0 if Salvo.snd else -80.0, dt * 30.0); _amb.stream_paused = not Salvo.snd and _amb.volume_db < -70
	if _atual == "": return
	var alvo := -13.0 if Salvo.mus else -80.0
	_mus[0].volume_db = move_toward(_mus[0].volume_db, alvo, dt * 45.0); _mus[1].volume_db = move_toward(_mus[1].volume_db, -80.0, dt * 40.0)
	_mus[0].stream_paused = not Salvo.mus
	if _mus[1].volume_db < -70 and _mus[1].playing: _mus[1].stop()


func _notification(q: int) -> void:
	if q == NOTIFICATION_APPLICATION_PAUSED: AudioServer.set_bus_mute(0, true)
	elif q == NOTIFICATION_APPLICATION_RESUMED: AudioServer.set_bus_mute(0, false)


func vibra(ms: int) -> void:
	if Salvo.vib: Input.vibrate_handheld(ms)
