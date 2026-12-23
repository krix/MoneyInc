class_name ItemBatch
extends Node3D
## Handyversion: zeichnet alle Schrottteile gesammelt, ein Aufruf je Modell statt einer je Teil.
## Vorn stehen die ruhenden Teile, die nur bei Änderungen neu eingetragen werden, dahinter in jedem Bild die bewegten.

const FAR := 28.0 ## weiter weg ist auf dem Handy nichts im Bild

static var moving := {}   ## Item -> true
static var dirty := true  ## ein ruhendes Teil wurde bewegt oder entfernt
var main: Node
var _all := {}            ## Modell -> MultiMesh
var _count := {}          ## Modell -> Zahl der ruhenden Teile


func _exit_tree() -> void:
	moving.clear()
	dirty = true


func rest(list: Array[Item]) -> void:
	for it in list:
		moving.erase(it)
	_count.clear()
	_fill(list, true)


func _process(_delta: float) -> void:
	_fill(moving.keys(), false)


func _fill(list: Array, still: bool) -> void:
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
			if not _all.has(it.batch):
				_all[it.batch] = _make([it.mesh, it.golden])
	for key: int in _all:
		var found: Array = lists.get(key, [])
		var mm: MultiMesh = _all[key]
		var first: int = 0 if still else _count.get(key, 0)
		var total := first + found.size()
		if mm.instance_count < total: # Vergrößern leert den Speicher, die ruhenden Teile müssen wieder hinein
			var old: Array[Transform3D] = []
			for i in first:
				old.append(mm.get_instance_transform(i))
			mm.instance_count = total + 32
			for i in first:
				mm.set_instance_transform(i, old[i])
		if mm.visible_instance_count != total:
			mm.visible_instance_count = total
		for i in found.size():
			mm.set_instance_transform(first + i, found[i])
		if still:
			_count[key] = total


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
