class_name SpeedCameras
extends RefCounted
## Radares fixos do mapa (`net.cameras`): fotografam quem passa pelo laço acima
## do limite. A tolerância é a do equipamento: 7 km/h até 100 km/h, 7% acima.

var sys: TrafficSystem
var _was := PackedFloat32Array()


func setup(s: TrafficSystem) -> void:
	sys = s
	_was.resize(s.net.cameras.size())
	_was.fill(NAN)


func step(_dt: float) -> void:
	var u := sys.player.user
	if u == null:
		return
	if _was.size() != sys.net.cameras.size():
		_was.resize(sys.net.cameras.size())
		_was.fill(NAN)
	for i in _was.size():
		var cam := sys.net.cameras[i]
		if sys.player.lane != cam.lane:
			_was[i] = NAN
			continue
		var s := sys.net.lanes[cam.lane].project(u.pos).x + u.half_len
		if not is_nan(_was[i]) and _was[i] < cam.s and s >= cam.s and s - _was[i] < 8.0:
			var kmh := u.vel.length() * 3.6
			var limit: float = cam.limit
			if kmh > limit + maxf(7.0, limit * 0.07):
				Events.speed_camera.emit(u.node, kmh, limit)
		_was[i] = s
