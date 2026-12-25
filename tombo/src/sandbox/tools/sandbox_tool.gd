class_name SandboxTool
extends RefCounted
## Base das ferramentas. A ferramenta decide o que os botões fazem e o que a
## interface mostra; quem desenha é o painel, quem lê a entrada é o SandboxMode.

## Pede para o painel refazer os botões (o estado ou os rótulos mudaram).
signal changed()

var mode: SandboxMode
var id := ""
var title := ""
var icon := ""
var hint := ""


func enter() -> void:
	pass


func exit() -> void:
	cancel()


## Larga o que estiver no meio (antes de desfazer, trocar de ferramenta, salvar).
func cancel() -> void:
	pass


func primary_pressed() -> void:
	pass


func primary_released() -> void:
	pass


func secondary_pressed() -> void:
	pass


func secondary_released() -> void:
	pass


## Passo de física, já com a mira atualizada.
func tick(_delta: float) -> void:
	pass


func primary_label() -> String:
	return "Usar"


## Vazio esconde o botão.
func secondary_label() -> String:
	return ""


## Botões extras: {id, icon, label, hold (repete enquanto segura), on (aceso)}.
func actions() -> Array[Dictionary]:
	return []


func action(_action_id: String, _pressed: bool) -> void:
	pass


## Corpos que a mira deve ignorar agora.
func aim_skip() -> Array[RID]:
	return []


## A ferramenta quer o gesto de olhar para si (girar o objeto)?
func wants_look() -> bool:
	return false


func look(_delta: Vector2) -> void:
	pass


## O que a ferramenta marca além da seleção: nó -> SandboxHighlight.Role.
func marks() -> Dictionary:
	return {}


# --- Atalhos comuns -------------------------------------------------------------

## Alvo da operação: a seleção inteira quando a mira está nela (ou em nada),
## senão só o que está na mira.
func targets() -> Array[Node3D]:
	var aimed := mode.aim.entity
	var selected := mode.selection.items()
	if aimed and not selected.has(aimed):
		return [aimed]
	return selected


func say(text: String) -> void:
	Events.toast.emit(text)


## Avisa quando não há alvo. Devolve a lista para encadear.
func need_targets() -> Array[Node3D]:
	var list := targets()
	if list.is_empty():
		say("Aponte para um objeto")
	return list


## Executa `op` em cada alvo como um passo de desfazer.
func apply_all(label: String, list: Array[Node3D], op: Callable) -> void:
	mode.undo.begin(label, mode.world.uids_of(list))
	for e: Node3D in list:
		op.call(e)
	mode.undo.commit()
	mode.touch()
	Sfx.ui("ui_tap")


static func plural(count: int, one: String, many: String) -> String:
	return "%d %s" % [count, one if count == 1 else many]
