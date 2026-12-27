extends Node
## Testes sem tela: godot --headless --path . res://tests/teste.tscn
var ok := 0
var ruim := 0

func diz(c: bool, t: String) -> void:
	if c: ok += 1
	else: ruim += 1; print("FALHOU: ", t)

func _ready() -> void:
	Salvo.teste = true; Salvo.snd = false; Salvo.mus = false
	await get_tree().process_frame
	var parte := OS.get_cmdline_user_args(); var p: String = parte[0] if parte else ""
	if p in ["", "base"]: chances(); salvamento()
	var L := Luta.new(); add_child(L); L.set_process(false)
	if p in ["", "base"]: regras(L)
	for i in 4: if p in ["", "hab%d" % i]: habilidades(L, i)
	if p in ["", "modos"]: modos(L)
	if p in ["", "toque"]: L.queue_free(); await toque()
	print("passou %d, falhou %d" % [ok, ruim]); get_tree().quit(1 if ruim else 0)

func chances() -> void:
	for s in [1.0, 2.0]:
		var n := 1500000; var c := []; c.resize(11); c.fill(0); var t := Time.get_ticks_msec(); var p := Dados.chances(s); var soma := 0.0
		for v in p: soma += v
		diz(absf(soma - 100.0) < 0.01, "chances somam 100, deu %f" % soma)
		for i in n: c[Dados.sortear(s).rar] += 1
		for r in 11:
			var e: float = n * p[r] / 100.0
			diz(absf(c[r] - e) <= 5.0 * sqrt(e) + 1, "sorte %s raridade %d: esperado %.1f, veio %d" % [s, r, e, c[r]])

func salvamento() -> void:
	var antiga := {"v": 3, "w": {"punho": {"c": 1, "k": 3}, Dados.ARMAS[40].id: {"c": 2, "k": 120, "f": true, "s": true}, "nada": {"c": 9}}, "eq": Dados.ARMAS[40].id, "coins": 777, "kills": 55, "luck": 1.9e12, "look": {"hat": 3, "skin": 99}, "rec": {"onda": 7, "duelo": 2}, "ms": [{"k": "kill", "n": 5, "v": 2}, {"k": "xx"}], "tut": 99, "dif": 2, "left": true}
	diz(Salvo.ler_codigo(Marshalls.utf8_to_base64(JSON.stringify(antiga))), "lê código da versão antiga")
	diz(Salvo.coins == 777 and Salvo.eq == Dados.ARMAS[40].id and Salvo.w[Salvo.eq].s and Salvo.rec.onda == 7 and Salvo.look.hat == 3 and Salvo.look.skin == 0 and Salvo.left and Salvo.luck < 2e9 and Salvo.ms.size() == 3, "valores do código antigo")
	var c := Salvo.codigo(); Salvo.coins = 0; diz(Salvo.ler_codigo(c) and Salvo.coins == 777 and Salvo.texto() == Marshalls.base64_to_utf8(c), "ida e volta")
	for lixo in ["", "abc", "aaaaaaaaaaaa", Marshalls.utf8_to_base64("[1,2,3,4,5]"), Marshalls.utf8_to_base64('{"w":5,"coins":1}')]: diz(not Salvo.ler_codigo(lixo), "recusa " + lixo)
	diz(Salvo.coins == 777, "código ruim não apaga nada")
	Salvo.eq = "punho"

func roda(L: Luta, s: float) -> void:
	for i in int(s * 30): L.quadro(1 / 30.0); L.fx.passo(1 / 30.0)

