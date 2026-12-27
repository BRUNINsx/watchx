class_name TestBase
extends SceneTree
## Base dos testes headless. Cada arquivo tests/test_*.gd estende isto e define
## métodos `t_*` (podem usar await). Rodar todos: tests/run.sh
## Um teste que morre no meio conta como falha.

var passed := 0
var failed := 0


func _initialize() -> void:
	Engine.max_fps = 0
	await process_frame
	# Nunca tocar no progresso real de quem roda os testes.
	var save: Node = root.get_node("Save")
	save.set("root", "user://test_%d/" % OS.get_process_id())
	var only := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	for m: Dictionary in get_method_list():
		var n: String = m.name
		if n.begins_with("t_") and (only.is_empty() or n == only):
			var before := passed + failed
			var ok: Variant = await call(n)
			if ok != true:
				failed += 1
				printerr("FAIL %s: não terminou (erro em execução?)" % n)
			elif passed + failed == before:
				failed += 1
				printerr("FAIL %s: sem verificação" % n)
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("  ok   ", label)
	else:
		failed += 1
		printerr("FAIL ", label)


func near(actual: float, expected: float, tol: float, label: String) -> void:
	check(absf(actual - expected) <= tol, "%s (%.3f, esperado %.3f ±%.3f)" % [label, actual, expected, tol])


## Avança a simulação `seconds` de tempo de jogo.
func sim(seconds: float) -> void:
	for i in int(ceil(seconds * Engine.physics_ticks_per_second)):
		await physics_frame
