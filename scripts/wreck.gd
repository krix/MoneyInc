class_name Wreck
extends Node3D
## Großes Teil zum Rammen. Zerspringt in Schrott und kommt später neu vom Himmel.

const RESPAWN := 16.0
var zone := 0
var hp := 1.0
var max_hp := 1.0
var radius := 1.5
var alive := false
var hit_wait := 0.0
var _timer := 0.0
var _fall := 0.0
var _model: Node3D
var _bar: Node3D
var _fill: MeshInstance3D
var _squash := 0.0
var carried := false    ## liegt auf der Gabel
var vault := false      ## Ereignis: Tresor mit Zeitlimit, kommt nicht wieder


func setup(p_zone: int) -> void:
	zone = p_zone
	var z: Dictionary = Game.ZONES[zone]
	radius = z["wreck_radius"]
	max_hp = z["wreck_hp"]
	var id: String = z["wreck"]
	if vault:
		id = "vault"
		radius = 1.4
		max_hp = Game.ram_damage() * 24.0
	var paints: Array[Color] = [Color(0.55, 0.10, 0.07), Color(0.08, 0.25, 0.42), Color(0.62, 0.50, 0.25), Color(0.16, 0.30, 0.13)]
	_model = Shapes.model(self, id, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, paints.pick_random())
	_bar = Node3D.new()
	add_child(_bar)
	_bar.position.y = 2.9
	Shapes.add(_bar, Shapes.box(Vector3(1.9, 0.26, 0.05)), Shapes.mat(Color(0.05, 0.05, 0.07), 0, 1))
	_fill = Shapes.add(_bar, Shapes.box(Vector3(1.8, 0.18, 0.06)), Shapes.mat(Color(1.0, 0.45, 0.1), 0, 1, 0.8))
	_bar.rotation = Vector3(-0.75, PI / 4, 0)
	_bar.rotation_order = EULER_ORDER_YXZ
	arrive()


func arrive() -> void:
	carried = false
	_model.scale = Vector3.ONE
	hp = max_hp
	alive = false
	_fall = 14.0
	visible = true
	_model.rotation.y = randf() * TAU
	_bar.visible = false


## true, wenn dieser Treffer das Wrack zerlegt.
func hit(damage: float) -> bool:
	hp -= damage
	_squash = 1.0
	_bar.visible = true
	_fill.scale.x = maxf(hp / max_hp, 0.001)
	if hp > 0.0:
		return false
	alive = false
	visible = false
	_timer = RESPAWN * (0.5 if Game.perk("chain") > 0 else 1.0)
	return true


## Gibt true zurück, wenn das Wrack gerade aufgeschlagen ist.
func tick(delta: float) -> bool:
	hit_wait = maxf(0.0, hit_wait - delta)
	_squash = move_toward(_squash, 0.0, delta * 5.0)
	_model.scale = Vector3(1.0 + _squash * 0.12, 1.0 - _squash * 0.22, 1.0 + _squash * 0.12)
	if alive or carried or (vault and hp <= 0.0):
		return false
	if _timer > 0.0:
		_timer -= delta
		if _timer <= 0.0:
			arrive()
		return false
	_fall = maxf(0.0, _fall - delta * 22.0)
	_model.position.y = _fall
	if _fall <= 0.0:
		alive = true
		_squash = 1.0
		return true
	return false
