extends SceneTree
## Ferramenta: grava o .tscn dos mapas a partir do layout gerado em Python.
## Uso: godot --headless --path . --script res://src/world/builder/build_map.gd -- vila_tombo


func _initialize() -> void:
	await process_frame   # os autoloads só existem depois do primeiro quadro
	for id: String in OS.get_cmdline_user_args():
		(load("res://src/world/builder/map_builder.gd") as GDScript).new().call("build", id)
	quit()
