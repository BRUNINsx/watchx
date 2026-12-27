class_name Telas
extends Control
## Menus: título, modos, pausa, resultado, visual e o livro com girar, arsenal, índice, missões, loja e ajustes.

const ABAS := [["giro", "Girar", "giro"], ["arsenal", "Arsenal", "espada"], ["indice", "Índice", "livro"], ["missoes", "Missões", "missao"], ["loja", "Loja", "loja"], ["ajustes", "Ajustes", "ajuste"]]
const CABECAS := ["Faixa", "Chapéu", "Elmo", "Raposa", "Ninja", "Coque"]
const DIFS := ["Fácil", "Normal", "Difícil"]
var L: Luta
var jogo: Node
var atual := ""         ## tela aberta; vazio = lutando
var volta := ""         ## para onde o livro volta
var marg := Vector4(20, 14, 20, 14)
var _aba := ""
var _corpo: Container
var _sel := ""
var _filtro := -1
var _hist: Array = []
var _roleta: Roleta
var _giro_ok := 0.0     ## quando o próximo giro libera
var _bot_giro: Button
var _res := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); theme = Tema.tema(); mouse_filter = MOUSE_FILTER_IGNORE


func _process(_d: float) -> void:
	if _bot_giro and is_instance_valid(_bot_giro):
		var f := _giro_ok - Time.get_ticks_msec() / 1000.0; _bot_giro.disabled = f > 0; _bot_giro.text = "Girar" if f <= 0 else "%.1f" % f


func fundo(c: Color) -> void:
	var r := ColorRect.new(); r.color = c; r.set_anchors_and_offsets_preset(PRESET_FULL_RECT); r.mouse_filter = MOUSE_FILTER_STOP; add_child(r)


func area() -> MarginContainer:
	var m := MarginContainer.new(); m.set_anchors_and_offsets_preset(PRESET_FULL_RECT); m.mouse_filter = MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", int(marg.x + 10)); m.add_theme_constant_override("margin_top", int(marg.y + 4)); m.add_theme_constant_override("margin_right", int(marg.z + 10)); m.add_theme_constant_override("margin_bottom", int(marg.w + 4)); add_child(m); return m


func abrir(t: String, dados := {}) -> void:
	Tema.limpar(self); _bot_giro = null; _roleta = null; atual = t; L.cam.vitrine = t
	if t in ["titulo", "modos", "visual"] or t == "": _aba = ""
	match t:
		"titulo": _titulo()
		"modos": _modos()
		"pausa": _pausa()
		"resultado": _resultado(dados)
		"visual": _visual()
		"giro", "arsenal", "indice", "missoes", "loja", "ajustes": _livro(t)
	if t != "":
		modulate.a = 0; create_tween().tween_property(self, "modulate:a", 1.0, 0.14); _animar(t)
	jogo.mudou_tela()


## Cada tela entra do seu jeito.
func _animar(t: String) -> void:
	var bt := find_children("*", "Button", true, false).filter(func(b): return not b is CheckBox)
	match t:
		"titulo": Tema.entrar(bt, Vector2(-70, 0), 0.045, 0.10)
		"modos": Tema.entrar(bt, Vector2(0, 60), 0.05)
		"pausa", "resultado":
			var pa := find_children("*", "PanelContainer", true, false); if pa: var p: Control = pa[0]; p.offset_transform_enabled = true; p.offset_transform_visual_only = true; p.offset_transform_pivot_ratio = Vector2(0.5, 0.5); p.offset_transform_scale = Vector2(0.86, 0.86); p.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(p, "offset_transform_scale", Vector2.ONE, 0.28)
			Tema.entrar(bt, Vector2(0, 18), 0.03, 0.08)
		"visual": pass
		_: if _corpo: Tema.entrar(_corpo.get_children(), Vector2(44, 0), 0.05)


func _bolinha(b: Button) -> Button:
	if Salvo.ms.any(func(m): return m.v >= m.n):
		var p := Panel.new(); p.add_theme_stylebox_override("panel", Tema.caixa(Color("ffd23c"), 9, Tema.LACA2, 2)); p.anchor_left = 1; p.anchor_right = 1; p.offset_left = -13; p.offset_right = 5; p.offset_top = -5; p.offset_bottom = 13; p.mouse_filter = MOUSE_FILTER_IGNORE; b.add_child(p)
		p.offset_transform_enabled = true; p.offset_transform_pivot_ratio = Vector2(0.5, 0.5); var w := p.create_tween().set_loops(); w.tween_property(p, "offset_transform_scale", Vector2.ONE * 1.3, 0.45).set_trans(Tween.TRANS_SINE); w.tween_property(p, "offset_transform_scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_SINE)
	return b


func _titulo() -> void:
	var sombra := Sombra.new(); sombra.set_anchors_and_offsets_preset(PRESET_FULL_RECT); sombra.mouse_filter = MOUSE_FILTER_IGNORE; add_child(sombra)
	var a := area(); var linha := Tema.pilha(false, 0); a.add_child(linha)
	var esq := Tema.pilha(true, 12); esq.custom_minimum_size.x = 500; esq.alignment = BoxContainer.ALIGNMENT_CENTER; linha.add_child(esq)
	var logo := Logo.new(); logo.custom_minimum_size = Vector2(500, 190); esq.add_child(logo)
	var arma: String = L.P.a.skin.name if L.P.varia else L.P.a.name
	esq.add_child(Tema.contornar(Tema.rotulo("Com %s, %s kills" % [arma, Tema.milhar(Salvo.kills)], 19, Tema.PAPEL, Tema.forte), 7))
	var j := Tema.botao("Jogar", func(): abrir("modos"), "pri", "", 34); j.custom_minimum_size.y = 86; j.add_theme_font_override("font", Tema.titulo); esq.add_child(j)
	var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 10); esq.add_child(g)
	for t in [["giro", "Girar", "giro"], ["arsenal", "Arsenal", "espada"], ["visual", "Visual", "pessoa"], ["missoes", "Missões", "missao"], ["loja", "Loja", "loja"], ["ajustes", "Ajustes", "ajuste"]]:
		var b := Tema.botao(t[1], func(): volta = "titulo"; abrir(t[0]), "esc", t[2], 19); b.size_flags_horizontal = SIZE_EXPAND_FILL; b.custom_minimum_size.y = 64; g.add_child(b)
		if t[0] == "missoes": _bolinha(b)
	var esp := Control.new(); esp.size_flags_horizontal = SIZE_EXPAND_FILL; esp.mouse_filter = MOUSE_FILTER_IGNORE; linha.add_child(esp)
	var p := Tema.painel(Color(Tema.TINTA, 0.75), 8, Color(Tema.OURO, 0.6), 2, 16, 8); p.add_child(Tema.moedas(Salvo.coins)); p.size_flags_vertical = SIZE_SHRINK_BEGIN; linha.add_child(p)


