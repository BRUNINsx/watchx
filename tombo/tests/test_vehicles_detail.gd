extends TestBase
## Acabamento do veículo: terra na lataria, luzes, escapamento, cubo e LOD.

const IDS: Array[String] = ["compacto", "picape", "esportivo", "caminhao"]


func rig_with(surface: StringName) -> Variant:
	var rig: Variant = load("res://tests/vehicle_rig.gd").new()
	root.add_child(rig)
	rig.floor_(surface)
	return rig


func t_dirt() -> bool:
	var levels := {}
	for surface: StringName in [&"asphalt", &"dirt"]:
		var rig: Variant = rig_with(surface)
		var v: Variant = rig.car("picape")
		rig.launch(v, 60.0)
		v.throttle = 1.0
		for i in 360:
			await physics_frame
		levels[surface] = v.trail.dirt
		if surface == &"dirt":
			var saved: Dictionary = JSON.parse_string(JSON.stringify(v.serialize()))
			v.repair()
			check(v.trail.dirt == 0.0, "repair lava o carro")
			v.apply_state(saved)
			check(absf(v.trail.dirt - float(levels[surface])) < 0.001, "sujeira volta com o salvamento")
			var shown: float = v.visual.body_material.get_shader_parameter(&"dirt")
			check(absf(shown - float(levels[surface])) < 0.02, "shader mostra a sujeira")
		rig.free()
	check(levels[&"asphalt"] == 0.0, "asfalto não suja")
	check(levels[&"dirt"] > 0.1, "terra suja aos poucos (%.2f em 6 s)" % levels[&"dirt"])
	return true


func t_lights() -> bool:
	var rig: Variant = rig_with(&"asphalt")
	var v: Variant = rig.car("compacto")
	for i in 30:
		await physics_frame
	var lamp := func(i: int) -> float: return (v.visual.body_material.get_shader_parameter(&"lamp") as PackedFloat32Array)[i]
	check(lamp.call(4) == 0.0 and lamp.call(5) == 0.0, "parado: freio e ré apagados")
	rig.launch(v, 40.0)
	await physics_frame
	await physics_frame
	v.brake = 1.0
	for i in 5:
		await physics_frame
	check(lamp.call(4) > 1.0 and lamp.call(2) > 1.0, "freando: luz de freio acesa")
	for i in 240:
		await physics_frame
	v.throttle = 0.0
	check(v.dynamics.train.gear < 0 and v.dynamics.forward_speed < -1.0, "segurando o freio, dá ré")
	var stub: Variant = load("res://tests/fakes/fake_driver.gd").new()
	rig.add_child(stub)
	v.set_driver(stub)
	v.brake = 1.0
	for i in 20:
		await physics_frame
	check(lamp.call(5) > 1.0, "ré engatada: luz branca acesa")
	check(not v.trail._pipes.is_empty() and v.trail._pipes[0].emitting, "escapamento solta fumaça com motorista")
	v.set_driver(null)
	await physics_frame
	await physics_frame
	check(not v.trail._pipes[0].emitting, "sem motorista, a fumaça para")
	rig.free()
	return true


func t_caster() -> bool:
	var rig: Variant = rig_with(&"asphalt")
	var v: Variant = rig.car("esportivo")
	v.steer = 1.0
	v.throttle = 0.05
	for i in 40:
		await physics_frame
	var wheel: Node3D = v.visual.wheel_node(0)
	check(absf(wheel.basis.x.y) > 0.03, "roda deita ao esterçar (cáster)")
	var hub: Node3D = v.visual.get_node("Hub0")
	check(absf(hub.basis.x.normalized().dot(wheel.basis.x.normalized())) > 0.999, "disco acompanha a direção")
	rig.free()
	return true


## Orçamento: até 22 mil triângulos no carro inteiro e LOD automático de verdade.
func t_models() -> bool:
	for id in IDS:
		var scene: Node3D = (load("res://assets/vehicles/%s.glb" % id) as PackedScene).instantiate()
		var tris := {}
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			tris[String(mi.name)] = (mi.mesh as ArrayMesh).surface_get_array_index_len(0) / 3
			if mi.name == &"intact":
				var lods: Array = RenderingServer.mesh_get_surface(mi.mesh.get_rid(), 0).get("lods", [])
				var last: int = (lods[-1].index_data as PackedByteArray).size() / (4 if mi.mesh.surface_get_array_len(0) > 65535 else 2) / 3 if not lods.is_empty() else 0
				check(lods.size() >= 2 and last < tris["intact"] * 0.35, "%s: %d níveis de LOD, o último com %d triângulos" % [id, lods.size(), last])
		var rear: int = tris.get("wheel_rear", tris.wheel)
		var total: int = tris.intact + tris.intact_glass + tris.volante + (tris.wheel + rear) * 2 + tris.hub * 4
		check(total <= 22000, "%s: %d triângulos no LOD0" % [id, total])
		scene.free()
	return true
