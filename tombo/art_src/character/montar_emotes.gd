extends SceneTree
## JSON assado por gerar_emotes.py ou gerar_movimento.py -> assets/animations/<nome>.res
##   godot --headless --path . --script res://art_src/character/montar_emotes.gd -- /caminho/arquivo.json [emotes|movimento]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_name := args[1] if args.size() > 1 else "emotes"
	var data: Array = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var lib := AnimationLibrary.new()
	for c: Dictionary in data:
		var a := Animation.new()
		a.length = c.length
		a.loop_mode = Animation.LOOP_LINEAR if c.loop else Animation.LOOP_NONE
		var rt := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(rt, NodePath("Skeleton3D:root"))
		a.rotation_track_insert_key(rt, 0.0, Quaternion(-sqrt(0.5), 0, 0, sqrt(0.5)))
		var pt := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(pt, NodePath("Skeleton3D:pelvis"))
		var n: int = c.pelvis.size()
		for i in n:
			var p: Array = c.pelvis[i]
			a.position_track_insert_key(pt, float(c.length) * i / (n - 1), Vector3(p[0], p[1], p[2]))
		for bone: String in c.rot:
			var t := a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(t, NodePath("Skeleton3D:" + bone))
			for i in n:
				var q: Array = c.rot[bone][i]
				a.rotation_track_insert_key(t, float(c.length) * i / (n - 1), Quaternion(q[0], q[1], q[2], q[3]).normalized())
		a.optimize(0.0015, 0.004, 4)
		lib.add_animation(c.name, a)
	var out := "res://assets/animations/%s.res" % out_name
	print(out_name, ": ", error_string(ResourceSaver.save(lib, out, ResourceSaver.FLAG_COMPRESS)), " ", lib.get_animation_list().size(),
		" clipes, ", FileAccess.get_file_as_bytes(out).size() / 1024, " KB")
	quit()