func habilidades(L: Luta, quarto: int) -> void:
	L.modos.comecar("treino"); var P := L.P; var b := L.modos.bots()[0]; var sem := []
	for a in Dados.ARMAS.filter(func(q): return q.i % 4 == quarto):
		for v in [false, true]:
			P.equipar(a, v)
			for i in 2:
				L.limpar(); L.modos.renascer(P); P.prot = 0; P.x = 0; P.z = 6; P.yaw = PI; P.cd = {0: 0.0, 1: 0.0, "dash": 0.0}; P.buffs.clear()
				L.modos.renascer(b); b.tipo = "x"; b.prot = 0; b.x = 0; b.z = 0; b.vida_max = 9999; b.vida = 9999; b.cc_imune = 0
				roda(L, 0.05); L.quer.atk = false; diz(L.hab.usar(P, i), "usar " + a.ab[i].name)
				roda(L, 4.5)
				var dano: bool = a.ab[i].steps.any(func(s): return not s.k in Habilidades.SEM_DANO)
				if dano and b.vida >= 9998.5: sem.append(a.ab[i].name)
				diz(P.cast == 0 and L.hab.projs.is_empty(), "termina " + a.ab[i].name)
			b.vida = 1; b.x = P.x; b.z = P.z - 5; L.acertar(P, b, {"dmg": 50.0, "skill": true}); diz(b.morto, "finaliza com " + a.name); roda(L, 2.4)
	diz(sem.is_empty(), "habilidades que não acertaram: %s" % [sem]); b.tipo = "b"; b.vida_max = 100

func par(L: Luta) -> Array:
	L.modos.comecar("treino"); var P := L.P; var b := L.modos.bots()[0]; P.equipar(Dados.PUNHO, false); L.modos.renascer(b); b.equipar(Dados.PUNHO, false); b.tipo = "x"; b.prot = 0; P.prot = 0; P.x = 0; P.z = 4; b.x = 0; b.z = 0; P.yaw = PI; b.yaw = 0; return [P, b]

func regras(L: Luta) -> void:
	var q := par(L); var P: Lutador = q[0]; var b: Lutador = q[1]
	for i in 4: L.atacar(P); roda(L, 0.42 if i < 3 else 0.16); if OS.get_environment("V"): print(i, ' d ', P.dist(b), ' vida ', b.vida, ' combo ', P.combo, ' yaw ', P.yaw, ' caido ', b.caido - L.agora, ' prot ', b.prot - L.agora)
	diz(b.caido > L.agora, "4º golpe derruba"); diz(absf(b.vida - 76) < 0.5, "combo tira 24, vida %f" % b.vida)
	q = par(L); P = q[0]; b = q[1]; L.defender(b, true); roda(L, 0.05); L.acertar(P, b, {"dmg": 5.0, "melee": true}); diz(b.vida == 100 and P.tonto > L.agora, "parry atordoa quem bateu")
	q = par(L); P = q[0]; b = q[1]; L.defender(b, true); roda(L, 0.4)
	for i in 5: L.acertar(P, b, {"dmg": 9.0, "melee": true})
	diz(not b.block and b.quebrada > L.agora and b.vida == 100, "barreira quebra em 40")
	q = par(L); P = q[0]; b = q[1]; L.defender(b, true); roda(L, 0.4); L.acertar(P, b, {"dmg": 9.0, "gb": true}); diz(b.vida < 100, "quebra-defesa atravessa")
	q = par(L); P = q[0]; b = q[1]; diz(L.esquivar(b, 0, 1), "dash"); L.acertar(P, b, {"dmg": 9.0}); diz(b.vida == 100, "dash dá invulnerabilidade curta"); diz(not L.esquivar(b, 0, 1), "dash tem recarga")
	q = par(L); P = q[0]; b = q[1]; for i in 5: L.acertar(P, b, {"dmg": 0.1, "st": 0.9})
	diz(b.cc_imune > L.agora and b.tonto <= L.agora, "limite de atordoamento")
	q = par(L); P = q[0]; b = q[1]; P.z = 80; diz(not L.acertar(b, P, {"dmg": 9.0}), "pátio é seguro"); b.tipo = "b"

