class_name Modos
extends RefCounted
## Arena livre, duelo, sobrevivência e treino.

const LISTA := {"livre": ["Arena livre", "7 adversários, sem fim. Entre e saia pelo portal.", "arena"], "duelo": ["Duelo", "Um contra um. Vence quem fizer 3 pontos.", "duelo"], "onda": ["Sobrevivência", "Ondas cada vez maiores, com chefe a cada 5.", "onda"], "treino": ["Treino", "Só você e os bonecos, sem pressa.", "treino"]}
var L: Luta
var nome := "menu"
var M := {}


func _init(l: Luta) -> void: L = l; _novo()
func _novo() -> void: M = {"go": 0.0, "t0": L.agora, "kills": 0, "dmg": 0.0, "parry": 0, "streak": 0, "me": 0, "foe": 0, "wave": 0, "falta": 0, "nome": "", "arma": null, "var": false, "acabou": false}
func dentro(x: float, z: float) -> bool: return Mundo.dentro(x, z, L.mundo.fechado)
func bots() -> Array[Lutador]: return L.F.filter(func(f): return f.tipo == "b")
func banco(b: Lutador) -> void: b.fora = true; b.morto = true; b.no.visible = false; b.chefe = false; b.vida_max = 100; b.tam = 1.0


func _poeira(t: Lutador) -> void: L.fx.faiscas(Vector3(t.x, 1, t.z), Color("f3e6cc"), 12, 9, 0.8, 0.7, -3)

func renascer(t: Lutador) -> void:
	if t.morto and t.rag: _poeira(t)
	t.zerar(); t.fora = false; t.prot = L.agora + 3; t.chegou = L.agora; t._pousou = false
	if t.eu: t.x = randf_range(-6, 6); t.z = 72; t.yaw = PI; L.cam.yaw = PI
	else:
		var a := randf() * TAU; var r := randf_range(20, 50); t.x = sin(a) * r; t.z = cos(a) * r - 5; t.nome = Lutador.NOMES.pick_random(); t.cd = {0: 0.0, 1: 0.0, "dash": 0.0}; Cerebro.armar(L, t)


func por(b: Lutador, x: float, z: float) -> void: renascer(b); b.x = x; b.z = z; b.prot = L.agora + 1; b.yaw = b.ang(L.P)


func comecar(k: String) -> void:
	L.limpar()
	for b in bots(): banco(b)
	nome = k; L.mundo.fechado = k in ["duelo", "onda"]; var P := L.P; P.cd = {0: 0.0, 1: 0.0, "dash": 0.0}; renascer(P); P.prot = 0; P.seq = 0; L.pausa_golpe = 0; L.camera_lenta = 0; L.quer = {"atk": false, "block": false}; L.cam.cortar()
	_novo()
	match k:
		"menu":
			P.x = 0; P.z = 71; P.yaw = 0
			for b in bots().slice(0, 4): renascer(b); b.prot = 0
		"livre": for b in bots(): renascer(b); b.prot = 0
		"treino": P.z = 78; P.yaw = 0; L.cam.yaw = 0
		"duelo": rodada()
		"onda": P.x = 0; P.z = 0; proxima()
	Som.musica("musica_menu" if k in ["menu", "treino"] else "musica_luta")


func contar(s: int) -> void:
	M.go = L.agora + s
	for i in s: L.depois(i, func(): L.grande.emit(str(s - i)); Som.toca("tique"))
	L.depois(s, func(): L.grande.emit("Lute!"); Som.toca("gongo", 0.8))


func rodada() -> void:
	var b := bots()[0]; var P := L.P; renascer(P); P.prot = 0; P.x = 0; P.z = 14; P.yaw = PI; L.cam.yaw = PI; por(b, 0, -14); b.prot = 0; b.pericia = minf(1, b.pericia + 0.12)
	if M.arma != null: b.equipar(M.arma, M["var"])
	else: M.arma = b.a; M["var"] = b.varia; M.nome = b.nome
	b.nome = M.nome; b.foco = P; contar(3)
	L.depois(0.75, func(): b.encenar(["Gesto_Reverencia", "Gesto_Provocacao", "Pose_Bracos_Cruzados"][(M.me + M.foe) % 3], 1.9, 1.5); P.corpo.gesto(Poses.SAQUE))


