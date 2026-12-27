extends TestBase
## Catálogo, barramentos, conjunto de vozes e emenda dos laços no tocador real.

var sfx: Node


func t_catalogo() -> bool:
	sfx = root.get_node("Sfx")
	var catalog: Node = root.get_node("Catalog")
	var defs: Array = catalog.all("sounds")
	check(defs.size() >= 70, "catálogo com %d sons" % defs.size())
	var bytes := 0
	var broken: Array = []
	var names := {}
	for d: Dictionary in defs:
		for n: String in [d.id] + d.get("nomes", []):
			if names.has(n):
				broken.append("nome repetido " + n)
			names[n] = true
		for path: String in d.files:
			var s := load(path) as AudioStream
			if s == null or s.get_length() < 0.03 or not path.ends_with(".ogg"):
				broken.append(path)
				continue
			bytes += FileAccess.get_file_as_bytes(path).size()
			var stream: AudioStreamOggVorbis = sfx.bank.find(d.id).stream(d.files.find(path))
			if stream.loop != (d.tipo in ["motor", "laco", "fundo"]):
				broken.append("laço errado em " + path)
	check(broken.is_empty(), "todos existem, carregam e têm o laço certo %s" % [broken])
	check(bytes < 12 << 20, "%.1f MB de som" % (bytes / 1048576.0))
	return true


## Todo nome que o código pede precisa existir no catálogo.
func t_nomes_do_codigo() -> bool:
	var re := RegEx.create_from_string("(?:Sfx\\.(?:ui|at|near)\\(|SoundLoop\\.make\\([a-z_.]+, )&\"([a-z_0-9]+)\"")
	var bank: RefCounted = root.get_node("Sfx").bank
	var missing: Array = []
	var seen := 0
	for path in _scripts("res://src"):
		for m in re.search_all(FileAccess.get_file_as_string(path)):
			seen += 1
			if not bank.by_name.has(m.get_string(1)):
				missing.append("%s em %s" % [m.get_string(1), path])
	check(seen > 20 and missing.is_empty(), "%d nomes de som no código, faltando %s" % [seen, missing])
	var fam: GDScript = load("res://src/audio/motor_sound.gd")
	for v: Dictionary in root.get_node("Catalog").all("vehicles"):
		if not bank.by_name.has("motor_" + String(fam.family_for(v)[0])):
			missing.append(v.id)
	check(missing.is_empty(), "todo veículo tem motor")
	return true


## Toca cada laço passando da emenda e compara com a gravação sem emenda.
func t_emenda_no_godot() -> bool:
	var worst := 0.0
	var where := ""
	for d: Dictionary in root.get_node("Catalog").all("sounds"):
		if d.tipo not in ["motor", "laco", "fundo"]:
			continue
		var stream: AudioStreamOggVorbis = root.get_node("Sfx").bank.find(d.id).stream(0)
		var pb := stream.instantiate_playback()
		var rate := AudioServer.get_mix_rate()
		var length := stream.get_length()
		pb.start(length - 0.25)
		var buf := pb.mix_audio(1.0, int(rate * 0.5))
		var seam := int(0.25 * rate)
		var peak := 0.0
		var usual := 0.0
		for i in range(2, buf.size()):
			# Segunda diferença: um estalo aparece como quina.
			var q := absf(buf[i].x - 2.0 * buf[i - 1].x + buf[i - 2].x)
			if absi(i - seam) < 400:
				peak = maxf(peak, q)
			else:
				usual = maxf(usual, q)
		var ratio := peak / maxf(usual, 0.0001)
		if ratio > worst:
			worst = ratio
			where = d.id
	check(worst < 1.8, "pior emenda %.2f× o normal do próprio laço (%s)" % [worst, where])
	return true


func t_barramentos() -> bool:
	var settings: Node = root.get_node("Settings")
	for pair: Array in [["Master", "audio/master"], ["SFX", "audio/sfx"], ["UI", "audio/ui"], ["Voice", "audio/voice"], ["Ambiente", "audio/sfx"]]:
		var i := AudioServer.get_bus_index(pair[0])
		check(i >= 0, "barramento %s existe" % pair[0])
		settings.set_value(pair[1], 0.5)
		near(AudioServer.get_bus_volume_db(i), -10.0, 0.1, "%s segue %s" % pair)
		settings.set_value(pair[1], 0.0)
		check(AudioServer.is_bus_mute(i), "%s mudo no zero" % pair[0])
		settings.set_value(pair[1], 1.0)
	check(AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter, "limitador no Master")
	var mixer: GDScript = load("res://src/audio/sound_mixer.gd")
	var street := AudioServer.get_bus_index(&"Rua")
	mixer.glass = 1.0
	var shelf := AudioServer.get_bus_effect(street, 0) as AudioEffectHighShelfFilter
	check(shelf.gain < 0.3 and AudioServer.get_bus_volume_db(street) < -3.0, "vidro fechado abafa a rua (%.2f)" % shelf.gain)
	mixer.glass = 0.0
	check(not AudioServer.is_bus_effect_enabled(street, 0), "ao ar livre não há filtro")
	return true


func t_vozes_nao_vazam() -> bool:
	sfx = root.get_node("Sfx")
	var before := sfx.find_children("*", "", true, false).size()
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	for i in 200:
		sfx.at([&"batida_media", &"cone", &"buzina"][i % 3], Vector3(i % 7, 0, 3))
		sfx.ui(&"tap")
		sfx.crash(&"car", float(i % 14), Vector3.ZERO)
		if i % 10 == 0:
			await process_frame
	check(sfx.find_children("*", "", true, false).size() == before, "200 pedidos não criam nó (%d)" % before)
	check(sfx.playing_count() > 0 and sfx.playing_count() <= sfx.emitters.size(), "%d emissores ocupados" % sfx.playing_count())
	sfx.hush()
	check(sfx.playing_count() == 0, "hush cala tudo")
	sfx.at(&"batida_forte", Vector3(5000, 0, 0))
	check(sfx.playing_count() == 0, "longe demais não gasta voz")
	near(sfx.distance_db(8.0, 100.0), -6.0, 0.1, "dobrar a distância tira 6 dB")
	cam.free()
	return true


func _scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(sub)))
	return out
