extends Node
## Partículas e marcas com pool. Quem quer efeito chama por nome; batidas chegam
## sozinhas por `Events.impact`. As receitas ficam em FxLibrary.

var slow_motion: SlowMotion

var _bursts: BurstPool
var _skids: SkidMarks
var _impacts := ImpactFx.new()
var _match_id := 0
var _warned := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_bursts = BurstPool.new()
	_bursts.name = "Bursts"
	add_child(_bursts)
	_skids = SkidMarks.new()
	_skids.name = "Skids"
	add_child(_skids)
	slow_motion = SlowMotion.new()
	slow_motion.name = "SlowMotion"
	slow_motion.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(slow_motion)
	Events.impact.connect(_impacts.push)
	Quality.changed.connect(_bursts.refresh_quality)
	Events.control_target_changed.connect(func(_t: Node3D) -> void: _watch_match())


func _physics_process(_delta: float) -> void:
	_impacts.flush()


# --- API ----------------------------------------------------------------------

## kind: dust, smoke, sparks, glass, wood, concrete, dirt, metal, confetti, stars, fire.
func burst(kind: StringName, pos: Vector3, normal := Vector3.UP, intensity := 1.0) -> void:
	if not FxLibrary.KINDS.has(kind):
		_warn(kind)
		return
	if intensity <= 0.02:
		return
	_bursts.fire(kind, pos, normal, intensity)
	var extra: Array = FxLibrary.KINDS[kind].get("with", [])
	if not extra.is_empty():
		_bursts.fire(extra[0], pos, normal, intensity * float(extra[1]))


## Marca de pneu contínua. `wheel_id` identifica a roda; `strength` 0 encerra a marca.
func skid(wheel_id: int, pos: Vector3, normal: Vector3, width: float, strength: float) -> void:
	_skids.mark(wheel_id, pos, normal, width, clampf(strength, 0.0, 1.0))


## Emissor contínuo preso a um nó ("smoke", "steam", "exhaust", "fire").
## Quem chama guarda e ajusta `emitting`/`amount_ratio`, ou libera.
func attach(kind: StringName, parent: Node3D, offset := Vector3.ZERO) -> GPUParticles3D:
	if not FxLibrary.STREAMS.has(kind):
		_warn(kind)
		return null
	var p := FxLibrary.build(FxLibrary.STREAMS[kind], false)
	parent.add_child(p)
	p.position = offset
	p.emitting = true
	return p


## Apaga marcas e partículas (partida nova ou reinício).
func clear() -> void:
	_bursts.clear()
	_skids.clear()
	slow_motion.cancel()


# --- Interno ------------------------------------------------------------------

func _watch_match() -> void:
	if not Game.is_playing() or Game.gameplay.get_instance_id() == _match_id:
		return
	_match_id = Game.gameplay.get_instance_id()
	Game.gameplay.restarted.connect(clear)
	clear()


func _warn(kind: StringName) -> void:
	if not _warned.has(kind):
		_warned[kind] = true
		push_warning("Fx: efeito desconhecido '%s'" % kind)


## Malhas estáticas seguram material e textura: soltar antes do motor fechar.
func _exit_tree() -> void:
	FxLibrary.release()