func _cabeca(t: String, fn: Callable) -> BoxContainer:
	var v := Tema.botao("Voltar", fn, "esc", "volta", 19); v.custom_minimum_size.y = 52
	var c := Tema.pilha(false, 18, [v, Tema.contornar(Tema.rotulo(t, 32, Tema.PAPEL, Tema.titulo), 10)]); return c


func _modos() -> void:
	fundo(Color(0.09, 0.04, 0.06, 0.55)); var a := area(); var c := Tema.pilha(true, 14); a.add_child(c); c.add_child(_cabeca("Escolha o modo", func(): abrir("titulo")))
	var l := Tema.pilha(false, 16); l.size_flags_vertical = SIZE_EXPAND_FILL; c.add_child(l); var cores := {"livre": "b3242b", "duelo": "1f5a66", "onda": "5a2a7a", "treino": "a5711a"}
	for k in Modos.LISTA:
		var m: Array = Modos.LISTA[k]; var b := Button.new(); b.focus_mode = FOCUS_NONE; b.size_flags_horizontal = SIZE_EXPAND_FILL; b.size_flags_vertical = SIZE_EXPAND_FILL; b.clip_contents = true
		for e in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(e, Tema.caixa(Tema.PAPEL if e != "pressed" else Tema.PAPEL2, 8, Color(cores[k]), 3, 0, 0, 10))
		b.pressed.connect(func(): Som.toca("toque", 0.7); jogo.jogar(k)); Tema.mola(b); l.add_child(b)
		var q := Faixa.new(); q.cor = Color(cores[k]); q.ic = Tema.icone(m[2]); q.set_anchors_and_offsets_preset(PRESET_FULL_RECT); q.mouse_filter = MOUSE_FILTER_IGNORE; b.add_child(q)
		var rec := "" if not Salvo.rec.has(k) or Salvo.rec[k] < 1 else ("Recorde: onda %d" % Salvo.rec.onda if k == "onda" else ("%d vitórias" % Salvo.rec.duelo if Salvo.rec.duelo > 1 else "1 vitória"))
		var t := Tema.pilha(true, 6); t.set_anchors_and_offsets_preset(PRESET_FULL_RECT); t.anchor_top = 0.60; t.offset_left = 18; t.offset_right = -18; t.offset_bottom = -20; t.mouse_filter = MOUSE_FILTER_IGNORE; b.add_child(t)
		t.add_child(Tema.rotulo(m[0], 25, Tema.TEXTO, Tema.titulo, true)); t.add_child(Tema.rotulo(m[1], 20, Tema.FRACO, Tema.texto, true))
		if rec != "": t.add_child(Tema.rotulo(rec, 17, Color(cores[k]), Tema.forte))
	var d := Tema.pilha(false, 10, [Tema.contornar(Tema.rotulo("Adversários", 20, Tema.PAPEL, Tema.forte), 7)]); c.add_child(d); _escolha(d, DIFS, Salvo.dif, func(i): Salvo.dif = i; Salvo.marcar())


## fileira em que só um fica marcado
func _escolha(onde: Container, nomes: Array, marcado: int, fn: Callable, tam := 18) -> void:
	var g := ButtonGroup.new()
	for i in nomes.size():
		var b := Tema.botao(nomes[i], func(): fn.call(i), "chip", "", tam); b.button_group = g; b.button_pressed = i == marcado; onde.add_child(b)


func _centro(larg: float) -> VBoxContainer:
	var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(PRESET_FULL_RECT); c.mouse_filter = MOUSE_FILTER_IGNORE; add_child(c)
	var p := Tema.painel(Tema.PAPEL, 12, Tema.LACA, 4, 34, 26); p.custom_minimum_size.x = larg; c.add_child(p); var v := Tema.pilha(true, 14); p.add_child(v); return v


func _pausa() -> void:
	fundo(Color(0.09, 0.04, 0.06, 0.62)); var v := _centro(560); var t := Tema.rotulo("Pausado", 36, Tema.LACA, Tema.titulo); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t)
	var c := Tema.botao("Continuar", func(): abrir(""), "pri", "", 26); c.custom_minimum_size.y = 70; v.add_child(c)
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 12); g.add_theme_constant_override("v_separation", 12); v.add_child(g)
	for q in [["Arsenal", "espada", "arsenal"], ["Girar", "giro", "giro"], ["Missões", "missao", "missoes"], ["Ajustes", "ajuste", "ajustes"]]:
		var b := Tema.botao(q[0], func(): volta = "pausa"; abrir(q[2]), "claro", q[1]); b.size_flags_horizontal = SIZE_EXPAND_FILL; g.add_child(b); if q[2] == "missoes": _bolinha(b)
	if L.modos.nome in ["duelo", "onda"]: v.add_child(Tema.botao("Recomeçar", func(): jogo.jogar(L.modos.nome)))
	v.add_child(Tema.botao("Sair para o menu", func(): jogo.menu()))


func _resultado(r: Dictionary) -> void:
	_res = r; var M: Dictionary = r.M; var onda: bool = r.modo == "onda"; var bom: bool = r.venceu or r.recorde
	fundo(Color(0.09, 0.04, 0.06, 0.62)); var v := _centro(640); var t := Tema.rotulo("Onda %d" % M.wave if onda else ("Vitória!" if r.venceu else "Derrota"), 46, Tema.LACA if bom else Tema.TEXTO, Tema.titulo); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t)
	var s := Tema.rotulo((("Novo recorde: %d ondas vencidas" if r.recorde else "Ondas vencidas: %d") % (M.wave - 1)) if onda else "Você %d × %d %s" % [M.me, M.foe, M.nome], 21, Tema.TEXTO, Tema.forte); s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(s)
	var l := Tema.pilha(false, 12); v.add_child(l)
	for q in [[str(M.kills), "kills"], [str(roundi(M.dmg)), "dano"], [str(M.parry), "parries"], ["%d:%02d" % [int(r.tempo) / 60, int(r.tempo) % 60], "tempo"]]: l.add_child(_numero(q[0], q[1], true))
	var m := Tema.moedas(M.kills * 10 + r.bonus, Tema.TEXTO, 26); m.alignment = BoxContainer.ALIGNMENT_CENTER; if r.bonus: m.add_child(Tema.rotulo("com bônus de %d" % r.bonus, 17, Tema.FRACO)); v.add_child(m)
	var b := Tema.pilha(false, 12); v.add_child(b)
	for q in [["Jogar de novo", "pri", func(): jogo.jogar(r.modo)], ["Menu", "claro", func(): jogo.menu()]]: var x := Tema.botao(q[0], q[2], q[1]); x.size_flags_horizontal = SIZE_EXPAND_FILL; b.add_child(x)


