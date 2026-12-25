class_name ToolImpulse
extends SandboxTool
## Um empurrão na direção da mira (ou para cima), do mesmo tanto para qualquer
## peso.

const POWERS := [["Médio", 9.0], ["Forte", 18.0], ["Absurdo", 40.0], ["Fraco", 4.0]]

var power := 0


func _init() -> void:
	id = "impulse"
	title = "Impulso"
	icon = "impulse"
	hint = "Empurra na direção da mira"


func primary_label() -> String:
	return "Empurrar"


func secondary_label() -> String:
	return "Para cima"


func actions() -> Array[Dictionary]:
	return [{"id": "power", "icon": "power", "label": POWERS[power][0]}]


func action(_action_id: String, pressed: bool) -> void:
	if pressed:
		power = (power + 1) % POWERS.size()
		changed.emit()


func primary_pressed() -> void:
	# Um fio para cima: sem isso o atrito do chão come metade do empurrão.
	push((mode.aim.direction + Vector3.UP * 0.12).normalized())


func secondary_pressed() -> void:
	push(Vector3.UP)


func push(dir: Vector3) -> void:
	var list := need_targets()
	var free := list.filter(func(e: Node3D) -> bool: return not SandboxItem.is_held_still(e))
	if free.is_empty():
		if not list.is_empty():
			say("Está parado: descongele ou ligue a física")
		return
	apply_all("Impulso", free, func(e: Node3D) -> void: SandboxItem.add_velocity(e, dir * float(POWERS[power][1])))
	Events.camera_shake.emit(0.15)
