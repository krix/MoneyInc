class_name Shop
extends Station
## Verkaufspunkt: Waage mit Kassenhäuschen.

var _coins: CPUParticles3D
var _coin: Node3D
var _sign: Label3D
var _pop := 0.0


func _ready() -> void:
	_coin = Shapes.model(self, "shop").find_child("Coin", true, false)
	_sign = Shapes.label(self, "VERKAUF", Vector3(0, 5.0, 0), 64, Color(0.65, 1.0, 0.65))
	_coins = CPUParticles3D.new()
	_coins.emitting = false
	_coins.amount = 48
	_coins.lifetime = 0.8
	_coins.direction = Vector3.UP
	_coins.spread = 35.0
	_coins.initial_velocity_min = 5.0
	_coins.initial_velocity_max = 9.0
	_coins.gravity = Vector3(0, -20, 0)
	_coins.angular_velocity_min = -500.0
	_coins.angular_velocity_max = 500.0
	_coins.particle_flag_rotate_y = true
	_coins.mesh = Shapes.cyl(0.13, 0.04, 0.13, 10)
	_coins.mesh.material = Shapes.mat(Color(1.0, 0.75, 0.15), 0.6, 0.3, 0.8)
	_coins.position = Vector3(0, 2.4, 0.8)
	add_child(_coins)
	make_zone(Color(0.35, 0.95, 0.45), 3.4)


func counter() -> Vector3:
	return global_position + Vector3(0, 1.5, 0.7)


func pop() -> void:
	_pop = 1.0


func tick(delta: float) -> void:
	_pop = move_toward(_pop, 0.0, delta * 4.0)
	_coin.rotation.y += delta * (1.2 + _pop * 10.0)
	_coins.emitting = _pop > 0.0
	_sign.scale = Vector3.ONE * (1.0 + _pop * 0.2)
