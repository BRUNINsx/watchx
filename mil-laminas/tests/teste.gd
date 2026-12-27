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
	for i in 4: if p in ["", "cena%d" % i]: cenas(L, i)
	if p in ["", "base"]: corpos(L)
	if p in ["", "modos"]: modos(L)
	if p in ["", "gestos"]: gestos(L)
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
	Salvo.cenas = 2; L.modos.comecar("treino"); var P := L.P; var b := L.modos.bots()[0]; var sem := []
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
	Salvo.cenas = 0; diz(sem.is_empty(), "habilidades que não acertaram: %s" % [sem]); b.tipo = "b"; b.vida_max = 100

## Toda arma tem a sua cena: começa, mostra os dois inteiros o tempo todo, acaba e devolve o controle.
func cenas(L: Luta, quarto: int) -> void:
	Salvo.cenas = 0; var dur := []; var roteiros := {}; var soma := 0; var quadros := 0; var pico := 0
	for a in Dados.ARMAS.filter(func(q): return q.i % 4 == quarto):
		for v in [false, true]:
			for curta in [false, true]:
				var q := par(L); var P: Lutador = q[0]; var b: Lutador = q[1]; P.equipar(a, v); b.vida = 1; var h := L.agora; var mortes := []; var ao_cair := func(x, _y): mortes.append(x)
				L.caiu.connect(ao_cair)
				var quem: String = "%s %s" % [a.fin.name if not v else a.skin.fin.name, "curta" if curta else ""]
				L.acertar(P, b, {"dmg": 50.0} if curta else {"dmg": 50.0, "skill": true}); diz(L.cena.ativa and b.morto, "cena começa: " + quem); roteiros[Atos.LISTA[a.id][int(v)]] = 1; var s := 0.0; var fora := false; var onde := ""
				while L.cena.ativa and s < 14:
					var dt := 1 / 30.0 if v else 1 / 57.0; var q0 := Time.get_ticks_usec(); L.quadro(dt); L.fx.passo(dt); s += dt; var C := L.cena; var us := Time.get_ticks_usec() - q0; soma += us; quadros += 1; if us > pico: pico = us
					if not (C.pa.is_finite() and C.pv.is_finite()) or C.pa.length() > 60 or C.pv.length() > 70: if C.base == Cena.P0: fora = true; onde = "pa %s pv %s t %.2f" % [C.pa, C.pv, C.t]
					if C.rag: for w in C.rag.p: if not w.is_finite() or w.distance_to(Cena.P0) > 90: fora = true; onde = "corpo %s t %.2f ato %.2f" % [w - Cena.P0, C.t, C.ato_t]
				if not curta: dur.append(s)
				diz(not L.cena.ativa and not fora and L.cena._pecas.get_children().all(func(n): return n.is_queued_for_deletion()), "cena acaba bem: %s em %.1f s %s" % [quem, s, onde]); diz(absf(L.agora - h) < 0.01, "o relógio da luta espera: " + quem); diz(mortes.size() == 1 and b.morto and b.rag != null and b.no.visible and P.no.visible and not L.cena._palco.visible and L.mundo._nos.arena.visible, "volta para a arena: " + quem)
				roda(L, 1.2); diz(P.livre() and P.dist(b) < 25 and L.modos.dentro(P.x, P.z) and L.modos.dentro(b.x, b.z), "controle volta: " + quem); L.caiu.disconnect(ao_cair); b.tipo = "b"
	# pular e sair no meio
	for s in [0.3, 1.4, 3.0, 4.5]:
		var q := par(L); var P: Lutador = q[0]; var b: Lutador = q[1]; b.vida = 1; L.acertar(P, b, {"dmg": 50.0, "skill": true}); roda(L, s); L.cena.pular(); roda(L, 1.0); diz(not L.cena.ativa and b.rag != null, "pular em %.1f" % s)
		q = par(L); b = q[1]; b.vida = 1; L.acertar(P, b, {"dmg": 50.0, "skill": true}); roda(L, s); L.modos.comecar("menu"); diz(not L.cena.ativa and not L.cena._palco.visible and P.no.visible and L.mundo._nos.arena.visible, "sair em %.1f" % s); b.tipo = "b"
	print("cenas ", dur.size(), " roteiros ", roteiros.size(), " duração de ", snappedf(dur.min(), 0.1), " a ", snappedf(dur.max(), 0.1), " s; por quadro ", soma / quadros, " us, pico ", pico, " us")

