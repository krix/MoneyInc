extends Node3D
## Nahaufnahmen aller Modelle. Aufruf mit --shots=ORDNER

func _ready() -> void:
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			dir = a.get_slice("=", 1)
	var yard := Yard.new()
	add_child(yard)
	var cam := Camera3D.new()
	cam.fov = 30
	add_child(cam)
	Shapes.model(self, "truck", Vector3(-4, 0, 2), Vector3(0, 150, 0))
	Shapes.model(self, "press", Vector3(4, 0, 2))
	Shapes.model(self, "shop", Vector3(12, 0, 2), Vector3(0, 20, 0))
	var x := -14.0
	for kind: String in Shapes.ITEM_MODELS:
		for id: String in Shapes.ITEM_MODELS[kind] + ["cube_" + kind]:
			Shapes.model(self, id, Vector3(x, 0.35, 8), Vector3(20, 30, 0))
			x += 0.8
	Shapes.model(self, "washer", Vector3(-13, 0, 2))
	Shapes.model(self, "car", Vector3(-10, 0, 2), Vector3(0, 30, 0))
	Shapes.model(self, "turbine", Vector3(-10, 0, -3), Vector3(0, 30, 0))
	Shapes.model(self, "drone", Vector3(-13, 1.5, -1), Vector3(0, 160, 0))
	var views := {"truck": [Vector3(-4, 0.8, 2), 7.0], "press": [Vector3(4, 2.4, 2), 14.0], "shop": [Vector3(12, 1.8, 2), 12.0], "items": [Vector3(-7.6, 0.3, 8), 15.0], "wrecks": [Vector3(-11, 1, 0), 15.0]}
	for v: String in views:
		cam.position = views[v][0] + Vector3(0.0 if v == "items" else 0.6, 0.65, 0.7).normalized() * views[v][1]
		cam.look_at(views[v][0])
		for i in 25:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/m_%s.png" % [dir, v])
	get_tree().quit()
