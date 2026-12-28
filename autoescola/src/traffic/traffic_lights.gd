class_name TrafficLights
extends RefCounted
## Semáforos: fases do mapa com verde, amarelo e vermelho geral. O grupo de
## pedestre abre com a fase, pisca (amarelo) enquanto dá para terminar a
## travessia e nunca fica verde junto com os carros que passam pela faixa dele.

const WALK := 1.0                   ## m/s: quem já começou precisa terminar.
const EVERY := 0.1                  ## As cores mudam em segundos: conferir a cada quadro é desperdício.
const MIN_PED_GREEN := 4.0

var net: RoadNet
## {phases: [{t0, green, yellow, end}], cycle, t, groups: {grupo: [fases]}}
var _units: Array[Dictionary] = []
var _unit_of := {}                  ## grupo -> unidade
var flashing := {}                  ## Cruzamentos em amarelo piscante (há um agente no comando).
var _beat := 0.0
var _due := 0.0
var _clear := {}                    ## grupo de pedestre -> tempo de travessia (s)


func setup(n: RoadNet) -> void:
	net = n
	var enemies := _ped_enemies()
	for l in net.lights:
		var phases: Array[Dictionary] = []
		var groups := {}
		var t := 0.0
		for i: int in l.phases.size():
			var p: Dictionary = l.phases[i]
			var g := float(p.green)
			var y := float(p.get("yellow", 3))
			phases.append({"t0": t, "green": g, "yellow": y, "end": t + g + y + float(p.get("all_red", 1))})
			t = phases[i].end
			for name: String in p.groups:
				if name.begins_with("P") and _clash(enemies.get(name, []), p.groups):
					push_warning("Semáforo: %s abre junto com carros na mesma faixa de pedestre" % name)
					continue
				groups.get_or_add(StringName(name), []).append(i)
		var u := {"phases": phases, "cycle": t, "t": fposmod(float(l.get("offset", 0)), maxf(t, 1.0)), "groups": groups, "junction": int(l.junction)}
		_units.append(u)
		for g: StringName in groups:
			_unit_of[g] = u
	step(0.0)


## Grupos de carro que param antes de cada faixa de pedestre semaforizada.
func _ped_enemies() -> Dictionary:
	var out := {}
	for c in net.crosswalks:
		if c.group == &"":
			continue
		_clear[c.group] = maxf((c.a as Vector3).distance_to(c.b) / WALK, _clear.get(c.group, 0.0))
		for ls: Array in c.lanes:
			for st: Dictionary in net.stops_of(int(ls[0])):
				if st.group != &"" and st.s <= float(ls[1]) + 1.0:
					out.get_or_add(String(c.group), []).append(String(st.group))
	return out


func _clash(enemies: Array, groups: Array) -> bool:
	for e: String in enemies:
		if groups.has(e):
			return true
	return false


func step(dt: float) -> void:
	_beat = fposmod(_beat + dt, 1.0)
	for u in _units:
		u.t = fposmod(u.t + dt, u.cycle)
	_due -= dt
	if _due > 0.0:
		return
	_due = EVERY
	for u in _units:
		if flashing.has(u.junction):
			for g: StringName in u.groups:
				net.set_light(g, &"yellow" if _beat < 0.5 and not _clear.has(g) else &"off")
			continue
		for g: StringName in u.groups:
			net.set_light(g, _state(u, g))


func _state(u: Dictionary, g: StringName) -> StringName:
	var ped: bool = _clear.has(g)
	for i: int in u.groups[g]:
		var p: Dictionary = u.phases[i]
		if u.t < p.t0 or u.t >= p.end:
			continue
		var t: float = u.t - p.t0
		# Fase seguinte também abre este grupo: continua verde sem piscar.
		if (u.groups[g] as Array).has((i + 1) % u.phases.size()) and u.phases.size() > 1:
			return &"green"
		var go := _go_time(p, g) if ped else float(p.green)
		if t < go:
			return &"green"
		if t < p.green + p.yellow:
			return &"yellow"
	return &"red"


func _go_time(p: Dictionary, g: StringName) -> float:
	return maxf(p.green + p.yellow - _clear[g], minf(MIN_PED_GREEN, p.green))


## Cruzamento que o grupo comanda (-1 se nenhum).
func junction_of(g: StringName) -> int:
	return _unit_of[g].junction if _unit_of.has(g) else -1


## Segundos de verde que ainda restam (0 se não está verde).
func green_left(g: StringName) -> float:
	if not _unit_of.has(g) or net.light(g) != &"green":
		return 0.0
	var u: Dictionary = _unit_of[g]
	for i: int in u.groups[g]:
		var p: Dictionary = u.phases[i]
		if u.t >= p.t0 and u.t < p.end:
			var go := _go_time(p, g) if _clear.has(g) else float(p.green)
			return maxf(p.t0 + go - u.t, 0.0)
	return 0.0


## Tempo até quem está andando no verde ou no piscante precisar ter saído da pista.
func clearance_left(g: StringName) -> float:
	if not _unit_of.has(g):
		return 0.0
	var u: Dictionary = _unit_of[g]
	for i: int in u.groups[g]:
		var p: Dictionary = u.phases[i]
		if u.t >= p.t0 and u.t < p.end:
			return maxf(p.end - u.t, 0.0)
	return 0.0