## Derrotado fica mole no chão, visível, até renascer.
func corpos(L: Luta) -> void:
	Salvo.cenas = 2; for b in L.F: if not b.eu and not b.alvo_treino: b.tipo = "b"
	L.modos.comecar("livre"); var P := L.P; P.z = 10; P.x = 0; P.prot = 0; var l := L.modos.bots(); var pior := 0.0; var onde := ""
	for k in 6:
		for b in l: L.modos.renascer(b); b.tipo = "x"; b.prot = 0; b.vida = 1; b.equipar(Dados.ARMAS[(k * 13 + b.golpe_id) % 76], false)
		roda(L, 0.1); for b in l: L.acertar(P, b, {"dmg": 50.0, "kb": 60.0 if k % 2 else -20.0, "skill": k > 3})
		for i in 140:
			L.quadro(1 / 30.0); L.fx.passo(1 / 30.0)
			for b in l:
				if not b.morto: continue
				if not b.no.visible or (b.rag == null and not b.parado): diz(false, "corpo some antes de renascer"); return
				if b.rag == null: continue
				for q in b.rag.p: if not q.is_finite() or q.y < 0.05 or q.y > 60: diz(false, "corpo atravessa o chão: %s" % q); return
				for g in Ragdoll.LIGA.size():
					var es := absf(b.rag.p[Ragdoll.LIGA[g][0]].distance_to(b.rag.p[Ragdoll.LIGA[g][1]]) / b.rag._d[g] - 1.0)
					if i > 60 and es > pior: pior = es; onde = "osso %d rodada %d quadro %d raio %.0f solo %.2f dorme %s" % [g, k, i, Vector2(b.x, b.z).length(), b.rag._solo, b.rag.dormindo]
				if not L.modos.dentro(b.x, b.z): diz(false, "corpo sai da arena %f %f" % [b.x, b.z]); return
		diz(l.all(func(b): return b.rag and b.rag.dormindo), "corpos assentam, rodada %d: %s" % [k, l.map(func(b): return "%s%s" % [b.nome, "" if b.rag and b.rag.dormindo else " %s %.1f %.2f %s" % [b.fora, b.x, b.rag._calmo if b.rag else -1.0, Array(b.rag.v).map(func(q): return snappedf(q.length(), 0.1)) if b.rag else []]])]); roda(L, 1.0); diz(l.all(func(b): return not b.morto and b.rag == null and (b.no.visible or b.prot > L.agora)), "renascem de pé: %s" % [l.map(func(b): return [b.morto, b.rag != null, b.no.visible, b.vida])])
	print("maior esticada ", snappedf(pior, 0.01), " ", onde); diz(pior < 0.2, "ossos não esticam: %.2f %s" % [pior, onde])
	# o cachecol do jogador não estica quando é ele quem cai, nem com o celular lento
	Salvo.look.scarf = 1
	for dt in [1 / 60.0, 0.05]:
		L.modos.comecar("livre"); for b in l: b.tipo = "x"
		P.x = 0; P.z = 0; P.vida = 1; roda(L, 0.2); L.modos.renascer(l[0]); P.prot = 0; P.inv = 0; P.contra = 0; P.block = false; L.acertar(l[0], P, {"dmg": 50.0, "kb": 60.0}); var maior := 0.0
		for i in 50:
			L.quadro(dt); L.fx.passo(dt); L.lenco.passo(dt, Color.RED)
			for k in L.lenco._p.size(): if k % Cachecol.N: maior = maxf(maior, L.lenco._p[k].distance_to(L.lenco._p[k - 1]))
		diz(P.morto and maior < 0.75, "cachecol de quem caiu não estica: %.2f" % maior)
	for b in l: b.tipo = "b"
	Salvo.cenas = 0

