extends Node
## Tira fotos das telas: xvfb-run godot --path . --rendering-driver opengl3 --resolution 1600x720 res://tools/fotos.tscn -- <pasta> <lista>
func _ready() -> void:
	var arg := OS.get_cmdline_user_args(); var pasta: String = arg[0]; var quais: PackedStringArray = arg[1].split(",")
	Salvo.teste = true; Salvo.coins = 1240; Salvo.kills = 137; Salvo.tut = 99; Salvo.graf = 2; Salvo.luck = 0
	for i in 34: Salvo.girar()
	for id in ["katana"]: Salvo.ficha(id).c = 1; Salvo.w[id].k = 100; Salvo.eq = id
	Salvo.rec.onda = 12; Salvo.ms[0].v = Salvo.ms[0].n
	if "dica" in quais: Salvo.tut = 1
	var j: Node = load("res://src/jogo.tscn").instantiate(); add_child(j); var L: Luta = j.L; await _espera(0.6)
	for q in quais:
		match q:
			"titulo": j.menu()
			"modos", "visual", "arsenal", "indice", "missoes", "loja", "ajustes": j.telas.volta = "titulo"; j.telas.abrir(q)
			"giro": j.telas.volta = "titulo"; j.telas.abrir(q); j.girar(); await _espera(0.4); await _foto(pasta, "girando"); await _espera(2.0); j.telas._giro_ok = 0; 
			"pausa": j.jogar("livre"); await _espera(0.3); j.telas.abrir("pausa")
			"resultado": L.modos.comecar("duelo"); L.modos.M.me = 3; L.modos.M.foe = 1; L.modos.M.kills = 3; L.modos.M.dmg = 312.0; L.modos.M.nome = "Kenji"; L.modos.terminar(true)
			"dica": j.jogar("treino"); await _espera(0.5)
			"corpos":
				Salvo.cenas = 2; j.jogar("treino"); L.P.z = 14; L.P.x = 0; L.P.yaw = PI; L.cam.yaw = PI; L.cam.inclina = 0.5; var l := L.modos.bots()
				for i in 7:
					var b := l[i]; L.modos.renascer(b); b.tipo = "x"; b.prot = 0; b.yaw = i; b.x = -12.0 + i * 4; b.z = -2 + (i % 3) * 4; b.vida = 1
				L.cam.cortar(); await _espera(0.3); L.cam.inclina = 0.5
				for b in l: L.acertar(L.P, b, {"dmg": 50.0})
				for k in 4: await _espera([0.12, 0.3, 0.5, 1.6][k]); await _foto(pasta, "corpos%d" % k)
				Salvo.cenas = 0; continue
			_ when q.begins_with("cena:"): # cena:<arma>[:v][:instantes separados por +]
				var x := q.split(":"); var va := "v" in x; j.jogar("treino"); var b := L.modos.bots()[1]; L.modos.renascer(b); b.tipo = "x"; b.prot = 0; b.vida = 1; b.x = 2; b.z = -6; L.P.x = 0; L.P.z = 4; L.P.yaw = PI; L.P.equipar(Dados.POR_ID[x[1]], va); Salvo.cenas = 0; L.set_process(false); L.quadro(0.03)
				L.acertar(L.P, b, {"dmg": 50.0} if "curta" in x else {"dmg": 50.0, "skill": true}); var C := L.cena; var n := 0; RenderingServer.render_loop_enabled = false  # só desenha os quadros salvos
				while C.ativa and n < 900:
					var dt := 1 / 60.0; C.passo(dt * C.ritmo()); L.fx.passo(dt * C.ritmo()); L.lenco.passo(dt * C.ritmo(), Color.RED); L.mundo.vivo(dt, L.P.pos()); C.camera(dt) if C.ativa else L.cam.seguir(dt); n += 1
					if n % int(x[-1] if x[-1].is_valid_int() else "26") == 0 and C.ativa and (not "ato" in x or (C.t > C.ato_t and C.t < C.queda_t)): j.hud.queue_redraw(); RenderingServer.render_loop_enabled = true; await get_tree().process_frame; await _foto(pasta, "%s%s_%02d" % [x[1], "_v" if va else "", n / int(x[-1] if x[-1].is_valid_int() else "26")])
				L.set_process(true); b.tipo = "b"; continue
			_ when q.begins_with("arma:"): Salvo.ficha(q.substr(5)); j.telas.volta = "titulo"; j.telas._sel = q.substr(5); j.telas.abrir("arsenal"); await _espera(0.7); await _foto(pasta, q.replace(":", "_")); continue
			_ when q.begins_with("fx:"):
				j.jogar("treino"); var b := L.modos.bots()[0]; L.modos.renascer(b); b.tipo = "x"; b.prot = 0; b.vida = 1; b.x = 2; b.z = -6; L.P.x = 0; L.P.z = 4; L.P.yaw = PI; L.cam.yaw = PI; L.cam.cortar(); L.quer.atk = false; await _espera(0.4)
				var l := Dados.ARMAS.filter(func(w): return w.i > 0 and (w.fin.fx.has(q.substr(3)) or w.skin.fin.fx.has(q.substr(3)))); var a: Dictionary = l[l.size() / 2]; L.P.equipar(a, not a.fin.fx.has(q.substr(3))); L.modos.nome = "x"; L.acertar(L.P, b, {"dmg": 50.0, "skill": true}); L.camera_lenta = 0
				await _espera(0.3); await _foto(pasta, q.replace(":", "_")); b.tipo = "b"; continue
			"livre", "duelo", "onda":
				j.jogar(q); L.robo = true; L.P.pericia = 1.0; if q == "livre": L.P.z = 40.0; L.P.x = 0.0
				if q == "onda": L.modos.M.wave = 4; for b in L.modos.bots(): L.modos.banco(b); 
				if q == "onda": L.modos.proxima()
				for k in 4: await _espera(1.7 if q != "duelo" else 2.2); await _foto(pasta, "%s%d" % [q, k]); L.P.vida = 100
				L.robo = false; continue
		await _espera(0.7); await _foto(pasta, q)
	get_tree().quit()
# sem placa de vídeo aqui: só desenha perto da foto
func _espera(s: float) -> void: RenderingServer.render_loop_enabled = false; await get_tree().create_timer(s).timeout; RenderingServer.render_loop_enabled = true; for i in 3: await get_tree().process_frame
func _foto(p: String, n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%s.png" % [p, n])
