class_name SandboxTestBase
extends TestBase
## Base dos testes do Sandbox: cada teste ganha uma partida nova e a desmonta.
## `rig` é dinâmico porque --script compila antes de os autoloads existirem.

var rig: Variant


func open(slot := "") -> void:
	rig = load("res://tests/sandbox/rig.gd").new()
	await rig.start(self, slot)


func close() -> void:
	await rig.stop(self)
	rig = null


## Cria a partida em volta de `body`, que devolve quando terminou.
func press(action: String, seconds := 0.0) -> void:
	Input.action_press(action)
	await process_frame
	await physics_frame
	if seconds > 0.0:
		await sim(seconds)
	Input.action_release(action)
	await process_frame
	await physics_frame