func modos(L: Luta) -> void:
	for k in ["livre", "duelo", "onda", "menu"]:
		Salvo.dif = 1; L.modos.comecar(k); L.P.equipar(Dados.POOL[2][3], true); var fim := []; var f := func(r): fim.append(r)
		L.fim.connect(f); var t := Time.get_ticks_usec(); var n := 0; L.robo = true; L.P.pericia = 0.8
		for i in 30 * 240:
			if k == "livre" and L.P.z > 56: L.P.z = 40
			L.quadro(1 / 30.0); L.fx.passo(1 / 30.0); n += 1
			for w in L.F: if not (is_finite(w.x) and is_finite(w.y) and is_finite(w.yaw)): diz(false, "posição inválida"); return
			for w in L.F: if not w.fora and not w.alvo_treino and not L.modos.dentro(w.x, w.z): diz(false, "saiu do mapa em %s: %f %f" % [k, w.x, w.z]); return
			if OS.get_environment("V") and i % 900 == 60: print(k, L.agora, " go ", L.modos.M.go, " ", L.F.filter(func(w): return not w.fora and not w.alvo_treino).map(func(w): return [w.nome, w.vida, w.morto, w.x, w.z, w.foco.nome if w.foco else "-"]))
			if not fim.is_empty(): break
		if k in ["duelo", "onda"]: diz(fim.size() == 1, k + " termina"); 
		print(k, " quadros ", n, " µs/quadro ", (Time.get_ticks_usec() - t) / n, " fim ", fim.map(func(r): return [r.venceu, r.M.me, r.M.foe, r.M.wave]))
		L.fim.disconnect(f); L.robo = false

