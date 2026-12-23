class_name Drone
extends Node3D
## Sammelt selbstständig Schrott und wirft ihn in die Presse.

const HEIGHT := 3.4
var main: Node
var index := 0
var _load: Array[Item] = []
var _target: Item
var _wait := 0.0
var _rotors: Array[Node3D] = []
var _vel := Vector3.ZERO


func _ready() -> void:
	var m := Shapes.model(self, "drone", Vector3.ZERO, Vector3.ZERO, Vector3.ONE * 1.25)
	for r: Node3D in m.find_children("Rotor*", "Node3D", true, false):
		_rotors.append(r)
		if Mobile.on: # Rotorschatten sieht man auf dem Handy nicht
			for g: GeometryInstance3D in [r] + r.find_children("*", "GeometryInstance3D", true, false):
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func tick(delta: float) -> void:
	for r in _rotors:
		r.rotation.y += delta * 40.0
	var goal := position
	var press: ScrapPress = main.station_near(position)["press"]
	if _load.size() >= Game.drone_load():
		goal = press.hopper() + Vector3(0, HEIGHT + 1.6, 0)
		if _flat(goal) < 1.2:
			_drop(press)
	else:
		if not is_instance_valid(_target) or _target.state != Item.State.GROUND:
			_target = null
			_wait -= delta
			if _wait <= 0.0:
				_wait = 0.25
				_target = main.find_for_drone(position, index)
				if _target:
					_target.claimed = true
				elif not _load.is_empty():
					goal = press.hopper()
					if _flat(goal) < 1.2:
						_drop(press)
		if _target:
			goal = _target.position + Vector3.UP * 1.1
			if position.distance_to(goal) < 0.5:
				_grab()
	var to := goal - position
	# in der Ferne hoch fliegen, erst kurz vor dem Ziel sinken
	if Vector2(to.x, to.z).length() > 2.5:
		to.y = HEIGHT + index * 0.25 - position.y
	_vel = _vel.lerp(to.limit_length(1.0) * Game.drone_speed(), 1.0 - exp(-6.0 * delta))
	position += _vel * delta
	if Vector2(_vel.x, _vel.z).length() > 0.5:
		rotation.y = lerp_angle(rotation.y, atan2(-_vel.x, -_vel.z), 1.0 - exp(-6.0 * delta))
	rotation.x = lerpf(rotation.x, -0.03 * Vector2(_vel.x, _vel.z).length(), 1.0 - exp(-5.0 * delta))


func _flat(p: Vector3) -> float:
	return Vector2(p.x - position.x, p.z - position.z).length()


func _grab() -> void:
	main.items.erase(_target)
	_target.state = Item.State.CARRIED
	_target.reparent(self)
	_load.append(_target)
	var i := _load.size() - 1
	_target.visible = i < 14
	_target.position = Vector3(sin(i * 2.4) * 0.2, -0.5 - 0.09 * i, cos(i * 2.4) * 0.2)
	_target = null


func _drop(press: ScrapPress) -> void:
	for it in _load:
		it.visible = true
		main.feed_press(press, it, 0.0)
	_load.clear()