func _numero(a: String, b: String, conta := false) -> Control:
	var p := Tema.painel(Color("fffaf0"), 8, Tema.PAPEL2, 2, 10, 8); p.size_flags_horizontal = SIZE_EXPAND_FILL; var x := Tema.rotulo(a, 28, Tema.TEXTO, Tema.titulo); var y := Tema.rotulo(b, 16, Tema.FRACO); x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; y.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; p.add_child(Tema.pilha(true, 0, [x, y]))
	if conta and a.is_valid_int() and int(a) > 0: x.ready.connect(func(): var t := x.create_tween(); t.tween_method(func(v: float): x.text = str(roundi(v)), 0.0, float(a), 0.7).set_delay(0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC))
	return p


func _rolagem(pai: Container) -> VBoxContainer:
	var s := ScrollContainer.new(); s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; s.size_flags_horizontal = SIZE_EXPAND_FILL; s.size_flags_vertical = SIZE_EXPAND_FILL; s.scroll_deadzone = 12; pai.add_child(s)
	var m := MarginContainer.new(); m.size_flags_horizontal = SIZE_EXPAND_FILL; m.add_theme_constant_override("margin_right", 14); m.mouse_filter = MOUSE_FILTER_PASS; s.add_child(m); var v := Tema.pilha(true, 12); m.add_child(v); return v


func _visual() -> void:
	var a := area(); var l := Tema.pilha(false, 0); a.add_child(l); var v := Tema.botao("Voltar", func(): abrir("titulo"), "esc", "volta", 19); v.size_flags_vertical = SIZE_SHRINK_BEGIN; l.add_child(v)
	var e := Control.new(); e.size_flags_horizontal = SIZE_EXPAND_FILL; e.mouse_filter = MOUSE_FILTER_IGNORE; l.add_child(e)
	var p := Tema.painel(Tema.PAPEL, 12, Tema.LACA, 3, 22, 16); p.custom_minimum_size.x = 590; l.add_child(p); var c := _rolagem(p); c.add_theme_constant_override("separation", 8)
	c.add_child(Tema.rotulo("Cabeça", 19, Tema.TEXTO, Tema.forte)); var f := HFlowContainer.new(); f.add_theme_constant_override("h_separation", 8); f.add_theme_constant_override("v_separation", 8); c.add_child(f); _escolha(f, Boneco.CHAPEUS, Salvo.look.hat, _muda.bind("hat"), 16)
	for q in [["cloth", "Roupa", Boneco.ROUPA], ["trim", "Detalhes", Boneco.DETALHE], ["pants", "Calça", Boneco.CALCA], ["skin", "Pele", Boneco.PELE], ["hair", "Cabelo", Boneco.CABELO]]:
		c.add_child(Tema.rotulo(q[1], 19, Tema.TEXTO, Tema.forte)); var h := Tema.pilha(false, 10); c.add_child(h); var g := ButtonGroup.new()
		for i in q[2].size():
			var b := Button.new(); b.toggle_mode = true; b.button_group = g; b.focus_mode = FOCUS_NONE; b.custom_minimum_size = Vector2(52, 46); b.mouse_filter = MOUSE_FILTER_PASS
			for w in ["normal", "hover"]: b.add_theme_stylebox_override(w, Tema.caixa(Color(q[2][i]), 8, Color("cdb68e"), 2))
			for w in ["pressed", "hover_pressed"]: b.add_theme_stylebox_override(w, Tema.caixa(Color(q[2][i]), 8, Tema.LACA, 5))
			b.button_pressed = Salvo.look[q[0]] == i; b.pressed.connect(func(): Som.toca("toque", 0.5); _muda(i, q[0])); h.add_child(b)
	c.add_child(Tema.rotulo("Cachecol", 19, Tema.TEXTO, Tema.forte)); var k := Tema.pilha(false, 8); c.add_child(k); _escolha(k, ["Sem", "Com"], Salvo.look.scarf, _muda.bind("scarf"))

func _muda(i: int, k: String) -> void: Salvo.look[k] = i; Salvo.marcar(); L.P.corpo.vestir(Salvo.visual())


# ---------- livro ----------
func _livro(t: String) -> void:
	_aba = t; fundo(Color(0.09, 0.04, 0.06, 0.72)); var a := area(); var l := Tema.pilha(false, 0); a.add_child(l)
	var ab := Tema.pilha(true, 8); ab.custom_minimum_size.x = 176; l.add_child(ab)
	var v := Tema.botao("Voltar", fechar_livro, "esc", "volta", 19); ab.add_child(v)
	for q in ABAS:
		var b := Tema.botao(q[1], func(): abrir(q[0]), "claro" if q[0] == t else "esc", q[2], 19); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.size_flags_vertical = SIZE_EXPAND_FILL; b.custom_minimum_size.y = 50; ab.add_child(b); if q[0] == "missoes": _bolinha(b)
	var e := Control.new(); e.custom_minimum_size.x = 12; l.add_child(e)
	var p := Tema.painel(Tema.PAPEL, 12, Tema.LACA, 3, 20, 14); p.size_flags_horizontal = SIZE_EXPAND_FILL; l.add_child(p); _corpo = Tema.pilha(true, 10); p.add_child(_corpo); _encher()


func _encher() -> void:
	var rol := 0
	for f in _corpo.find_children("*", "ScrollContainer", true, false): rol = maxi(rol, f.scroll_vertical)
	Tema.limpar(_corpo); _bot_giro = null; _roleta = null; call("_aba_" + _aba)
	if rol:
		await get_tree().process_frame
		if is_instance_valid(_corpo): for f in _corpo.find_children("*", "ScrollContainer", true, false): f.scroll_vertical = rol


func fechar_livro() -> void: abrir(volta)
func _titulo_aba(t: String) -> void:
	var c := Tema.pilha(false, 10); var x := Tema.rotulo(t, 27, Tema.LACA, Tema.titulo); x.size_flags_horizontal = SIZE_EXPAND_FILL; c.add_child(x); c.add_child(Tema.moedas(Salvo.coins, Tema.TEXTO, 21)); _corpo.add_child(c)


