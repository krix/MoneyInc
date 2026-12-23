class_name ItemBatch
extends Node3D
## Handyversion: zeichnet alle Schrottteile gesammelt, ein Aufruf je Modell statt einer je Teil.
## Ruhende Teile werden nur bei Änderungen neu eingetragen, bewegte in jedem Bild.

const FAR := 28.0 ## weiter weg ist auf dem Handy nichts im Bild

static var moving := {}   ## Item -> true
static var dirty := true  ## ein ruhendes Teil wurde bewegt oder entfernt
var main: Node
var _still := {}          ## Modell -> MultiMesh
var _moves := {}


func _exit_tree() -> void:
	moving.clear()
	dirty = true


func rest(list: Array[Item]) -> void:
	for it in list:
		moving.erase(it)
	_fill(_still, list)


func _process(_delta: float) -> void:
	_fill(_moves, moving.keys())


func _fill(batches: Dictionary, list: Array) -> void:
	var at: Vector3 = main.player.position
	var lists := {}
	for it: Item in list:
		var t: Transform3D
		if it.state == Item.State.CARRIED:
			if not it.is_visible_in_tree():
				continue
			t = it.global_transform
		else: # liegt direkt im Hof
			t = it.transform
		if absf(t.origin.x - at.x) > FAR or absf(t.origin.z - at.z) > FAR:
			continue
		if lists.has(it.batch):
			lists[it.batch].append(t)
		else:
			lists[it.batch] = [t]
			if not batches.has(it.batch):
				batches[it.batch] = _make([it.mesh, it.golden])
	for key: int in batches:
		if not lists.has(key):
			(batches[key] as MultiMesh).visible_instance_count = 0
	for key: int in lists:
		var found: Array = lists[key]
		var mm: MultiMesh = batches[key]
		if mm.instance_count < found.size():
			mm.instance_count = found.size() + 32
		mm.visible_instance_count = found.size()
		for i in found.size():
			mm.set_instance_transform(i, found[i])


func _make(key: Array) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = key[0]
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if (key[0] as Mesh).get_aabb().size.y < 0.6: # kleine Teile werfen nur in der hohen Stufe Schatten
		mi.add_to_group("mi_klein")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Mobile.high else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-200, -5, -100), Vector3(400, 60, 200))
	if key[1]:
		mi.material_override = Shapes.gold_material()
	add_child(mi)
	return mm
