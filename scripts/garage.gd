class_name Garage
extends Station
## Fuhrpark: Hier steht das nächste Fahrzeug. Auf der Fläche stehen bleiben zahlt es ab.

const SPOT := Vector3(-3.8, 0, 7.6)
const BLOCK := Vector3(-3.8, 1.7, 7.6) ## Hindernis: x, Radius, z
const MODELS: Array[String] = ["worker", "barrow", "forklift", "truck"]

var _show: Node3D
var _label: Label3D


func _ready() -> void:
	position = SPOT
	make_zone(Color(1.0, 0.62, 0.2), 1.5, Vector3(2.4, 0, 2.0))
	_label = Shapes.label(self, "", Vector3(0, 3.1, 0), 52, Color(1.0, 0.85, 0.5))
	refresh()


## Stellt das nächste Fahrzeug hin; am Ende verschwindet der Fuhrpark.
func refresh() -> void:
	if _show:
		_show.queue_free()
		_show = null
	visible = Game.vehicle < Game.VEHICLES.size() - 1
	if visible:
		_show = Shapes.model(self, MODELS[Game.vehicle + 1], Vector3(0, 0, 0.3), Vector3(0, -130, 0))


func tick(spots: Array[Vector3], delta: float) -> void:
	if not visible:
		return
	update_zone(spots, delta)
	var v: Dictionary = Game.VEHICLES[Game.vehicle + 1]
	_label.text = "%s\n%s" % [("2 x " if Game.coop else "") + v["name"], Game.format_money(ceilf(maxf(0.0, Game.vehicle_cost() - Game.vehicle_paid)))]
	if paying and Game.money > 0.0:
		if Engine.get_process_frames() % 5 == 0:
			Sfx.play("cash", 0.7 + Game.vehicle_paid / Game.vehicle_cost(), -16)
		var before := Game.vehicle
		Game.pay_vehicle(delta)
		locked = Game.vehicle != before # Restgeld fließt nicht gleich ins nächste Fahrzeug
