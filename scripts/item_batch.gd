class_name ItemBatch
extends Node3D
## Handyversion: zeichnet alle Schrottteile gesammelt, ein Aufruf je Modell statt einer je Teil.

const FAR := 34.0 ## weiter weg ist auf dem Handy nichts im Bild

static var live := {}   ## Item -> true
var main: Node
var _batches := {}


func _process(_delta: float) -> void:
	var lists := {}
	var at: Vector3 = main.player.position
	for it: Item in live:
		if not it.is_visible_in_tree():
			continue
		var t := it.global_transform
		if absf(t.origin.x - at.x) > FAR or absf(t.origin.z - at.z) > FAR:
			continue
		var key: Array = [it.mesh, it.golden]
		if not lists.has(key):
			lists[key] = []
		lists[key].append(t)
	for key: Array in _batches:
		if not lists.has(key):
			(_batches[key] as MultiMesh).visible_instance_count = 0
	for key: Array in lists:
		var list: Array = lists[key]
		if not _batches.has(key):
			_batches[key] = _make(key)
		var mm: MultiMesh = _batches[key]
		if mm.instance_count < list.size():
			mm.instance_count = list.size() + 32
		mm.visible_instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])


func _make(key: Array) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = key[0]
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if (key[0] as Mesh).get_aabb().size.y < 0.6 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.custom_aabb = AABB(Vector3(-200, -5, -100), Vector3(400, 60, 200))
	if key[1]:
		mi.material_override = Shapes.gold_material()
	add_child(mi)
	return mm
