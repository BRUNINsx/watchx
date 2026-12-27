class_name TestBase
extends SceneTree
## Cada tests/test_*.gd herda daqui e escreve casos em métodos `t_nome`, que podem
## esperar quadros. Um caso tem de verificar algo e devolver true no fim; assim, um
## erro no meio não passa despercebido. Execução: tests/run.sh [filtro]

var passed := 0
var failed := 0


func _initialize() -> void:
	await process_frame
	Engine.max_fps = 0
	(root.get_node("Save") as Node).set("root", "user://teste/%d" % OS.get_process_id())
	var wanted := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			wanted = a.substr(7)
	for name: String in _cases():
		if wanted == "" or wanted == name:
			await _run(name)
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(int(failed > 0))


func _cases() -> Array:
	return get_method_list().map(func(m: Dictionary) -> String: return m.name).filter(func(n: String) -> bool: return n.begins_with("t_"))


func _run(name: String) -> void:
	var seen := passed + failed
	var finished: Variant = await call(name)
	if finished == null or finished == false:
		check(false, name + ": parou no meio")
	elif seen == passed + failed:
		check(false, name + ": não verificou nada")


func check(ok: bool, what: String) -> void:
	passed += int(ok)
	failed += int(not ok)
	if ok:
		print("  ok   " + what)
	else:
		printerr("FAIL " + what)


## Igualdade com folga.
func near(got: float, want: float, slack: float, what: String) -> void:
	check(is_finite(got) and absf(got - want) <= slack, "%s: %.3f (quer %.3f, folga %.3f)" % [what, got, want, slack])


## Deixa correr `seconds` de tempo do jogo.
func sim(seconds: float) -> void:
	var left := ceili(seconds * Engine.physics_ticks_per_second)
	while left > 0:
		await physics_frame
		left -= 1
