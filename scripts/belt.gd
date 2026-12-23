class_name Belt
extends Node3D
## Förderband von der Presse zum Verkauf.

signal arrived(cube: Item)

const START := -3.6
const END := 4.6
var _cubes: Array[Item] = []


func _ready() -> void:
	var x := START + 0.5
	while x < END:
		Shapes.model(self, "belt", Vector3(x, 0, 0))
		x += 1.0


func put(cube: Item) -> void:
	cube.state = Item.State.CARRIED
	add_child(cube)
	cube.position = Vector3(START + 0.3, 1.4, randf_range(-0.12, 0.12))
	_cubes.append(cube)


func tick(delta: float) -> void:
	for i in range(_cubes.size() - 1, -1, -1):
		var c := _cubes[i]
		c.position.x += delta * 3.4
		c.position.y = move_toward(c.position.y, 0.8, delta * 5.0)
		if c.position.x >= END:
			_cubes.remove_at(i)
			arrived.emit(c)
