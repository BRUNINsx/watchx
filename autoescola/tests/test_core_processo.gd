extends TestBase
## Processos de habilitação (Res. 1.020, arts. 12, 52 e 62; CTB, art. 148-A) e o que
## acontece com a ficha quando o aparelho fecha o jogo na hora errada.

var st: Node


func _new(age := 20) -> void:
	st = root.get_node("Student")
	st.create("Ana", "BR", age, {})
	st.d.theory_read = root.get_node("Catalog").ids("theory").duplicate()


## Cumpre tudo até o exame de direção pelas funções que as telas usam.
func _until_exam(id: String) -> Array:
	var did := []
	for i in 20:
		var step: String = st.current_step(id)
		did.append(step)
		match step:
			"teorico_exame": st.record_theory(id, 30, 30, [])
			"praticas": st.d.cats[id].minutes = 5000
			"exame": return did
			_:
				if not st.do_desk_step(id, step):
					return did
	return did


func _exam(id: String, result: String) -> void:
	st.record_session({"kind": "exame", "cat": id, "result": result, "infractions": [], "map": "cidade"})


func t_acc_sem_toxicologico() -> bool:
	_new()
	st.enroll("ACC")
	check("toxicologico" not in st.process("ACC"), "ACC não pede toxicológico (CTB, art. 148-A, § 10)")
	check("toxicologico" in st.process("B") and "toxicologico" in st.process("A"), "primeira habilitação A e B pede")
	_until_exam("ACC")
	_exam("ACC", "aprovado")
	st.enroll("B")
	check(st.process_kind("B") == "first", "ACC não é CNH: B segue como primeira habilitação")
	return true


func t_adicao_de_categoria() -> bool:
	_new()
	st.enroll("B")
	_until_exam("B")
	_exam("B", "aprovado")
	st.advance(100)
	st.enroll("A")
	check(st.process("A") == ["requerimento", "medico", "praticas", "exame", "cnh"], "A para quem tem B é adição: %s" % [st.process("A")])
	check(st.step_done("A", "medico"), "exame médico válido é aproveitado")
	check(_until_exam("A") == ["praticas", "exame"], "falta só aula e exame")
	_exam("A", "aprovado")
	check(not st.cat("A").definitive and st.permit_until("A") == st.permit_until("B"), "nova Permissão com a mesma validade da anterior")
	st.advance(st.permit_until("B") - int(st.d.day))
	check(st.cat("A").definitive and st.cat("B").definitive, "as duas viram CNH no mesmo dia")
	return true


func t_adicao_com_cnh() -> bool:
	_new()
	st.enroll("A")
	_until_exam("A")
	_exam("A", "aprovado")
	st.advance(400)
	st.enroll("B")
	_until_exam("B")
	_exam("B", "aprovado")
	check(st.cat("B").definitive, "quem já tem CNH recebe CNH direto")
	st.advance(4000)
	st.enroll("C")
	check(not st.step_done("C", "medico"), "exame médico vencido não se aproveita")
	return true


func t_mudanca_para_c_d_e() -> bool:
	_new()
	st.enroll("B")
	_until_exam("B")
	check(not st.can_enroll("C").ok, "sem B não abre C")
	_exam("B", "aprovado")
	check(not st.can_enroll("C").ok, "C espera um ano de B")
	st.advance(365)
	check(st.can_enroll("C").ok and not st.can_enroll("D").ok and not st.can_enroll("E").ok, "um ano de B abre só a C")
	st.enroll("C")
	check(st.process("C")[1] == "toxicologico" and "teorico_exame" not in st.process("C"), "mudança: toxicológico novo, sem prova teórica")
	_until_exam("C")
	_exam("C", "aprovado")
	check(st.cat("C").definitive, "a mudança já sai como CNH")
	st.advance(365)
	check(st.can_enroll("D").ok and st.can_enroll("E").ok, "um ano de C e 21 anos abrem D e E")
	return true


func t_primeira_dupla() -> bool:
	_new()
	st.enroll("A")
	st.enroll("B")
	_until_exam("A")
	check(_until_exam("B") == ["praticas", "exame"], "A e B juntas: exames de saúde e teórico valem para as duas")
	return true


func t_um_ano_por_atividade() -> bool:
	_new()
	st.enroll("B")
	_until_exam("B")
	_exam("B", "aprovado")
	st.advance(361)
	check(not st.cat("B").definitive, "ainda na Permissão")
	st.record_session({"kind": "simulado", "cat": "B", "result": "aprovado", "infractions": []})
	st.record_session({"kind": "simulado", "cat": "B", "result": "aprovado", "infractions": []})
	check(st.cat("B").definitive, "o ano completa também com aulas e simulados")
	return true


func t_infracao_na_permissao() -> bool:
	_new()
	var law := root.get_node("Law")
	st.enroll("B")
	_until_exam("B")
	_exam("B", "aprovado")
	st.record_session({"kind": "livre", "cat": "B", "map": "pista", "result": "fim", "infractions": [law.record("208_pare")]})
	check(st.permit_breaches().is_empty(), "pista fechada não conta")
	st.record_session({"kind": "livre", "cat": "B", "map": "cidade", "result": "fim", "infractions": [law.record("218_I")]})
	check(st.permit_breaches().is_empty(), "uma média não é reincidência")
	st.record_session({"kind": "livre", "cat": "B", "map": "cidade", "result": "fim", "infractions": [law.record("208_pare")]})
	check(st.permit_breaches().size() == 1, "gravíssima na Permissão é apontada")
	return true


