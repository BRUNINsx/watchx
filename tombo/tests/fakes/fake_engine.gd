extends "res://tests/fakes/fake_vehicle.gd"
## Carro parado só com giro e acelerador, para testar o som do motor.

var rpm := 0.0


func rpm_ratio() -> float:
	return rpm


func skid_amount() -> float:
	return 0.0
