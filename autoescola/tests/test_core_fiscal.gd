extends TestBase
## Cada regra registrada na hora certa e, tão importante quanto, calada quando o
## motorista faz tudo certo.

const X := 1.65
const STEP := 0.05
## Carregado em execução: o script principal compila antes de existirem os autoloads.
var Rig: GDScript:
	get:
		return load("res://tests/law_rig.gd")

func _path(z0: float, z1: float) -> Array:
	return [Vector3(X, 0, z0), Vector3(X, 0, z1)]


func t_pare() -> bool:
	var r: Variant = Rig.new(self, Rig.cross("stop"))
	r.run(_path(60, -20), 25)
	check(r.ids() == ["208_pare"], "passar direto pela placa Pare: %s" % str(r.ids()))
	r.free_all()
	r = Rig.new(self, Rig.cross("stop"))
	r.run(_path(60, 14.4), 25)
	r.wait(1.0)
	r.run(_path(14.4, -20), 20)
	check(r.ids().is_empty(), "parada total não registra nada: %s" % str(r.ids()))
	r.free_all()
	return true


func t_semaforo() -> bool:
	var r: Variant = Rig.new(self, Rig.cross("light"))
	r.run(_path(60, -20), 30)
	check(r.ids() == ["208_vermelho"], "avançar o vermelho: %s" % str(r.ids()))
	r.free_all()
	r = Rig.new(self, Rig.cross("light"))
	r.session.net.set_light(&"G", &"green")
	r.run(_path(60, -20), 30)
	check(r.ids().is_empty(), "no verde passa limpo: %s" % str(r.ids()))
	r.free_all()
	return true


func t_velocidade_em_faixas() -> bool:
	for c: Array in [[42.0, []], [46.0, ["218_I"]], [55.0, ["218_II"]], [66.0, ["218_III"]]]:
		var r: Variant = Rig.new(self, Rig.cross("light"))
		r.session.net.set_light(&"G", &"green")
		r.run(_path(95, 20), c[0])
		check(r.ids() == c[1], "%d km/h em via de 40: %s" % [int(c[0]), str(r.ids())])
		r.free_all()
	var r: Variant = Rig.new(self, Rig.cross("light"))
	r.run(_path(98, 60), 46)
	r.run(_path(60, 14), 66)
	check(r.ids() == ["218_III"], "o mesmo excesso que piora conta uma vez só, pela gravidade maior: %s" % str(r.ids()))
	r.free_all()
	return true


func t_conversao_com_e_sem_seta() -> bool:
	var turn := [Vector3(X, 0, 60), Vector3(X, 0, 8), Vector3(2.4, 0, 4.4), Vector3(4.4, 0, 2.4), Vector3(8, 0, X), Vector3(30, 0, X)]
	var r: Variant = Rig.new(self, Rig.cross("light"))
	r.session.net.set_light(&"G", &"green")
	r.run(turn, 18)
	check(r.ids() == ["196"], "virar sem seta: %s" % str(r.ids()))
	r.free_all()
	r = Rig.new(self, Rig.cross("light"))
	r.session.net.set_light(&"G", &"green")
	r.run(turn, 18, func(d: float) -> void: r.v.blinker = 1 if d > 25.0 and d < 60.0 else 0)
	check(r.ids().is_empty(), "com seta antecipada nada é registrado: %s" % str(r.ids()))
	r.free_all()
	return true


func t_contramao() -> bool:
	var r: Variant = Rig.new(self, Rig.cross("light"))
	r.run([Vector3(-X, 0, 95), Vector3(-X, 0, 40)], 30)
	check(r.ids() == ["186_I"], "contramão em via de mão dupla: %s" % str(r.ids()))
	r.free_all()
	return true


func t_equipamento() -> bool:
	var r: Variant = Rig.new(self, Rig.cross("light"))
	r.v.belt = false
	r.v.door_open = true
	r.v.handbrake = 1.0
	r.run(_path(95, 40), 25)
	var got: Array = r.ids()
	got.sort()
	check(got == ["167", "169_freio_mao", "169_porta"], "cinto, porta e freio de mão: %s" % str(got))
	r.free_all()
	r = Rig.new(self, Rig.cross("light"), true)
	r.v.helmet = false
	r.v.stand_down = true
	r.v.headlight = 0
	r.run(_path(95, 40), 25)
	got = r.ids()
	got.sort()
	check(got == ["169_cavalete", "244_I", "250_I"], "moto sem capacete, com cavalete e farol apagado: %s" % str(got))
	r.free_all()
	return true


func t_pedestre_na_faixa() -> bool:
	for crossing: bool in [true, false]:
		var r: Variant = Rig.new(self, Rig.cross("light"))
		var p: Variant = load("res://src/traffic/road_user.gd").new()
		p.kind = &"ped"
		p.crosswalk = 0
		p.crossing = crossing
		p.waiting = not crossing
		p.pos = Vector3(2.5 if crossing else 5.5, 0, -30)
		r.session.users.add(p)
		r.run([Vector3(X, 0, -12), Vector3(X, 0, -60)], 30)
		check(r.ids() == (["214_I"] if crossing else []), "pedestre %s: %s" % ["atravessando" if crossing else "esperando na calçada", str(r.ids())])
		r.free_all()
	return true


