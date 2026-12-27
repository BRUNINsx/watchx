class_name DriverProfile
extends RefCounted
## Jeito de dirigir. Muda conforto, folga e paciência; nunca a obediência a
## vermelho e Pare. Os descuidos do distraído são pequenos: demora a sair,
## esquece a seta, balança na faixa.

## desire: fração do limite · headway: s atrás do outro · accel, brake: m/s²
## margin: folga (s) para entrar num cruzamento · patience: s antes de ultrapassar ou buzinar
const KINDS := {
	&"cauteloso": {"desire": 0.86, "headway": 2.1, "accel": 1.2, "brake": 1.6, "margin": 2.6, "patience": 9.0, "forget": 0.0, "delay": 1.2, "drift": 0.05, "weight": 0.25},
	&"normal": {"desire": 0.95, "headway": 1.6, "accel": 1.6, "brake": 1.9, "margin": 1.8, "patience": 6.0, "forget": 0.03, "delay": 0.8, "drift": 0.07, "weight": 0.5},
	&"apressado": {"desire": 1.04, "headway": 1.3, "accel": 2.1, "brake": 2.2, "margin": 1.3, "patience": 3.0, "forget": 0.08, "delay": 0.4, "drift": 0.05, "weight": 0.15},
	&"distraido": {"desire": 0.90, "headway": 1.9, "accel": 1.4, "brake": 2.0, "margin": 2.2, "patience": 8.0, "forget": 0.30, "delay": 2.4, "drift": 0.20, "weight": 0.1},
}


static func pick(rng: RandomNumberGenerator) -> StringName:
	var r := rng.randf()
	for k: StringName in KINDS:
		r -= KINDS[k].weight
		if r <= 0.0:
			return k
	return &"normal"