func _aba_giro() -> void:
	_titulo_aba("Girar"); var l := Tema.pilha(false, 18); l.size_flags_vertical = SIZE_EXPAND_FILL; _corpo.add_child(l); var e := Tema.pilha(true, 10); e.size_flags_horizontal = SIZE_EXPAND_FILL; e.size_flags_stretch_ratio = 2.1; l.add_child(e)
	_roleta = Roleta.new(); _roleta.size_flags_vertical = SIZE_EXPAND_FILL; _roleta.size_flags_horizontal = SIZE_EXPAND_FILL; _roleta.clip_contents = true; _roleta.parado = _hist[0] if _hist else {"a": L.P.a, "novo": false, "atual": true}; e.add_child(_roleta)
	var b := Tema.pilha(false, 10); e.add_child(b); _bot_giro = Tema.botao("Girar", func(): jogo.girar(), "pri", "", 28); _bot_giro.size_flags_horizontal = SIZE_EXPAND_FILL; _bot_giro.custom_minimum_size.y = 72; b.add_child(_bot_giro)
	var au := Tema.botao("Auto", func(): Salvo.auto = not Salvo.auto; Salvo.marcar(), "chip", "", 20); au.button_pressed = Salvo.auto; au.custom_minimum_size = Vector2(96, 72); b.add_child(au)
	var eq := Tema.botao("Equipar", func(): if _hist: _equipar(_hist[0].a.id); _encher()); eq.custom_minimum_size = Vector2(150, 72); eq.disabled = _hist.is_empty() or _hist[0].get("fora", false) or Salvo.eq == _hist[0].a.id; b.add_child(eq); eq.name = "eq"
	var h := Tema.pilha(false, 6); h.custom_minimum_size.y = 74; e.add_child(h)
	if _hist.is_empty(): h.add_child(Tema.rotulo("Seus últimos giros aparecem aqui.", 17, Tema.FRACO))
	for q in _hist.slice(0, 7): var p := Tema.painel(Color(Tema.rar(q.a.rar), 0.18), 6, Tema.rar(q.a.rar), 2, 2, 2); p.add_child(Tema.imagem(Tema.arma(q.a), 64)); h.add_child(p)
	var d := Tema.pilha(true, 3); d.size_flags_horizontal = SIZE_EXPAND_FILL; l.add_child(d); d.add_child(Tema.rotulo("Chances" + (" com 2× sorte" if Salvo.sorte() > 1 else ""), 19, Tema.TEXTO, Tema.forte)); _tabela(d, [Dados.chances(Salvo.sorte())])


func _tabela(onde: Container, cols: Array) -> void:
	for r in Dados.RAR.size():
		var h := Tema.pilha(false, 8); var c := ColorRect.new(); c.color = Tema.rar(r); c.custom_minimum_size = Vector2(12, 12); c.size_flags_vertical = SIZE_SHRINK_CENTER; h.add_child(c)
		var n := Tema.rotulo(Dados.RAR[r].name, 17, Tema.TEXTO, Tema.forte); n.size_flags_horizontal = SIZE_EXPAND_FILL; h.add_child(n)
		for k in cols: var x := Tema.rotulo(Tema.pct(k[r]), 17); x.custom_minimum_size.x = 0 if cols.size() == 1 else 190; x.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; h.add_child(x)
		h.size_flags_vertical = SIZE_EXPAND_FILL; onde.add_child(h)


func girou(r: Dictionary) -> void:
	_giro_ok = Time.get_ticks_msec() / 1000.0 + 2.0; _hist.push_front(r); if _hist.size() > 12: _hist.pop_back()
	if _roleta and is_instance_valid(_roleta): _roleta.rodar(r); get_tree().create_timer(1.35).timeout.connect(func(): if _aba == "giro" and atual == "giro": var p := _roleta; _encher(); _roleta.fim = p.fim if is_instance_valid(p) else 0.0)
func pode_girar() -> bool: return Time.get_ticks_msec() / 1000.0 >= _giro_ok


func _equipar(id: String) -> void:
	if not Salvo.tem(id): return
	Salvo.eq = id; Salvo.marcar(); L.P.cast = 0; L.P.contra = 0; L.P.buffs.clear(); L.P.equipar(Dados.POR_ID[id], Salvo.w[id].get("s", false)); L.evento.emit("equip"); Som.toca("ganhou", 0.7)


func _cartao(a: Dictionary, r: Dictionary, fn: Callable, tenho := true, lado := 104.0) -> Button:
	var b := Button.new(); b.focus_mode = FOCUS_NONE; b.custom_minimum_size = Vector2(lado, lado + 28); b.mouse_filter = MOUSE_FILTER_PASS; b.clip_contents = true; var c := Tema.rar(a.rar); var sel: bool = _sel == a.id and _aba == "arsenal"
	for e in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(e, Tema.caixa(Color(c, 0.30) if sel else Color("fffaf0").lerp(c, 0.10 if tenho else 0.02), 7, c if tenho else Tema.PAPEL2, 4 if sel else 2, 2, 2))
	var i := Tema.imagem(Tema.arma(a, r.get("s", false)), lado - 10, Color.WHITE if tenho else Color(0.12, 0.07, 0.1, 0.45)); i.position = Vector2(5, 2); b.add_child(i)
	var n := Tema.rotulo(a.name, 13, Tema.TEXTO if tenho else Tema.FRACO, Tema.forte); n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; n.custom_minimum_size = Vector2(lado - 6, 34); n.size = n.custom_minimum_size; n.position = Vector2(3, lado - 8); n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; n.add_theme_constant_override("line_spacing", -4); b.add_child(n)
	if r.get("c", 0) > 1: var q := Tema.rotulo("×%d" % r.c, 14, Tema.TEXTO, Tema.forte); q.position = Vector2(7, 3); b.add_child(q)
	if Salvo.eq == a.id and tenho: var q := Tema.painel(Tema.LACA, 4, Color.TRANSPARENT, 0, 6, 0); q.add_child(Tema.rotulo("em uso", 12, Tema.PAPEL, Tema.forte)); q.position = Vector2(lado - 58, 4); b.add_child(q)
	b.disabled = not tenho; b.pressed.connect(fn); return b


