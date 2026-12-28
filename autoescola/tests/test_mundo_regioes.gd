extends SceneTree
## O cenário por região: nasce com o que está em volta, carrega ao chegar perto e solta longe.
var ok := 0
var bad := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		ok += 1
	else:
		bad += 1
		printerr("FAIL ", msg)


func _initialize() -> void:
	await process_frame
	var pai := Node3D.new()
	root.add_child(pai)
	var w: Variant = load("res://src/world/world_map.gd").new()
	pai.add_child(w)
	w.build("serra", load("res://src/world/road_net.gd").load_map("serra"), Vector3(-480, 0, 300))
	var reg: Variant = w.get_node("Regioes")
	var cam := Camera3D.new()
	pai.add_child(cam)
	cam.position = Vector3(-480, 1.5, 300)
	cam.make_current()
	check(reg._nos.has("r_m3_1.glb"), "a região da partida nasce carregada")
	check(not reg._nos.has("r_3_0.glb"), "a do outro lado do mapa não")
	cam.position = Vector3(690, 1.5, 60)
	await _espera(reg)
	check(reg._nos.has("r_3_0.glb"), "carregou ao chegar perto")
	check(not reg._nos.has("r_m3_1.glb"), "soltou a que ficou longe")
	cam.position = Vector3(-480, 1.5, 300)
	await _espera(reg)
	check(reg._nos.has("r_m3_1.glb"), "voltou a carregar (%s, pedidos %s)" % [reg._nos.keys(), reg._pedidos.keys()])
	check(reg.get_child_count() <= reg._nos.size() + 1, "nada sobrando na cena")
	print("Results: %d passed, %d failed" % [ok, bad])
	quit(1 if bad else 0)


## Relógio de verdade: com --fixed-fps os quadros correm soltos e o carregamento, não.
func _espera(reg: Variant) -> void:
	var t0 := Time.get_ticks_msec()
	var quadros := 0
	while Time.get_ticks_msec() - t0 < 30000:
		await process_frame
		quadros += 1
		OS.delay_msec(2)
		if quadros > 90 and reg._pedidos.is_empty():
			return
