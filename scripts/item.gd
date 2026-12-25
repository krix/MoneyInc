class_name Item
extends MeshInstance3D
## Ein Schrottteil oder gepresster Würfel.

enum State { FALLING, GROUND, FLYING, CARRIED, GONE }

var kind := "can"
var value := 1.0
var golden := false
var cube := false
var zone := -1       ## Gebiet, in dem das Teil zählt
var taker := 0       ## Spieler, zu dem das Teil fliegt
var claimed := false ## eine Drohne ist unterwegs
var state := State.FALLING
var vel := Vector3.ZERO
var spin := Vector3.ZERO
var fly_time := 0.0
var batch := 0       ## Modell und Gold als Zahl, für ItemBatch


static func create(p_kind: String, p_value: float, p_golden := false, p_cube := false) -> Item:
	var it := Item.new()
	it.kind = p_kind
	it.golden = p_golden
	it.value = p_value
	it.cube = p_cube
	it.mesh = Shapes.item_mesh(p_kind, p_cube)
	if p_golden:
		it.material_override = Shapes.gold_material()
	it.batch = it.mesh.get_instance_id() * 2 + int(p_golden)
	it.spin = Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5))
	if p_golden:
		it.scale = Vector3.ONE * (1.12 if p_cube else 1.3)
	return it


func _enter_tree() -> void:
	if Mobile.on: # gezeichnet wird gesammelt in ItemBatch
		layers = 0
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ItemBatch.moving[self] = true


func _exit_tree() -> void:
	if Mobile.on:
		if not ItemBatch.moving.erase(self): # lag eben noch still
			ItemBatch.dirty = true


func is_cube() -> bool:
	return cube


func rest_height() -> float:
	return 0.26 if is_cube() else 0.2


## Fall mit kleinem Abprall, bis das Teil liegt.
func fall(delta: float) -> void:
	vel.y -= 22.0 * delta
	position += vel * delta
	rotation += spin * delta
	if position.y <= rest_height():
		position.y = rest_height()
		if absf(vel.y) > 2.5:
			vel.y = -vel.y * 0.35
			vel.x *= 0.5
			vel.z *= 0.5
			spin *= 0.5
		else:
			state = State.GROUND
			if is_cube():
				rotation = Vector3(0, rotation.y, 0)


## Bogenflug zu einem Ziel, danach Rückruf und löschen.
func toss_to(target: Vector3, height: float, time: float, done: Callable) -> void:
	state = State.GONE
	var from := global_position
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		global_position = from.lerp(target, t) + Vector3.UP * sin(t * PI) * height
		rotation += Vector3(0.12, 0.09, 0.0), 0.0, 1.0, time)
	tw.tween_callback(done)
	tw.tween_callback(queue_free)