func _aba_arsenal() -> void:
	if not Salvo.tem(_sel): _sel = Salvo.eq
	var a: Dictionary = Dados.POR_ID[_sel]; var r := Salvo.ficha(_sel); var R: Dictionary = Dados.RAR[a.rar]; var tenho := Dados.ARMAS.filter(func(q): return Salvo.tem(q.id)); tenho.reverse()
	var l := Tema.pilha(false, 16); l.size_flags_vertical = SIZE_EXPAND_FILL; _corpo.add_child(l)
	var d := Tema.pilha(true, 8); d.custom_minimum_size.x = 400; l.add_child(d); var pv := Vitrine3D.new(); pv.arma = a; pv.varia = r.get("s", false); pv.cor = Tema.rar(a.rar); pv.custom_minimum_size.y = 172; d.add_child(pv)
	var c := _rolagem(d); c.add_theme_constant_override("separation", 6); c.add_child(Tema.rotulo(a.skin.name if r.get("s") else a.name, 25, Tema.TEXTO, Tema.titulo, true))
	c.add_child(Tema.rotulo(("Arma inicial" if a.i == 0 else "%s, %s por giro" % [R.name, Tema.pct(Dados.chances(1)[a.rar] / Dados.POOL[a.rar].size())]) + ". Dano ×%s" % String.num(R.mult, 3).replace(".", ","), 16, Tema.rar(a.rar).darkened(0.2), Tema.forte, true))
	for i in 2: c.add_child(Tema.rotulo("%d  %s: %s" % [i + 1, a.ab[i].name, a.ab[i].desc], 16, Tema.TEXTO, Tema.texto, true))
	c.add_child(Tema.rotulo("Finalização: %s" % (a.skin.fin.name if r.get("s") else a.fin.name), 16, Tema.TEXTO, Tema.texto, true))
	c.add_child(Tema.rotulo("Variação %s: %s" % [a.skin.name, "liberada" if r.k >= 100 else "%d de 100 kills" % r.k], 16, Tema.TEXTO, Tema.forte, true)); c.add_child(Tema.medidor(r.k / 100.0, Color(a.skin.c2) if Color(a.skin.c2).get_luminance() < 0.75 else Tema.LACA))
	if a.i > 0:
		var x := Tema.pilha(false, 8); c.add_child(x); x.add_child(Tema.botao("Desfavoritar" if r.f else "Favoritar", func(): r.f = not r.f; Salvo.marcar(); _encher(), "claro", "", 16))
		var ex := Tema.botao("Excluir", func(): perguntar("Excluir %s? Os kills e a variação ficam guardados." % a.name, func(): r.c = 0; _sel = Salvo.eq; Salvo.marcar(); _encher()), "claro", "", 16); ex.disabled = r.f or Salvo.eq == a.id; x.add_child(ex)
	var b := Tema.pilha(false, 8); d.add_child(b); var eq := Tema.botao("Em uso" if Salvo.eq == _sel else "Equipar", func(): _equipar(_sel); _encher(), "pri"); eq.disabled = Salvo.eq == _sel; eq.size_flags_horizontal = SIZE_EXPAND_FILL; b.add_child(eq)
	if r.k >= 100: b.add_child(Tema.botao("Visual padrão" if r.get("s") else "Usar variação", func(): r.s = not r.get("s", false); Salvo.marcar(); _reequipar(); _encher(), "claro", "", 18))
	var g := _rolagem(l); var fi := HFlowContainer.new(); fi.add_theme_constant_override("h_separation", 6); fi.add_theme_constant_override("v_separation", 6); g.add_child(fi); var rs := [-1]
	for q in tenho: if not q.rar in rs: rs.append(q.rar)
	_escolha(fi, rs.map(func(i): return "Todas %d" % tenho.size() if i < 0 else Dados.RAR[i].name), maxi(0, rs.find(_filtro)), func(i): _filtro = rs[i]; _encher(), 16)
	g.add_child(_grade(tenho.filter(func(q): return _filtro < 0 or q.rar == _filtro or not _filtro in rs), func(q): _sel = q.id; _encher()))
	g.add_child(Tema.rotulo("Limpeza automática", 19, Tema.TEXTO, Tema.forte)); g.add_child(Tema.rotulo("Ao girar, descarta armas novas das raridades marcadas. Mítico ou melhor nunca é descartado.", 15, Tema.FRACO, Tema.texto, true))
	var de := HFlowContainer.new(); de.add_theme_constant_override("h_separation", 6); g.add_child(de)
	for i in 5: var q := Tema.botao(Dados.RAR[i].name, func(): _limpa(i), "chip", "", 16); q.button_pressed = i in Salvo.del; de.add_child(q)


func _limpa(i: int) -> void:
	if i in Salvo.del: Salvo.del.erase(i)
	else: Salvo.del.append(i)
	Salvo.marcar()


func _reequipar() -> void: if Salvo.eq == _sel: _equipar(_sel)


func _grade(l: Array, fn: Callable, lado := 104.0) -> HFlowContainer:
	var g := HFlowContainer.new(); g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); g.mouse_filter = MOUSE_FILTER_PASS
	for a in l: g.add_child(_cartao(a, Salvo.w.get(a.id, {}), fn.bind(a), Salvo.tem(a.id) or (_aba == "indice" and Salvo.w.has(a.id) and (Salvo.w[a.id].c > 0 or Salvo.w[a.id].k > 0)), lado))
	return g


func _aba_indice() -> void:
	var n := Dados.ARMAS.filter(func(a): return a.i > 0 and Salvo.w.has(a.id)).size(); _titulo_aba("%d de 75 armas" % n); var v := _rolagem(_corpo); var p := Dados.chances(Salvo.sorte())
	v.add_child(Tema.rotulo("%s giros feitos. %s" % [Tema.milhar(Salvo.spins), "Chances já com 2× sorte." if Salvo.sorte() > 1 else "As chances somam 100%."], 17, Tema.FRACO, Tema.texto, true))
	for r in range(10, -1, -1):
		var h := Tema.pilha(false, 12, [Tema.rotulo(Dados.RAR[r].name, 22, Tema.rar(r).darkened(0.1), Tema.titulo), Tema.rotulo("%s   cada arma %s" % [Tema.pct(p[r]), Tema.pct(p[r] / Dados.POOL[r].size())], 16, Tema.FRACO)]); v.add_child(h); v.add_child(_grade(Dados.POOL[r], func(a): if Salvo.tem(a.id): _sel = a.id; abrir("arsenal"), 96.0))


func _item(ic: String, t: String, d: String, dir: Control, meio: Control = null) -> Control:
	var p := Tema.painel(Color("fffaf0"), 8, Tema.PAPEL2, 2, 16, 12); var h := Tema.pilha(false, 16); p.add_child(h); if ic != "": h.add_child(Tema.imagem(Tema.icone(ic), 40, Tema.LACA))
	var v := Tema.pilha(true, 5, [Tema.rotulo(t, 20, Tema.TEXTO, Tema.forte, true)]); v.size_flags_horizontal = SIZE_EXPAND_FILL; v.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(v); if meio: v.add_child(meio)
	if d != "": v.add_child(Tema.rotulo(d, 16, Tema.FRACO, Tema.texto, true))
	if dir: dir.size_flags_vertical = SIZE_SHRINK_CENTER; h.add_child(dir)
	return p


