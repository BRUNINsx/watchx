extends Node
## Primeira cena. Com argumentos de linha de comando vai direto a uma partida
## (testes e capturas); sem eles abre o menu.
##   godot --path . -- --free=vila_tombo --vehicle=compacto
##   godot --path . -- --level=primeiro_tombo
##   godot --path . -- --sandbox=vila_tombo


func _ready() -> void:
	await get_tree().process_frame
	var args := {}
	for arg: String in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		args[parts[0]] = parts[1] if parts.size() > 1 else ""
	if args.has("free"):
		Game.start_free(args.free, args.get("vehicle", ""))
	elif args.has("level"):
		Game.start_level(args.level)
	elif args.has("sandbox"):
		Game.start_sandbox(args.sandbox)
	else:
		Game.goto_menu()
