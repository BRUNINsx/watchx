class_name DeviceProfile
extends RefCounted
## Escolhe o preset inicial pelo nome da GPU e pela memória. Texto e números
## entram por parâmetro: dá para testar sem o aparelho.


static func detect() -> String:
	if not OS.has_feature("mobile"):
		return "high"
	var ram := float(OS.get_memory_info().get("physical", 0)) / 1073741824.0
	var best := preset_for(RenderingServer.get_video_adapter_name(), ram, OS.get_processor_count(),
		RenderingServer.get_current_rendering_method() == "gl_compatibility")
	# Aguentar o alto não é aguentar meia hora sem esquentar: alto só por escolha.
	return "medium" if best == "high" else best


## `fallback_gl`: o Vulkan não abriu, sinal de GPU antiga.
static func preset_for(gpu: String, ram_gb: float, cores: int, fallback_gl := false) -> String:
	if fallback_gl or (ram_gb > 0.0 and ram_gb < 3.3) or cores < 6:
		return "low"
	var best := gpu_class(gpu)
	if best.is_empty():
		best = "medium" if ram_gb < 7.0 else "high"
	# Aparelho com pouca memória não segura texturas e sombras do alto.
	return "medium" if best == "high" and ram_gb > 0.0 and ram_gb < 5.3 else best


## "" = GPU desconhecida.
static func gpu_class(gpu: String) -> String:
	var g := gpu.to_lower()
	var n := _number(g)
	if "adreno" in g:
		if n >= 800:
			return "high" if n >= 820 else "medium"
		if n >= 700:
			return "high" if n >= 725 else "medium"
		if n >= 650 and n <= 690:
			return "high"
		return "medium" if n >= 616 else "low"
	if "immortalis" in g:
		return "high"
	if "mali" in g:
		if not "mali-g" in g:
			return "low"            # Mali-T e anteriores
		if n in [77, 78] or n >= 610:
			return "high"
		return "medium" if n in [57, 68, 72, 76, 510] else "low"
	if "xclipse" in g:
		return "high" if n >= 900 else "medium"
	if "powervr" in g:
		return "low"
	if "apple" in g:
		return "high"
	return ""


## Primeiro número do nome: "Adreno (TM) 619" -> 619, "Mali-G57 MC2" -> 57.
static func _number(text: String) -> int:
	var re := RegEx.create_from_string("[0-9]+")
	var m := re.search(text)
	return int(m.get_string()) if m else 0
