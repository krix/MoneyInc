class_name Gate
extends Station
## Tor zu einem neuen Gebiet. Auf der Fläche stehen bleiben zahlt es ab.

var index := 1
var _bar: Node3D
var _label: Label3D


func setup(p_index: int) -> void:
	index = p_index
	position = Vector3(Game.ZONES[index]["gate"], 0, 0)
	var side := signf(position.x)
	_bar = Shapes.model(self, "gate").find_child("Bar", true, false)
	if Game.zones_open[index]:
		_bar.rotation.x = -PI / 2.2
		return
	make_zone(Color(1.0, 0.8, 0.25), 1.9, Vector3(-3.4 * side, 0, 0))
	_label = Shapes.label(self, "", Vector3(-3.4 * side, 2.4, 0), 52, Color(1.0, 0.87, 0.45))


func tick(player_pos: Vector3, delta: float) -> void:
	if Game.zones_open[index]:
		return
	update_zone(player_pos, delta)
	var z: Dictionary = Game.ZONES[index]
	if Game.zone_locked(index):
		_label.text = "%s\nab %d Anteilen (du: %d)" % [z["name"], z["shares"], Game.shares]
		return
	_label.text = "%s\n%s" % [z["name"], Game.format_money(ceilf(z["cost"] - Game.zones_paid[index]))]
	if paying and Game.money >= 1.0:
		Game.pay_zone(index, delta)
		if Engine.get_process_frames() % 5 == 0:
			Sfx.play("cash", 0.7 + Game.zones_paid[index] / float(z["cost"]), -16)


func open() -> void:
	if not is_instance_valid(_label): # war schon offen
		return
	_label.queue_free()
	for c in get_children():
		if c is MeshInstance3D:
			c.queue_free() # Bodenfläche
	create_tween().tween_property(_bar, "rotation:x", -PI / 2.2, 1.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