func _aba_missoes() -> void:
	_titulo_aba("Missões"); var v := _rolagem(_corpo); v.add_child(Tema.rotulo("%s completas. Ao resgatar, aparece uma nova." % Tema.milhar(Salvo.done), 17, Tema.FRACO)); var ic := {"kill": "duelo", "fin": "kills", "parry": "escudo", "spin": "giro", "combo": "espada", "streak": "onda", "dash": "dash"}
	for i in Salvo.ms.size():
		var m: Dictionary = Salvo.ms[i]; var ok: bool = m.v >= m.n; var b := Tema.botao(("Resgatar %d" if ok else "%d moedas") % Salvo.paga(m), func(): if Salvo.resgatar(i): Som.toca("ganhou"); _encher(), "pri", "", 18); b.disabled = not ok; b.custom_minimum_size.x = 170
		v.add_child(_item(ic[m.k], Salvo.MISSOES[m.k][0].replace("#", str(m.n)), "%d de %d" % [m.v, m.n], b, Tema.medidor(float(m.v) / m.n)))
	v.add_child(Tema.rotulo("Sua carreira", 22, Tema.TEXTO, Tema.titulo)); var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 10); g.add_theme_constant_override("v_separation", 10); v.add_child(g)
	for q in [[Tema.milhar(Salvo.kills), "kills"], [Tema.milhar(Salvo.spins), "giros"], [str(Dados.ARMAS.filter(func(a): return a.i > 0 and Salvo.w.has(a.id)).size()), "armas achadas"], [str(Salvo.w.values().filter(func(x): return x.k >= 100).size()), "variações"], [str(Salvo.rec.onda), "recorde de ondas"], [str(Salvo.rec.duelo), "duelos vencidos"]]: g.add_child(_numero(q[0], q[1]))


func _aba_loja() -> void:
	_titulo_aba("Loja"); var v := _rolagem(_corpo); v.add_child(Tema.rotulo("Cada kill dá 10 moedas. Nada aqui custa dinheiro de verdade.", 17, Tema.FRACO, Tema.texto, true)); var ag := Time.get_unix_time_from_system()
	for q in [["luck", "giro", "2× sorte por 15 min", "Dobra a chance de Épico para cima. O excesso sai do Comum.", 500], ["dk", "duelo", "2× kills por 15 min", "Dobra o placar. Não muda moedas nem variações.", 400]]:
		var fim: float = Salvo.get(q[0]); var b := Tema.botao("%d moedas" % q[4], func(): if Salvo.coins >= q[4]: Salvo.coins -= q[4]; Salvo.set(q[0], maxf(Time.get_unix_time_from_system(), Salvo.get(q[0])) + 900); Salvo.marcar(); Som.toca("ganhou"); _encher(), "pri", "", 18); b.disabled = Salvo.coins < q[4]; v.add_child(_item(q[1], q[2], q[3] + (" Ativo por mais %d min." % ceili((fim - ag) / 60) if fim > ag else ""), b))
	v.add_child(Tema.rotulo("Chance normal e com 2× sorte", 20, Tema.TEXTO, Tema.titulo)); _tabela(v, [Dados.chances(1), Dados.chances(2)])


func _aba_ajustes(msg := "") -> void:
	_titulo_aba("Ajustes"); var v := _rolagem(_corpo)
	var fila := func(n: String, d: String, nomes: Array, i: int, fn: Callable): var h := Tema.pilha(false, 6); _escolha(h, nomes, i, fn, 16); v.add_child(_item("", n, d, h))
	fila.call("Adversários", "", DIFS, Salvo.dif, func(i): Salvo.dif = i; Salvo.marcar())
	fila.call("Cenas de finalização", "Completas: com habilidade vem a cena inteira. Rápidas: só o golpe final.", ["Completas", "Rápidas", "Não"], Salvo.cenas, func(i): Salvo.cenas = i; Salvo.marcar())
	fila.call("Gráficos", "Automático baixa sozinho se o celular não acompanhar.", ["Auto", "Leve", "Médio", "Alto"], Salvo.graf + 1, func(i): Salvo.graf = i - 1; Salvo.marcar(); jogo.graficos())
	fila.call("Tamanho dos botões", "", ["Pequeno", "Médio", "Grande"], [0.85, 1.0, 1.18].find(Salvo.bs), func(i): Salvo.bs = [0.85, 1.0, 1.18][i]; Salvo.marcar(); jogo.hud.medir())
	fila.call("Giro da câmera", "Quanto a visão vira ao arrastar o dedo.", ["Lento", "Médio", "Rápido"], 0 if Salvo.sens < 0.8 else (1 if Salvo.sens < 1.2 else 2), func(i): Salvo.sens = [0.65, 1.0, 1.5][i]; Salvo.marcar())
	for q in [["left", "Modo canhoto", "Troca os botões e o direcional de lado."], ["cam", "Câmera assistida", "Vira sozinha para o inimigo mais próximo."], ["vib", "Vibração", "Treme nos golpes."], ["mus", "Música", ""], ["snd", "Som", "Golpes, giro e torcida."]]:
		fila.call(q[1], q[2], ["Não", "Sim"], int(Salvo.get(q[0])), func(i): Salvo.set(q[0], i == 1); Salvo.marcar(); jogo.hud.medir())
	v.add_child(Tema.rotulo("Como lutar", 22, Tema.TEXTO, Tema.titulo))
	for t in ["Atacar: segure para o combo de 4. O último golpe derruba.", "Defesa: segure para bloquear a frente. No instante do golpe, vira parry e atordoa.", "Dash: desvia para onde você anda e cancela os 3 primeiros golpes.", "Sinal vermelho: vem um quebra-defesa. Não bloqueie, desvie.", "Câmera: arraste o dedo no lado dos botões, até por cima da espada."]: v.add_child(Tema.rotulo(t, 17, Tema.TEXTO, Tema.texto, true))
	v.add_child(Tema.rotulo("Guardar progresso", 22, Tema.TEXTO, Tema.titulo)); v.add_child(Tema.rotulo("O jogo salva sozinho neste celular. Copie o código para guardar, ou cole aqui o código da versão antiga ou de outro aparelho.", 17, Tema.FRACO, Tema.texto, true))
	var c := TextEdit.new(); c.placeholder_text = "Cole o código aqui"; c.custom_minimum_size.y = 74; c.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY; v.add_child(c); var st := Tema.rotulo(msg, 17, Tema.LACA, Tema.forte, true)
	v.add_child(Tema.pilha(false, 10, [Tema.botao("Copiar meu código", func(): DisplayServer.clipboard_set(Salvo.codigo()); st.text = "Código copiado. Guarde em uma conversa ou nota.", "claro", "", 18), Tema.botao("Colar", func(): c.text = DisplayServer.clipboard_get().strip_edges(), "claro", "", 18),
		Tema.botao("Usar código colado", func():
			var antes := Salvo.texto(); var t := c.text
			if not Salvo.ler_codigo(t): st.text = "Esse código não é válido. Copie de novo, inteiro."; return
			var novo := Salvo.texto(); Salvo.carregar(JSON.parse_string(antes))
			perguntar("Trocar o progresso deste celular pelo do código?", func(): Salvo.carregar(JSON.parse_string(novo)); Salvo.gravar(); L.P.corpo.vestir(Salvo.visual()); L.P.equipar(Dados.POR_ID[Salvo.eq], Salvo.w[Salvo.eq].get("s", false)); jogo.hud.medir(); jogo.graficos(); abrir("ajustes"); st.text = "", "Trocar"), "claro", "", 18)])); v.add_child(st)
	v.add_child(Tema.rotulo("Mil Lâminas %s. Feito com Godot Engine. Animações de base: Quaternius (CC0). Letras: Dela Gothic One e M PLUS Rounded 1c (OFL)." % ProjectSettings.get_setting("application/config/version"), 14, Tema.FRACO, Tema.texto, true))