func proxima() -> void:
	M.wave += 1; var chefe: bool = M.wave % 5 == 0; var n := 1 + mini(3, M.wave / 5) if chefe else mini(7, 1 + ceili(M.wave * 0.7)); var P := L.P
	P.vida = minf(100, P.vida + 35); M.falta = n
	L.aviso.emit("Onda %d" % M.wave, "Um chefe entrou na arena" if chefe else ("%d inimigos" % n if n > 1 else "1 inimigo"), Color("6a2f96") if chefe else Color("b8262b")); Som.toca("gongo" if chefe else "tique")
	var l := bots()
	for b in l: if not b.fora: _poeira(b); banco(b)  # os corpos ficam caídos até a onda seguinte
	for i in n:
		var b := l[i]; var a := float(i) / n * TAU + randf(); b.chefe = chefe and i == 0; b.vida_max = 220.0 + M.wave * 12 if b.chefe else 55.0 + minf(45, M.wave * 5); b.tam = 1.6 if b.chefe else 1.0
		por(b, sin(a) * 38, cos(a) * 38)
		if b.chefe: b.nome = ["Ogro de Ferro", "General Caído", "Guardião do Portal", "Mestre das Mil Lâminas"].pick_random(); b.equipar((Dados.POOL[4] + Dados.POOL[5] + Dados.POOL[6]).pick_random(), true)
		b.pericia = clampf(0.2 + M.wave * 0.035 + [-0.15, 0.0, 0.15][Salvo.dif], 0.1, 0.95); b.poder = (1.1 if b.chefe else 0.62 + minf(0.4, M.wave * 0.03)) * [0.75, 1.0, 1.15][Salvo.dif]; b.foco = P


func derrotou(a: Lutador, t: Lutador) -> void:
	if t.eu: t.seq = 0; Som.vibra(140); L.aviso.emit("Derrotado por " + a.nome, a.a.name, Color("b8262b")); return
	if not a.eu: return
	var w := Salvo.ficha(a.a.id); w.k += 1; Salvo.kills += 1; M.kills += 1; Salvo.score += 2 if Salvo.dobro() else 1; Salvo.coins += 10; a.seq += 1; M.streak = maxi(M.streak, a.seq); Salvo.marcar()
	if w.k == 100: L.aviso.emit("Variação liberada!", a.a.skin.name, Color(a.a.skin.c2)); Som.toca("raro")
	Salvo.ev("streak", a.seq); L.evento.emit("kill")
	var i := [3, 5, 10, 15, 20].find(a.seq)
	if i >= 0: L.aviso.emit("Sequência de %d" % a.seq, ["Boa!", "Imparável", "Lenda da arena", "Sem rival", "Mil lâminas"][i], Color("b8262b"))


func caiu(t: Lutador) -> void:
	if nome == "duelo":
		if t.eu: M.foe += 1
		else: M.me += 1
		var fim: bool = maxi(M.me, M.foe) >= 3; var q: Lutador = bots()[0] if t.eu else L.P
		L.depois(1.0, func(): if not q.morto: q.encenar("Gesto_Vitoria" if fim else "Reacao_Comemoracao", 1.6))
		L.depois(2.6, func(): if fim: terminar(M.me > M.foe) else: rodada())
	elif nome == "onda":
		if t.eu: L.depois(2.4, func(): terminar(false)); return
		M.falta -= 1
		if M.falta < 1: L.depois(3, func(): if not L.P.morto: proxima())
	else: L.depois(3.2 if t.eu else 5.0, func(): renascer(t))


func terminar(venceu: bool) -> void:
	if M.acabou: return
	M.acabou = true; var bonus := 0; var recorde := false
	if nome == "duelo" and venceu: bonus = [20, 40, 70][Salvo.dif]; Salvo.rec.duelo += 1
	if nome == "onda": var w: int = M.wave - 1; bonus = w * 6; recorde = w > Salvo.rec.onda; Salvo.rec.onda = maxi(Salvo.rec.onda, w)
	Salvo.coins += bonus; Salvo.marcar(); Salvo.gravar(); Som.toca("vitoria" if venceu or recorde else "derrota")
	L.fim.emit({"modo": nome, "venceu": venceu, "bonus": bonus, "recorde": recorde, "M": M.duplicate(), "tempo": L.agora - M.t0})