## Pés plantados, molas que assentam, rosto, chegada, gestos e marcas no chão.
func gestos(L: Luta) -> void:
	L.modos.comecar("treino"); var P := L.P; P.x = 0; P.z = 0; var c := P.corpo
	diz(L.agora - P.chegou < 0.1, "quem renasce chega do alto"); L.quadro(1 / 60.0); diz(P.no.position.y > 5, "começa a queda no ar"); roda(L, 1.2); diz(absf(P.no.position.y) < 0.01, "e pousa no chão")
	c._gesto = []; P.ocioso = 1e9; roda(L, 1.0)
	var antes := [c._pe[0].p, c._pe[1].p]; roda(L, 1.5); diz((c._pe[0].p as Vector3).distance_to(antes[0]) < 0.02 and (c._pe[1].p as Vector3).distance_to(antes[1]) < 0.02, "parado, o pé não escorrega")
	var pior := 0.0; var passos := 0
	for i in 90: # empurrado devagar: o pé fica no lugar ou está no meio de um passo
		var d := [c._pe[0].p, c._pe[1].p]; var k := [c._pe[0].k, c._pe[1].k]; P.x += 0.05; L.quadro(1 / 60.0)
		for q in 2:
			if k[q] >= 1.0 and c._pe[q].k >= 1.0: pior = maxf(pior, (c._pe[q].p as Vector3).distance_to(d[q]))
			elif k[q] >= 1.0: passos += 1
	diz(pior < 0.001 and passos >= 4, "pé plantado não desliza (%.3f) e dá passos (%d)" % [pior, passos])
	for f in 40: c.bater(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)), 2.0); c.esmagar(-3); L.quadro([0.016, 0.05, 0.033][f % 3]); diz(c._sac.is_finite() and c._sac.length() < 1.7 and absf(c._esm) < 0.23 and c._bal.length() < 0.27, "molas dentro do limite")
	roda(L, 2.0); diz(c._sac.length() < 0.02 and absf(c._esm) < 0.01 and absf(c._vs.tw) < 0.1, "molas assentam")
	c.olhos = 1; var fechou := false
	for i in 60 * 8: L.quadro(1 / 60.0); if c._olhos < 0.4: fechou = true
	diz(fechou, "pisca")
	for a in Dados.ARMAS: # floreio e saque de cada arma, de ponta a ponta, sem ossos estragados
		P.equipar(a, false); for g in (Poses.FLOREIO[a.fam] as Array) + [Poses.SAQUE]:
			c.gesto(g); var bom := true
			var n := 0
			while not c._gesto.is_empty() and n < 80:
				n += 1; L.quadro(0.07)
				for b in [8, 9, 10, 12, 13, 14, 17, 22]: bom = bom and c.sk.get_bone_global_pose(b).is_finite()
			diz(bom and n > 5 and n < 80, "floreio de " + a.id)
	var m := L.fx.marcas; L.esquivar(P, 1, 0); roda(L, 0.6); diz(m._i > 0, "o dash risca o chão"); L.limpar(); diz(m._i == 0, "trocar de luta limpa o chão")
	var b := L.modos.bots()[0]; L.modos.por(b, P.x + 3, P.z); b.tipo = "x"; roda(L, 1.5); b.prot = 0; P.prot = 0; b.encenar("Gesto_Vitoria", 5); L.quadro(0.016); diz(b.gesto != "", "encena"); L.acertar(P, b, {"dmg": 1.0}); roda(L, 0.1); diz(b.gesto == "", "golpe interrompe o gesto"); b.tipo = "b"; L.modos.banco(b)
	var t := Time.get_ticks_usec(); for i in 600: P.posar(1 / 60.0)
	print("posar: %d us" % ((Time.get_ticks_usec() - t) / 600)); P.equipar(Dados.ARMAS[0], false)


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
	# cena de finalização: começa, pausa com ela aberta, pula com o dedo e devolve os controles
	j.telas.voltar(); await espera(0.1); Salvo.cenas = 0; var alvo := L.modos.bots()[0]; L.modos.renascer(alvo); alvo.tipo = "x"; alvo.prot = 0; alvo.vida = 1; L.P.x = 0; L.P.z = 0; alvo.x = 0; alvo.z = -5; dedo(1, Vector2(150, 500), true); arrasta(1, Vector2(150, 430), Vector2(0, -70))
	L.acertar(L.P, alvo, {"dmg": 50.0, "skill": true}); await espera(0.6); diz(L.cena.ativa and L.cena.t > 0.1, "cena roda na tela: ativa %s t %.2f morto %s vida %.0f pausa %s tela %s p %s %s" % [L.cena.ativa, L.cena.t, alvo.morto, alvo.vida, L.pausado, j.telas.atual, L.P.pos(), alvo.pos()]); dedo(2, h._b.atk[0], true); dedo(2, h._b.atk[0], false); diz(not L.quer.atk and L.cena.ativa, "botões de luta não valem na cena")
	j.telas.voltar(); await espera(0.1); var ct := L.cena.t; await espera(0.3); diz(j.telas.atual == "pausa" and L.cena.t == ct, "pausa segura a cena"); j.telas.voltar(); await espera(0.1); dedo(1, Vector2.ZERO, false); dedo(1, Vector2(150, 500), true); arrasta(1, Vector2(150, 430), Vector2(0, -70)); diz(L.cena.ativa, "segurar o direcional não pula")
	dedo(2, h._pular(), true); dedo(2, h._pular(), false); await tempo(L, 0.3); diz(not L.cena.ativa and alvo.morto and alvo.rag != null and alvo.no.visible, "pular com o dedo; corpo fica no chão"); de = Vector2(L.P.x, L.P.z); await tempo(L, 0.4); diz(Vector2(L.P.x, L.P.z).distance_to(de) > 2, "o direcional segurado na cena vale depois"); Salvo.coins = 900; dedo(1, Vector2.ZERO, false); alvo.tipo = "b"; j.telas.voltar(); diz(j.telas.atual == "pausa", "pausa de novo")
	for t in Telas.ABAS: j.telas.volta = "pausa"; j.telas.abrir(t[0]); await espera(0.05); diz(j.telas._corpo.get_child_count() > 0, "aba " + t[1])
	j.telas.abrir("loja"); await espera(0.05); diz(await aperta(j, "500 moedas") and Salvo.coins == 400 and Salvo.sorte() == 2.0, "comprar sorte")
	j.telas.voltar(); j.telas.abrir("visual"); await espera(0.05); diz(await aperta(j, "Raposa") and Salvo.look.hat == Boneco.CHAPEUS.find("Raposa"), "trocar a cabeça")
	Salvo.left = true; h.medir(); diz(h._b.atk[0].x < 200, "modo canhoto espelha"); j.menu(); await espera(0.1); j.telas.voltar(); await espera(0.1); diz(j.telas.get_node_or_null("Pergunta") != null, "voltar no título pergunta antes de sair"); j.telas.voltar(); await espera(0.1); diz(j.telas.get_node_or_null("Pergunta") == null and j.telas.atual == "titulo", "voltar cancela a pergunta")
	# rolar com o dedo não pode apertar o cartão que está embaixo
	Salvo.left = false; j.telas.abrir("indice"); await espera(0.2); var s: ScrollContainer = j.telas.find_children("*", "ScrollContainer", true, false)[0]; var c := s.get_global_rect().get_center(); dedo(0, c, true)
	for i in 8: arrasta(0, c - Vector2(0, 20 * (i + 1)), Vector2(0, -20)); await get_tree().process_frame
	dedo(0, c - Vector2(0, 160), false); await espera(0.2); diz(s.scroll_vertical > 60 and j.telas.atual == "indice", "rolagem com o dedo: %d" % s.scroll_vertical)
