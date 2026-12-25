extends TestBase


func t_catalog() -> bool:
	var catalog: Node = root.get_node("Catalog")
	check(catalog.call("has", "vehicles", "compacto"), "catálogo tem o veículo inicial")
	check((catalog.call("get_def", "vehicles", "nada") as Dictionary).is_empty(), "id inexistente devolve vazio")
	return true


func t_save_recovers_from_corruption() -> bool:
	var save: Node = root.get_node("Save")
	save.call("write_json", "x.json", {"v": 1})
	save.call("write_json", "x.json", {"v": 2})
	check(save.call("read_json", "x.json").get("v") == 2.0, "lê o último valor")
	var f := FileAccess.open(String(save.get("root")).path_join("x.json"), FileAccess.WRITE)
	f.store_string("{quebrado")
	f.close()
	check(save.call("read_json", "x.json").get("v") == 1.0, "recupera da cópia anterior")
	return true


func t_profile_economy() -> bool:
	var profile: Node = root.get_node("Profile")
	profile.call("reset")
	var start: int = profile.call("money")
	check(not profile.call("try_spend", start + 1), "não gasta mais do que tem")
	check(profile.call("try_spend", 100) and profile.call("money") == start - 100, "gasta e desconta")
	profile.call("add_money", 50)
	check(profile.call("money") == start - 50, "ganha")
	check(profile.call("owns", "vehicles", "compacto"), "começa com o veículo inicial")
	return true
