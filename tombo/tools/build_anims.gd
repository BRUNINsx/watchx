extends SceneTree
## Junta as animações base (CC0, Quaternius UAL1 e UAL2 "Standard") numa só
## AnimationLibrary, com os nomes de osso do UAL2 e só o que o jogo usa.
##   godot --headless --path . --script res://tools/build_anims.gd -- /pasta/com/os/glb
## Baixar de opengameart.org/content/universal-animation-library e ...-library-2.

const OUT := "res://assets/animations/base.res"
const SOURCES := {
	"AnimationLibrary_Godot_Standard.glb": [
		"A_TPose", "Crouch_Fwd_Loop", "Crouch_Idle_Loop", "Dance_Loop", "Driving_Loop", "Fixing_Kneeling",
		"Hit_Chest", "Hit_Head", "Idle_Loop", "Idle_Talking_Loop", "Interact", "Jog_Fwd_Loop", "Jump_Land",
		"Jump_Loop", "Jump_Start", "PickUp_Table", "Punch_Cross", "Punch_Jab", "Push_Loop", "Roll", "Sitting_Enter", "Sitting_Exit",
		"Sitting_Idle_Loop", "Sprint_Loop", "Swim_Fwd_Loop", "Swim_Idle_Loop", "Walk_Formal_Loop", "Walk_Loop",
	],
	"UAL2_Standard.glb": [
		"ClimbUp_1m_RM", "Hit_Knockback", "Idle_FoldArms_Loop", "Idle_No_Loop", "Idle_Rail_Call", "Idle_Rail_Loop",
		"Idle_TalkingPhone_Loop", "LayToIdle", "Melee_Hook", "NinjaJump_Idle_Loop", "NinjaJump_Land", "NinjaJump_Start",
		"OverhandThrow", "Slide_Exit", "Slide_Loop", "Slide_Start", "Walk_Carry_Loop", "Yes", "Zombie_Idle_Loop",
		"Zombie_Walk_Fwd_Loop",
	],
}
const RENAME := {
	"DEF-hips": "pelvis", "DEF-spine.001": "spine_01", "DEF-spine.002": "spine_02", "DEF-spine.003": "spine_03",
	"DEF-neck": "neck_01", "DEF-head": "Head", "DEF-shoulder": "clavicle", "DEF-upper_arm": "upperarm",
	"DEF-forearm": "lowerarm", "DEF-hand": "hand", "DEF-thigh": "thigh", "DEF-shin": "calf", "DEF-foot": "foot",
	"DEF-toe": "ball",
}


func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var lib := AnimationLibrary.new()
	for file: String in SOURCES:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(dir.path_join(file), state) != OK:
			printerr("não abriu ", file)
			quit(1)
			return
		var scene := doc.generate_scene(state, 30)
		var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		for clip: String in SOURCES[file]:
			lib.add_animation(clip, _convert(player.get_animation(clip), clip.ends_with("_Loop")))
		scene.free()
	var err := ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)
	print("salvo ", OUT, " ", error_string(err), " ", lib.get_animation_list().size(), " clipes, ",
		FileAccess.get_file_as_bytes(OUT).size() / 1024, " KB")
	quit(0 if err == OK else 1)


func _convert(src: Animation, loop: bool) -> Animation:
	var a: Animation = src.duplicate(true)
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for i in range(a.get_track_count() - 1, -1, -1):
		var bone := _bone_name(String(a.track_get_path(i).get_concatenated_subnames()))
		var type := a.track_get_type(i)
		# Só quadril e raiz se deslocam; o resto do corpo é rotação. Escala nunca muda.
		var keep := type == Animation.TYPE_ROTATION_3D or (type == Animation.TYPE_POSITION_3D and bone in ["root", "pelvis"])
		if bone.contains("leaf"):
			keep = false
		if keep:
			a.track_set_path(i, NodePath("Skeleton3D:" + bone))
		else:
			a.remove_track(i)
	a.optimize(0.004, 0.006, 3)
	return a


func _bone_name(n: String) -> String:
	# O importador troca o ponto por sublinhado: DEF-upper_arm.L -> DEF-upper_arm_L
	if not n.begins_with("DEF-"):
		return n
	var side := ""
	for s: String in ["_L", "_R", ".L", ".R"]:
		if n.ends_with(s):
			side = "_" + s.right(1).to_lower()
			n = n.left(-2)
	n = n.replace("spine_0", "spine.0")
	if RENAME.has(n):
		return RENAME[n] + side
	# Dedos: DEF-f_index_01 -> index_01, DEF-thumb_01 -> thumb_01
	return n.trim_prefix("DEF-").trim_prefix("f_").replace(".0", "_0") + side
