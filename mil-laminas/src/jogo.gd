extends Node
## Junta tudo: a luta, os botões e os menus.

var L: Luta
var hud: Hud
var telas: Telas
var _nivel := 2
var _fps_t := 0.0
var _quadros := 0
var _auto_t := 0.0


func _ready() -> void:
	get_tree().auto_accept_quit = false
	Engine.max_fps = 60
	var c := CanvasLayer.new(); L = Luta.new(); add_child(L); add_child(c)
	hud = Hud.new(); hud.L = L; c.add_child(hud); telas = Telas.new(); telas.L = L; telas.jogo = self; c.add_child(telas)
	hud.abrir.connect(func(t): if t == "girar_ja": girar() elif t == "pausa": telas.abrir("pausa") else: telas.volta = ""; telas.abrir(t))
	L.fim.connect(func(r): telas.abrir("resultado", r))
	Salvo.missao_pronta.connect(func(): hud.ganhou("Missão completa! Resgate no menu.", Color("ffd23c"), Tema.icone("missao")))
	get_tree().root.size_changed.connect(_medir); graficos(); _medir(); menu()


func _medir() -> void: hud.medir(); telas.marg = hud.marg; if telas.atual != "" and telas.atual != "resultado": telas.abrir(telas.atual)
func menu() -> void: L.modos.comecar("menu"); L.P.corpo.vestir(Salvo.visual()); telas.volta = "titulo"; telas.abrir("titulo")
func jogar(k: String) -> void: L.modos.comecar(k); telas.abrir("")


func mudou_tela() -> void:
	var a := telas.atual; hud.visible = a == ""; L.pausado = a != "" and L.modos.nome != "menu"; hud.soltar()
	if a == "pausa": Salvo.gravar()


func girar() -> void:
	if not telas.pode_girar(): return
	var r := Salvo.girar(); var a: Dictionary = r.a; telas.girou(r); L.evento.emit("spin")
	var mostra := func():
		if a.rar >= 4: Som.toca("raro"); Som.vibra(80)
		else: Som.toca("ganhou", 0.7)
	if telas.atual == "giro": get_tree().create_timer(1.25).timeout.connect(mostra)
	else: mostra.call(); hud.ganhou(a.name + (", nova!" if r.novo else ""), Tema.rar(a.rar, true), Tema.arma(a))


## Níveis: 2 alto, 1 médio (sem contorno longe do alto custo), 0 leve. Em automático, começa alto e desce se faltar fôlego.
func graficos() -> void:
	_nivel = 2 if Salvo.graf < 0 else Salvo.graf; _aplicar()

func _aplicar() -> void:
	L.mundo.qualidade(_nivel); L.fx.nivel = _nivel; Corpo.com_contorno = _nivel > 0
	for f in L.F: if f.corpo: f.corpo.desenhar_contorno(_nivel > 0)
	var v := get_viewport(); var alt := float(DisplayServer.window_get_size().y); v.msaa_3d = Viewport.MSAA_2X if _nivel == 2 else Viewport.MSAA_DISABLED
	v.scaling_3d_scale = clampf([600.0, 760.0, 1080.0][_nivel] / maxf(alt, 1), 0.4, 1.0); _auto_t = -4.0


func _process(dt: float) -> void:
	if Salvo.auto and telas.pode_girar() and telas.atual in ["", "giro"] and L.modos.nome != "menu" or (Salvo.auto and telas.atual == "giro" and telas.pode_girar()): girar()
	if Salvo.graf >= 0: return
	_auto_t += dt
	if _auto_t < 0: _quadros = 0; _fps_t = 0; return
	_quadros += 1; _fps_t += dt
	if _fps_t >= 4:
		if _quadros / _fps_t < 42 and _nivel > 0: _nivel -= 1; _aplicar()
		_quadros = 0; _fps_t = 0


func _notification(q: int) -> void:
	if q == NOTIFICATION_WM_GO_BACK_REQUEST and telas: telas.voltar()
	elif q == NOTIFICATION_WM_CLOSE_REQUEST: Salvo.gravar(); get_tree().quit()
	elif q == NOTIFICATION_APPLICATION_PAUSED and telas and telas.atual == "" : telas.abrir("pausa")


func _unhandled_key_input(e: InputEvent) -> void:  # teclado, só para testar no computador
	if not e.pressed or e.echo: return
	if e.keycode == KEY_ESCAPE: telas.voltar()
	elif telas.atual == "":
		match e.keycode:
			KEY_Q: L.esquivar(L.P, L.mover.x, L.mover.y)
			KEY_1: L.hab.usar(L.P, 0)
			KEY_2: L.hab.usar(L.P, 1)
			KEY_G: girar()