func dedo(i: int, p: Vector2, desce: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = p; e.pressed = desce; Input.parse_input_event(e); Input.flush_buffered_events()
func arrasta(i: int, p: Vector2, r: Vector2) -> void:
	var e := InputEventScreenDrag.new(); e.index = i; e.position = p; e.relative = r; Input.parse_input_event(e); Input.flush_buffered_events()
## Espera em tempo do jogo, para o teste não depender da velocidade da máquina.
func tempo(L: Luta, s: float) -> void:
	var f := L.agora + s
	while L.agora < f: await get_tree().process_frame
func espera(s: float) -> void: await get_tree().create_timer(s).timeout
func aperta(j: Node, t: String) -> bool:
	for b in j.telas.find_children("*", "Button", true, false):
		if b.text == t and b.is_visible_in_tree() and not b.disabled:
			var c: Vector2 = b.get_global_rect().get_center(); dedo(0, c, true); await get_tree().process_frame; dedo(0, c, false); await espera(0.1); return true
	return false

func toque() -> void:
	Salvo.tut = 0; Salvo.w = {"punho": {"c": 1, "k": 0}}; Salvo.eq = "punho"; Salvo.left = false; Salvo.bs = 1.0; Salvo.coins = 900
	var j: Node = load("res://src/jogo.tscn").instantiate(); add_child(j); await espera(0.3); var L: Luta = j.L; var h: Hud = j.hud
	diz(j.telas.atual == "titulo" and not h.visible, "abre no título")
	diz(await aperta(j, "Jogar") and j.telas.atual == "modos", "Jogar abre os modos")
	j.telas.voltar(); diz(j.telas.atual == "titulo", "voltar sai dos modos"); j.jogar("treino"); await espera(0.2)
	diz(h.visible and not L.pausado, "luta começa"); var de := Vector2(L.P.x, L.P.z)
	dedo(1, Vector2(150, 500), true); dedo(1, Vector2(150, 500), true) # o Android pode repetir o aviso
	arrasta(1, Vector2(150, 430), Vector2(0, -70)); await tempo(L, 0.5)
	diz(L.P.z > de.y + 4, "direcional para cima anda para a frente: %f -> %f" % [de.y, L.P.z]); diz(Salvo.tut == 1, "tutorial avança ao andar")
	dedo(2, h._b.atk[0], true); await tempo(L, 0.9); diz(L.P.combo > 0 or L.P.act > L.agora, "segurar a espada ataca enquanto anda"); var y0 := L.cam.yaw
	arrasta(2, h._b.atk[0] + Vector2(60, 0), Vector2(60, 0)); await tempo(L, 0.05); diz(absf(angle_difference(y0, L.cam.yaw)) > 0.2, "arrastar pela espada vira a câmera"); dedo(2, Vector2.ZERO, false); dedo(1, Vector2.ZERO, false); await tempo(L, 1.2)
	diz(not L.quer.atk and L.mover == Vector2.ZERO, "soltar para tudo")
	dedo(3, h._b.block[0], true); await tempo(L, 0.2); diz(L.P.block, "escudo defende"); dedo(3, h._b.block[0], false); await tempo(L, 0.1); diz(not L.P.block, "soltar baixa a defesa")
	dedo(3, h._b.dash[0], true); dedo(3, h._b.dash[0], false); diz(L.P.dash_t > L.agora, "dash"); await tempo(L, 0.4)
	dedo(3, h._b.h0[0], true); dedo(3, h._b.h0[0], false); diz(L.P.cd[0] > L.agora + 5, "habilidade 1"); await espera(1.0)
	dedo(3, h._b.giro[0], true); dedo(3, h._b.giro[0], false); diz(Salvo.spins > 0 and Salvo.w.size() == 2, "girar pela luta")
	dedo(3, h._b.espada[0], true); dedo(3, h._b.espada[0], false); await espera(0.1); diz(j.telas.atual == "arsenal" and L.pausado, "arsenal pausa a luta")
	var novo: String = Salvo.w.keys()[1]; j.telas._sel = novo; j.telas._encher(); await espera(0.1); diz(await aperta(j, "Equipar") and Salvo.eq == novo and L.P.a.id == novo, "equipar pelo toque")
	j.telas.voltar(); diz(j.telas.atual == "" and not L.pausado, "voltar do arsenal retoma a luta"); j.telas.voltar(); diz(j.telas.atual == "pausa", "voltar pausa")
	for t in Telas.ABAS: j.telas.volta = "pausa"; j.telas.abrir(t[0]); await espera(0.05); diz(j.telas._corpo.get_child_count() > 0, "aba " + t[1])
	j.telas.abrir("loja"); await espera(0.05); diz(await aperta(j, "500 moedas") and Salvo.coins == 400 and Salvo.sorte() == 2.0, "comprar sorte")
	j.telas.voltar(); j.telas.abrir("visual"); await espera(0.05); diz(await aperta(j, "Raposa") and Salvo.look.hat == Boneco.CHAPEUS.find("Raposa"), "trocar a cabeça")
	Salvo.left = true; h.medir(); diz(h._b.atk[0].x < 200, "modo canhoto espelha"); j.menu(); await espera(0.1); j.telas.voltar(); await espera(0.1); diz(j.telas.get_node_or_null("Pergunta") != null, "voltar no título pergunta antes de sair"); j.telas.voltar(); await espera(0.1); diz(j.telas.get_node_or_null("Pergunta") == null and j.telas.atual == "titulo", "voltar cancela a pergunta")
	# rolar com o dedo não pode apertar o cartão que está embaixo
	Salvo.left = false; j.telas.abrir("indice"); await espera(0.2); var s: ScrollContainer = j.telas.find_children("*", "ScrollContainer", true, false)[0]; var c := s.get_global_rect().get_center(); dedo(0, c, true)
	for i in 8: arrasta(0, c - Vector2(0, 20 * (i + 1)), Vector2(0, -20)); await get_tree().process_frame
	dedo(0, c - Vector2(0, 160), false); await espera(0.2); diz(s.scroll_vertical > 60 and j.telas.atual == "indice", "rolagem com o dedo: %d" % s.scroll_vertical)