func perguntar(t: String, sim: Callable, rot := "Excluir") -> void:
	var f := ColorRect.new(); f.color = Color(0.09, 0.04, 0.06, 0.6); f.set_anchors_and_offsets_preset(PRESET_FULL_RECT); f.name = "Pergunta"; add_child(f)
	var v := _centro(520); var raiz: Node = v.get_parent().get_parent(); raiz.reparent(f); var x := Tema.rotulo(t, 22, Tema.TEXTO, Tema.forte, true); x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(x); var h := Tema.pilha(false, 12); v.add_child(h)
	for q in [["Cancelar", "claro", func(): f.queue_free()], [rot, "pri", func(): f.queue_free(); sim.call()]]: var b := Tema.botao(q[0], q[2], q[1]); b.size_flags_horizontal = SIZE_EXPAND_FILL; h.add_child(b)


## botão voltar do Android
func voltar() -> void:
	var q := get_node_or_null("Pergunta")
	if q and not q.is_queued_for_deletion(): q.queue_free(); return
	match atual:
		"": abrir("pausa")
		"pausa": abrir("")
		"modos", "visual": abrir("titulo")
		"resultado": jogo.menu()
		"titulo": perguntar("Sair do jogo?", func(): Salvo.gravar(); get_tree().quit(), "Sair")
		_: fechar_livro()


# ---------- peças desenhadas ----------
class Sombra extends Control:  # escurece a esquerda para o menu ficar legível sobre o cenário
	func _draw() -> void:
		var c := Color(0.09, 0.03, 0.05, 0.82); draw_polygon([Vector2.ZERO, Vector2(size.x * 0.62, 0), Vector2(size.x * 0.52, size.y), Vector2(0, size.y)], [c, Color(c, 0), Color(c, 0), c])

class Logo extends Control:
	var t := 0.0
	func _process(d: float) -> void: t += d; queue_redraw()
	func _draw() -> void:
		var f := Tema.titulo; var e := 1.0 - pow(1.0 - clampf(t * 2.6, 0, 1), 3.0)
		for i in 14: var g := i * TAU / 14 + t * 0.12; draw_colored_polygon([Vector2(92, 98) + Vector2.from_angle(g - 0.07) * 94, Vector2(92, 98) + Vector2.from_angle(g) * (106 + 5 * sin(t * 1.7 + i)) * e, Vector2(92, 98) + Vector2.from_angle(g + 0.07) * 94], Color(Tema.LACA, 0.85 * e))  # raios do sol
		draw_circle(Vector2(92, 98), 88 * (0.7 + 0.3 * e), Tema.LACA, true, -1, true)
		for i in 9: var a := -0.62 + i * 0.155; var d := Vector2(cos(a), sin(a)); var o := Vector2(20, 98) + d * 100; var n := d.orthogonal() * 3.2; draw_colored_polygon([o + n, o + d * (330 - absf(i - 4) * 18), o - n], Color(Tema.OURO, 0.20))
		for q in [["Mil", Vector2(34, 88), 74], ["Lâminas", Vector2(34, 170), 86]]: draw_string_outline(f, q[1] + Vector2(3, 5), q[0], 0, -1, q[2], 14, Color(Tema.TINTA, 0.9)); draw_string(f, q[1], q[0], 0, -1, q[2], Tema.PAPEL)
		var s := 1.0 - pow(1.0 - clampf((t - 0.25) * 4.0, 0, 1), 4.0); draw_set_transform(Vector2(-260 * (1 - s), 22 * (1 - s)), 0.0, Vector2.ONE)  # a espada entra cortando
		draw_colored_polygon([Vector2(196, 66), Vector2(452, 44), Vector2(470, 49), Vector2(196, 78)], Tema.PAPEL); draw_colored_polygon([Vector2(196, 73), Vector2(470, 50), Vector2(196, 78)], Color("b9c4cc")); draw_rect(Rect2(186, 62, 9, 24), Tema.OURO); draw_set_transform(Vector2.ZERO)
		var b := fmod(t - 0.6, 3.6) / 0.55
		if t > 0.6 and b < 1.0: var x := lerpf(200, 462, b); var y := lerpf(70, 50, b); var r := 0.8 + 16.0 * sin(b * PI); for k in 2: var u := Vector2.from_angle(k * PI / 2 + 0.3) * r; var n := u.orthogonal() * 0.13; draw_colored_polygon([Vector2(x, y) + u, Vector2(x, y) + n, Vector2(x, y) - u, Vector2(x, y) - n], Color(1, 1, 1, 0.95))  # brilho que corre no fio

class Faixa extends Control:
	var cor: Color; var ic: Texture2D; var t := randf() * 6
	func _process(d: float) -> void: t += d; queue_redraw()
	func _draw() -> void:
		if size.x < 20: return
		var h := size.y * 0.56; draw_rect(Rect2(3, 3, size.x - 6, h), cor); var c := Vector2(size.x * 0.5, h * 0.55)
		for i in 10: var g := i * TAU / 10 + t * 0.25; draw_colored_polygon([c, c + Vector2.from_angle(g) * h * 0.52, c + Vector2.from_angle(g + 0.3) * h * 0.52], Color(1, 1, 1, 0.07))
		c.y += sin(t * 2.0) * 3.0; draw_circle(c, h * 0.36, Color(1, 1, 1, 0.12), true, -1, true); var l := h * (0.46 + 0.012 * sin(t * 2.0)); draw_texture_rect(ic, Rect2(c - Vector2.ONE * l * 0.5, Vector2.ONE * l), false, Tema.PAPEL)
		var p := PackedVector2Array()
		for i in 13: p.append(Vector2(3 + (size.x - 6) * i / 12, h + (9 if i % 2 else 0)))
		p.append(Vector2(size.x - 3, h - 2)); p.append(Vector2(3, h - 2)); draw_colored_polygon(p, cor)

