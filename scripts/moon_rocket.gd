class_name MoonRocket
extends Station
## Das große Endziel im Raumhafen. Fünf Bauteile, danach Start zum Mond.

signal launched

var _stages: Array[Node3D] = []
var _label: Label3D
var _fire: CPUParticles3D
var _flying := false
var _time := 0.0
var _speed := 0.0


func _ready() -> void:
	var m := Shapes.model(self, "moonrocket")
	for i in range(1, 6):
		_stages.append(m.find_child("Stage%d" % i, true, false))
	make_zone(Color(0.55, 0.75, 1.0), 2.0, Vector3(0, 0, 6.2))
	_label = Shapes.label(self, "", Vector3(0, 2.6, 6.2), 52, Color(0.75, 0.88, 1.0))
	_fire = CPUParticles3D.new()
	_fire.emitting = false
	_fire.amount = 160
	_fire.lifetime = 1.3
	_fire.direction = Vector3.DOWN
	_fire.spread = 24.0
	_fire.initial_velocity_min = 6.0
	_fire.initial_velocity_max = 13.0
	_fire.gravity = Vector3.ZERO
	_fire.scale_amount_min = 0.5
	_fire.scale_amount_max = 1.5
	var ball := SphereMesh.new()
	ball.radius = 0.35
	ball.height = 0.7
	ball.radial_segments = 10
	ball.rings = 5
	ball.material = Shapes.mat(Color(1.0, 0.5, 0.12), 0, 0.5, 4.0)
	_fire.mesh = ball
	_fire.position = Vector3(0, 1.0, 0)
	add_child(_fire)
	_show_parts()


func _show_parts() -> void:
	for i in _stages.size():
		_stages[i].visible = i < Game.rocket_parts
		_stages[i].position.y = 0.0


func tick(player_pos: Vector3, delta: float) -> void:
	if _flying:
		_fly(delta)
		return
	update_zone(player_pos, delta)
	if Game.rocket_parts >= Game.ROCKET_PARTS.size():
		_label.text = "Startklar!\nHierher zum Zünden"
		if active:
			_start()
		return
	_label.text = "Mondrakete: %s\n%s" % [Game.ROCKET_PARTS[Game.rocket_parts], Game.format_money(ceilf(Game.rocket_cost() - Game.rocket_paid))]
	if not active or Game.money < 1.0:
		return
	if Engine.get_process_frames() % 5 == 0:
		Sfx.play("cash", 0.6 + Game.rocket_paid / Game.rocket_cost(), -16)
	if Game.pay_rocket(delta):
		var part := _stages[Game.rocket_parts - 1]
		part.visible = true
		part.position.y = 14.0
		create_tween().tween_property(part, "position:y", 0.0, 1.0).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		Sfx.play("upgrade", 0.7, -3)
		get_parent().shake(0.35)
		get_parent().hud.toast("%s fertig! Einkommen dauerhaft x1,5" % Game.ROCKET_PARTS[Game.rocket_parts - 1])


func _start() -> void:
	_flying = true
	_time = 0.0
	_speed = 0.0
	_fire.emitting = true
	_label.text = ""
	Sfx.play("turbo", 0.5, 0)


func _fly(delta: float) -> void:
	_time += delta
	get_parent().shake(0.25 if _time < 5.0 else 0.05)
	if int(_time * 3.0) != int((_time - delta) * 3.0) and _time < 6.0:
		Sfx.play("turbo", 0.45, -3)
	if _time > 1.5:
		_speed += delta * 5.0
		for i in range(1, 5): # der Turm bleibt stehen
			_stages[i].position.y += _speed * delta
		_fire.position.y += _speed * delta
	if _time > 7.5:
		_flying = false
		_fire.emitting = false
		_fire.position.y = 1.0
		Game.finish_launch()
		_show_parts()
		launched.emit()


func flying() -> bool:
	return _flying


## Flughöhe; die Kamera folgt nur ein Stück, dann verschwindet die Rakete im Himmel.
func height() -> float:
	return minf(_stages[1].position.y, 14.0) if _flying else 0.0