# --- Gravação ---------------------------------------------------------------------------

## Fecha e abre de novo: só vale o que está no disco.
func _reopen() -> void:
	await process_frame
	await process_frame
	st.load_file()


func t_ficha_volta() -> bool:
	_new()
	st.enroll("B")
	_until_exam("B")
	await _reopen()
	check(st.current_step("B") == "exame" and st.d.name == "Ana", "a ficha volta do disco igual")
	return true


func t_arquivo_corrompido() -> bool:
	_new()
	st.enroll("B")
	await _reopen()
	st.do_desk_step("B", "biometria")
	await _reopen()
	var save := root.get_node("Save")
	var newest := ""
	var n := 0
	for i in 2:
		var where: String = save._slot_path(st.FILE, i)
		var e: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(where))
		if int(e.n) > n:
			n = int(e.n)
			newest = where
	var text := FileAccess.get_file_as_string(newest)
	for broken: String in [text.left(text.length() / 2), "", text.replace("Ana", "Ano"), "lixo"]:
		var f := FileAccess.open(newest, FileAccess.WRITE)
		f.store_string(broken)
		f.close()
		st.load_file()
		check(st.created() and st.enrolled("B"), "vaga nova estragada (%d bytes): vale a anterior" % broken.length())
	st.save()
	await _reopen()
	check(st.enrolled("B"), "grava por cima da vaga estragada")
	return true


func t_ficha_antiga() -> bool:
	_new()
	st.enroll("B")
	st.d.stats.erase("crashes")
	st.d.cats.B.erase("process")
	st.d.erase("running_exam")
	await _reopen()
	st.record_session({"kind": "simulado", "cat": "B", "result": "aprovado", "infractions": []})
	check(int(st.d.stats.crashes) == 0 and st.process_kind("B") == "first" and st.d.running_exam == {}, "ficha de versão antiga abre sem faltar campo")
	return true


func t_disco_cheio() -> bool:
	_new()
	await _reopen()
	var save := root.get_node("Save")
	var good: String = save.root
	save.root = "/proc/nao_da"
	st.enroll("B")
	await process_frame
	await process_frame
	save.root = good
	await sim(6.0)
	st.load_file()
	check(st.enrolled("B"), "gravação que falhou é repetida")
	return true


# --- Prova oficial interrompida pelo aparelho ----------------------------------------------

func _start_exam() -> Variant:
	var game := root.get_node("Game")
	game.start_session({"kind": "exame", "cat": "B", "vehicle": "hatch_manual", "map": "cidade", "route": "B:0", "climate": "dia", "traffic": 0.0, "peds": 0.0, "seed": 3})
	for i in 1500:
		await process_frame
		if game.session and game.session.running:
			break
	await sim(0.2)
	return game.session


## Mata o jogo: a sessão some sem passar pelo fim.
func _kill() -> void:
	var game := root.get_node("Game")
	game.session.free()
	game.session = null
	game.last_report = {}
	await _reopen()


func t_exame_interrompido() -> bool:
	_new()
	st.enroll("B")
	_until_exam("B")
	var law := root.get_node("Law")
	var s: Variant = await _start_exam()
	await _kill()
	check(st.settle_exam().is_empty(), "antes do começo da prova não há o que registrar")
	s = await _start_exam()
	s.mode.answer("inicio", "pronto")
	await sim(0.2)
	await _kill()
	var r: Dictionary = st.settle_exam()
	check(r.get("result", "") == "reagendado" and int(st.cat("B").exam_tries) == 0 and st.can_take_exam("B").ok, "fechou no meio sem estourar: remarca sem custo")
	check(st.d.history[0].result == "reagendado", "fica no histórico")
	s = await _start_exam()
	s.mode.answer("inicio", "pronto")
	await sim(0.2)
	for id: String in ["208_pare", "214_I"]:
		s.law.commit(id, "", 0.0)
	await _kill()
	r = st.settle_exam()
	check(r.get("result", "") == "reprovado" and r.points == 12 and int(st.cat("B").exam_tries) == 1 and not st.can_take_exam("B").ok, "fechar o jogo depois de passar de 10 pontos não apaga a reprovação")
	st.d.cats.B.needs_training = false
	s = await _start_exam()
	s.mode.answer("inicio", "pronto")
	await sim(0.2)
	s.mode.phase = 4
	s.mode.dialog.emit({"id": "fim", "title": "", "text": "", "buttons": []})
	await _kill()
	check(st.settle_exam().get("result", "") == "aprovado" and st.licensed("B"), "aprovado que fechou na última caixa continua aprovado")
	check(st.settle_exam().is_empty(), "registra uma vez só")
	return true


## Reprovar leva às aulas: toda falta que o fiscal anota tem aula em toda categoria.
func t_toda_falta_tem_aula() -> bool:
	_new()
	var law := root.get_node("Law")
	var lost := []
	for cat: String in root.get_node("Catalog").ids("categories"):
		for e: Dictionary in law.infractions():
			if e.detected and cat in e.cats:
				st.d.history = [{"cat": cat, "infractions": [law.record(e.id)]}]
				if st.suggestions(cat).is_empty():
					lost.append(cat + " " + e.id)
	check(lost.is_empty(), "%d faltas sem aula indicada: %s" % [lost.size(), lost.slice(0, 8)])
	st.d.history = [{"cat": "C", "infractions": [law.record("181_XI")]}]
	check(st.suggestions("C")[0].id == "c_vaga", "falta de estacionamento indica a aula de vaga")
	return true