## a fita de armas que corre e para no resultado
class Roleta extends Control:
	const W := 178.0
	var parado := {}; var fila: Array = []; var t := -1.0; var fim := 0.0; var _ult := -1
	func rodar(r: Dictionary) -> void:
		fila.clear(); for i in 26: fila.append(Dados.sortear())
		fila[22] = r.a; parado = r; t = 0.0; fim = 0.0
	func _process(d: float) -> void:
		if t >= 0:
			t += d / 1.25; var k := int(_x() / W)
			if k != _ult: _ult = k; Som.toca("tique", 0.35)
			if t >= 1: t = -1; fim = 0.001
		elif fim > 0: fim = minf(fim + d, 9.0)
		queue_redraw()
	func _x() -> float: var u := 1 - pow(1 - clampf(t, 0, 1), 3.2); return (22 - 3) * W * u + 3 * W
	func _draw() -> void:
		draw_style_box(Tema.caixa(Color("2a161c"), 10, Tema.OURO, 3), Rect2(Vector2.ZERO, size)); var c := size * 0.5
		if t >= 0:
			var x := _x()
			for i in fila.size():
				var p := c.x + i * W - x - W * 0.5
				if p < -W or p > size.x: continue
				var a: Dictionary = fila[i]; var h := minf(size.y - 40, 210.0); draw_style_box(Tema.caixa(Tema.rar(a.rar).lerp(Color("fff6e6"), 0.55), 8, Tema.rar(a.rar), 4), Rect2(p + 6, c.y - h / 2, W - 12, h)); draw_texture_rect(Tema.arma(a), Rect2(p + 14, c.y - (W - 28) / 2, W - 28, W - 28), false)
			draw_colored_polygon([Vector2(c.x - 12, 4), Vector2(c.x + 12, 4), Vector2(c.x, 24)], Tema.OURO); draw_colored_polygon([Vector2(c.x - 12, size.y - 4), Vector2(c.x + 12, size.y - 4), Vector2(c.x, size.y - 24)], Tema.OURO); return
		if parado.is_empty(): return
		var a: Dictionary = parado.a; var cor := Tema.rar(a.rar, true); var g := Time.get_ticks_msec() / 1000.0; var u := 1.0 if fim <= 0 else 1 + 0.35 * maxf(0, 1 - fim * 5); var ic := Vector2(minf(size.x * 0.28, 170), c.y); var L := minf(size.y - 30, 240.0) * u
		var raios: int = 8 + a.rar
		for i in raios: var q := TAU * i / float(raios) + g * 0.25; draw_colored_polygon([ic, ic + Vector2.from_angle(q) * L * 0.85, ic + Vector2.from_angle(q + TAU / raios * 0.45) * L * 0.85], Color(cor, 0.16))
		for i in raios: # centelhas saindo da arma, mais numerosas nas raras
			var k := fmod(g * (0.35 + fmod(i * 0.13, 0.2)) + i * 0.381, 1.0); var o := ic + Vector2.from_angle(i * 2.4) * L * (0.25 + 0.45 * k); var r: float = 7.0 * sin(k * PI) * (0.6 + a.rar * 0.07) + 0.6; draw_colored_polygon([o + Vector2(0, -r), o + Vector2(r * 0.3, 0), o + Vector2(0, r), o + Vector2(-r * 0.3, 0)], Color(cor.lightened(0.5), 0.9))
		draw_circle(ic, L * 0.42, Color(cor, 0.22), true, -1, true); draw_texture_rect(Tema.arma(a), Rect2(ic - Vector2.ONE * L * 0.5, Vector2.ONE * L), false)
		var x := ic.x + minf(size.y, 240) * 0.55 + 6; var y := c.y - 28; var tam := 32
		while Tema.titulo.get_string_size(a.name, 0, -1, tam).x > size.x - x - 14 and tam > 15: tam -= 1
		draw_string(Tema.titulo, Vector2(x, y), a.name, 0, -1, tam, Tema.PAPEL); draw_string(Tema.forte, Vector2(x, y + 32), Dados.RAR[a.rar].name if a.i > 0 else "Arma inicial", 0, -1, 22, cor)
		var s: String = "Sua arma atual" if parado.get("atual") else ("Descartada pela limpeza" if parado.get("fora") else ("Arma nova!" if parado.novo else "Você já tinha esta")); draw_string(Tema.texto, Vector2(x, y + 62), s, 0, -1, 18, Color("ffd98a") if parado.novo else Color(Tema.PAPEL, 0.75))
		if fim > 0 and fim < 0.35 and a.rar >= 2: draw_rect(Rect2(Vector2.ZERO, size), Color(cor, (0.35 - fim) * 1.8))

## a arma girando em 3D
class Vitrine3D extends SubViewportContainer:
	var arma: Dictionary; var varia := false; var cor: Color; var _n: Node3D
	func _ready() -> void:
		stretch = true; mouse_filter = MOUSE_FILTER_IGNORE; var v := SubViewport.new(); v.own_world_3d = true; v.msaa_3d = Viewport.MSAA_2X; add_child(v)
		var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = cor.lerp(Color("2a161c"), 0.62); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("b0a4c8"); e.ambient_light_energy = 0.6; var w := WorldEnvironment.new(); w.environment = e; v.add_child(w)
		var s := DirectionalLight3D.new(); s.rotation = Vector3(-0.8, 0.5, 0); s.light_energy = 0.7; v.add_child(s); var c := Camera3D.new(); c.fov = 28; v.add_child(c)
		_n = Node3D.new(); v.add_child(_n); var m := MeshInstance3D.new(); m.mesh = Armas.malha(arma, varia); m.material_override = Corpo.material(); _n.add_child(m)
		if m.mesh == null: # o Punho não tem peça 3D: mostra o desenho
			var t := TextureRect.new(); t.texture = Tema.arma(arma); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; v.add_child(t); t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10); set_process(false); return
		var b := m.mesh.get_aabb(); m.position = -b.get_center() * m.scale; var piv := Node3D.new(); _n.add_child(piv); m.reparent(piv, false); piv.rotation = Vector3(0, PI / 2, 0) if b.size.z > b.size.y else Vector3(0, 0, -PI / 2)
		var comp := maxf(b.size.x, maxf(b.size.y, b.size.z)) * m.scale.x; var lados := [b.size.x, b.size.y, b.size.z]; lados.sort(); c.position = Vector3(0, 0, maxf(comp * 0.98, lados[1] * m.scale.x * 2.2) + 0.12); _n.rotation.z = 0.22; c.fov = 30
	func _process(d: float) -> void: _n.rotate_object_local(Vector3.RIGHT, d * 0.9)
