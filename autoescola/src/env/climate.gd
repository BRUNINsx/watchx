extends Node
## Clima e horário da sessão. Este arquivo guarda o ESTADO, que todos consultam;
## o desenho (céu, chuva, névoa, postes) fica nos outros scripts de src/env.

signal changed()

## Predefinições do modo livre e das aulas.
const PRESETS := {
	"dia": {"hour": 10.0, "rain": 0.0, "fog": 0.0},
	"amanhecer": {"hour": 6.2, "rain": 0.0, "fog": 0.25},
	"entardecer": {"hour": 17.7, "rain": 0.0, "fog": 0.05},
	"noite": {"hour": 21.0, "rain": 0.0, "fog": 0.0},
	"chuva": {"hour": 14.0, "rain": 0.7, "fog": 0.2},
	"neblina": {"hour": 8.0, "rain": 0.0, "fog": 0.85},
	"noite_chuva": {"hour": 20.5, "rain": 0.8, "fog": 0.25},
}

var hour := 10.0            ## 0..24
var rain := 0.0             ## 0..1
var fog := 0.0              ## 0..1
var wet := 0.0              ## 0..1: pista molhada (sobe com a chuva, seca devagar).


func apply(preset_id: String) -> void:
	var p: Dictionary = PRESETS.get(preset_id, PRESETS.dia)
	set_state(p.hour, p.rain, p.fog)


func set_state(h: float, r: float, f: float) -> void:
	hour = fposmod(h, 24.0)
	rain = clampf(r, 0.0, 1.0)
	fog = clampf(f, 0.0, 1.0)
	wet = 1.0 if rain > 0.05 else 0.0
	changed.emit()


func is_night() -> bool:
	return hour < 6.0 or hour >= 18.0


func is_raining() -> bool:
	return rain > 0.05


## Quando o CTB (art. 250) manda acender a luz baixa em qualquer veículo.
func needs_headlights() -> bool:
	return is_night() or is_raining() or fog > 0.3


## Multiplica a aderência do pneu no asfalto. Pista molhada perde perto de 30%.
func grip() -> float:
	return lerpf(1.0, 0.7, wet)


## Alcance de visão aproximado (m): o trânsito e os pedestres reagem mais tarde.
func visibility() -> float:
	return lerpf(400.0, 45.0, fog) * lerpf(1.0, 0.65, rain) * (0.6 if is_night() else 1.0)
