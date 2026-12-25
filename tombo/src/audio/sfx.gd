extends Node
## Áudio com pool de vozes. Ids vêm de data/sounds.json. (Versão mínima da
## fundação; o Audio System completo substitui a implementação, não a API.)

func play(_id: String, _volume := 1.0, _pitch := 1.0) -> void:
	pass


func play_3d(_id: String, _pos: Vector3, _intensity := 1.0, _pitch := 1.0) -> void:
	pass


func ui(_id := "ui_tap") -> void:
	pass


func music(_id: String) -> void:
	pass


## O Vehicle chama no próprio _ready: cria motor, pneus e vento ligados a ele.
func attach_vehicle(_vehicle: Vehicle) -> void:
	pass
