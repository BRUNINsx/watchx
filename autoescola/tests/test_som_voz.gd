extends TestBase
## Voz: texto normalizado, escolha de vozes, fila e preferências.


class FakeTts:
	extends RefCounted
	var list: Array = [{"id": "en-us-x-abc-local", "language": "en_US"}, {"id": "pt-br-x-afs-network", "language": "pt_BR"},
		{"id": "pt-pt-x-jmn-local", "language": "pt_PT"}, {"id": "pt-br-x-pte-local", "language": "pt-BR"}, {"id": "pt-br-x-ptd-local", "language": "pt_BR"}]
	var said: Array = []
	var stops := 0
	var busy := false
	func enabled() -> bool: return true
	func voices() -> Array: return list
	func connect_events(_done: Callable) -> void: pass
	func say(text: String, voice: String, volume: int, pitch: float, _rate: float, id: int) -> void:
		said.append({"text": text, "voice": voice, "volume": volume, "pitch": pitch, "id": id})
		busy = true
	func speaking() -> bool: return busy
	func stop() -> void:
		stops += 1
		busy = false
	func pause() -> void: pass
	func resume() -> void: pass


func _voice(fake: RefCounted) -> Node:
	var v: Node = load("res://src/audio/voice.gd").new()
	v.engine = fake
	root.add_child(v)
	return v


func t_texto() -> bool:
	var cases := {
		"Reduza para 40 km/h.": "Reduza para 40 quilômetros por hora.",
		"Você passou a 52,5km/h": "Você passou a 52,5 quilômetros por hora",
		"Pare na placa R-1!": "Pare na placa érre 1!",
		"Placa A-32b à frente": "Placa á 32 b à frente",
		"Faltam 200 m, depois 1 km.": "Faltam 200 metros, depois 1 quilômetro.",
		"Pare a até 50 cm da guia, em 5 min": "Pare a até 50 centímetros da guia, em 5 minutos",
		"O CTB, art. 208.": "O cê tê bê, artigo 208.",
		"Até 3.500 kg (CNH B)": "Até 3500 quilos (cê ene agá B)",
		"Suba a rampa de 12%": "Suba a rampa de 12 por cento",
		"Boa.\nAgora siga — com calma": "Boa. Agora siga, com calma",
		"Marcha 3 mantida": "Marcha 3 mantida",
	}
	var norm: GDScript = load("res://src/audio/speech_text.gd")
	for c: String in cases:
		var got: String = norm.normalize(c)
		check(got == cases[c], "'%s' -> '%s'" % [c, got])
	return true


func t_escolha_de_voz() -> bool:
	var v := _voice(FakeTts.new())
	check(v.available(), "acha voz em português")
	check(v.voice_for(&"instrutor") == "pt-br-x-pte-local", "instrutor: voz do Brasil instalada no aparelho")
	check(v.voice_for(&"examinador") == "pt-br-x-ptd-local", "examinador: outra voz do Brasil")
	var none := FakeTts.new()
	none.list = [{"id": "en", "language": "en_US"}]
	var mute := _voice(none)
	mute.speak(&"instrutor", "Siga em frente.")
	check(not mute.available() and none.said.is_empty(), "sem voz em português: só legenda")
	none.list = [{"id": "ptpt", "language": "pt-PT"}]
	check(mute.available(), "voz que aparece depois (Android carrega tarde) é usada")
	v.free()
	mute.free()
	return true


func t_fila() -> bool:
	var f := FakeTts.new()
	var v := _voice(f)
	v.speak(&"instrutor", "Vamos ajustar o banco e os espelhos com calma.")
	v.speak(&"instrutor", "Vire à direita na próxima rua.")
	check(f.said.size() == 1 and v.is_speaking(), "uma fala por vez")
	v.speak(&"instrutor", "Pare! Pedestre na faixa.")
	check(f.stops == 1 and f.said.size() == 2 and f.said[1].text.begins_with("Pare!"), "urgente corta a fala em curso e limpa a fila")
	v._on_done(f.said[0].id)
	check(v.is_speaking(), "aviso atrasado da fala cortada não derruba a atual")
	v.speak(&"examinador", "Siga em frente.")
	v._on_done(f.said[1].id)
	check(f.said.size() == 3 and f.said[2].voice != f.said[1].voice, "depois da urgente vem a próxima, com a outra voz")
	for i in 6:
		v.speak(&"instrutor", "Frase %d da aula." % i)
	check(v._queue.size() <= v.QUEUE_MAX, "fila não cresce sem fim")
	v._queue[0].at -= v.STALE_MS + 1
	var old: String = v._queue[0].text
	v._on_done(f.said[2].id)
	check(f.said[3].text != old, "fala velha é descartada")
	v.stop()
	check(not v.is_speaking() and v._queue.is_empty(), "stop cala e esvazia")
	v.free()
	return true


func t_preferencias() -> bool:
	var settings: Node = root.get_node("Settings")
	var f := FakeTts.new()
	var v := _voice(f)
	settings.set_value("audio/voice", 0.5)
	v.speak(&"instrutor", "Teste de volume.")
	check(f.said.size() == 1 and f.said[0].volume == 50, "volume segue audio/voice")
	settings.set_value("audio/tts", false)
	check(not v.is_speaking(), "desligar a voz cala na hora")
	v.speak(&"instrutor", "Não deve sair.")
	check(f.said.size() == 1, "com audio/tts desligado não fala")
	settings.set_value("audio/tts", true)
	settings.set_value("audio/voice", 1.0)
	v.free()
	return true