func t_distancia() -> bool:
	var r: Variant = Rig.new(self, Rig.cross("light", 60))
	var c: Variant = load("res://src/traffic/road_user.gd").new()
	r.session.users.add(c)
	r.run(_path(98, 20), 50, func(_d: float) -> void:
		c.pos = r.v.global_position + Vector3(0, 0, -9)
		c.forward = Vector3.FORWARD
		c.vel = Vector3.FORWARD * 13.9)
	check(r.ids() == ["192"], "colado no carro da frente: %s" % str(r.ids()))
	r.free_all()
	return true


func t_inicio_da_marcha() -> bool:
	for right: bool in [false, true]:
		var r: Variant = Rig.new(self, Rig.cross("light"))
		r.v.handbrake = 1.0
		r.wait(2.0)
		if right:
			r.v.blinker = -1
			r.session.driver.note_look(&"left")
			r.session.driver.note_look(&"right")
			r.wait(1.5)
		r.v.handbrake = 0.0
		r.run(_path(90, 60), 12)
		var want := [] if right else ["196", "169_retrovisor"]
		check(r.ids() == want, "saída %s: %s" % ["correta" if right else "sem seta nem olhar", str(r.ids())])
		r.free_all()
	return true


## O dado diz quais infrações o jogo detecta; o código tem de concordar.
func t_detectadas_batem_com_o_codigo() -> bool:
	var code := ""
	var files := ["res://src/law/law_monitor.gd", "res://src/law/parking_check.gd", "res://src/exam/exam_mode.gd"]
	for f in DirAccess.get_files_at("res://src/law/detect"):
		if f.ends_with(".gd"):
			files.append("res://src/law/detect/" + f)
	for f: String in files:
		code += FileAccess.get_file_as_string(f)
	var wrong: Array[String] = []
	for i: Dictionary in root.get_node("Law").infractions():
		if code.contains('"%s"' % i.id) != bool(i.detected):
			wrong.append(i.id)
	check(wrong.is_empty(), "campo detected igual ao código: %s" % str(wrong))
	return true


func t_ultrapassagem_pela_direita() -> bool:
	for back: bool in [true, false]:
		var net: Variant = load("res://src/world/road_net.gd").new().from_dict({"lanes": [
			{"id": 0, "road": "A", "pts": [[0, 0, 200], [0, 0, 0]], "limit": 60, "right": 1, "one_way": true},
			{"id": 1, "road": "A", "pts": [[3.3, 0, 200], [3.3, 0, 0]], "limit": 60, "left": 0, "one_way": true}]})
		var r: Variant = Rig.new(self, net)
		var u: Variant = load("res://src/traffic/road_user.gd").new()
		u.lane = 0
		u.vel = Vector3.FORWARD * 6.0
		r.session.users.add(u)
		var act := func(d: float) -> void:
			u.pos = Vector3(0, 0, 150.0 - d * 0.5)
			r.v.blinker = 1 if d < 14.0 else (-1 if d > 80.0 and back else 0)
			r.session.driver.note_look(&"left")
			r.session.driver.note_look(&"right")
		var way := [Vector3(0, 0, 180), Vector3(0, 0, 168), Vector3(3.3, 0, 150), Vector3(3.3, 0, 90)]
		way.append_array([Vector3(0, 0, 70), Vector3(0, 0, 30)] if back else [Vector3(3.3, 0, 30)])
		r.run(way, 45, act)
		check(r.ids() == (["199"] if back else []), "passar pela direita %s: %s" % ["e voltar à faixa" if back else "seguindo na própria faixa", str(r.ids())])
		r.free_all()
	return true


## Agente de trânsito: a ordem dele vale mais que o semáforo (CTB, arts. 89, I e 195).
func t_agente() -> bool:
	for c: Array in [[&"stop", 9.0, &"green", ["195"]], [&"go", 0.0, &"red", []], [&"stop", 1.0, &"green", []]]:
		var r: Variant = Rig.new(self, Rig.cross("light"))
		var g := GDScript.new()
		g.source_code = "extends Node\nvar ordem := &\"\"\nvar ha := 0.0\nfunc agent_order(l: int) -> StringName:\n\treturn ordem if l == 0 else &\"\"\nfunc agent_held(l: int) -> float:\n\treturn ha if l == 0 else 0.0\n"
		g.reload()
		var t: Node = g.new()
		t.set("ordem", c[0])
		t.set("ha", c[1])
		r.session.add_child(t)
		r.session.traffic = t
		r.session.net.set_light(&"G", c[2])
		r.run(_path(60, -20), 30)
		var ids: Array = r.ids()
		check(ids.has("195") == c[3].has("195") and not ids.has("208_vermelho"), "agente %s há %.0f s com sinal %s: %s" % [c[0], c[1], c[2], ids])
		r.free_all()
	return true
