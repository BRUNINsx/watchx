extends TestBase
## O .gitignore da raiz descarta pastas chamadas `screens/`: as telas do jogo já
## ficaram fora do repositório por causa disso. Nenhum fonte pode estar ignorado.


func t_fontes_versionados() -> bool:
	var out := []
	if OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "ls-files", "--others", "--ignored", "--exclude-standard", "--", "src", "data", "tests", "docs"], out) != 0:
		check(true, "sem git por perto: nada a conferir")
		return true
	var lost: Array = String(out[0]).split("\n", false)
	check(lost.is_empty(), "fontes fora do git: %s" % [lost.slice(0, 5)])
	return true
