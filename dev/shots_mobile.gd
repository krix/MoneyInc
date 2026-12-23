extends Node
## Bilder und Kennzahlen der Handyfassung: --mobile --test --shots=<Ordner>
var dir := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			dir = a.get_slice("=", 1)
	_run.call_deferred()

func _run() -> void:
	var tree := get_tree()
	tree.current_scene = null
	Game.start_slot(1)
	Game.vehicle = 3
	Game.shares = 30
	Game.tutorial_step = 9
	Game.earn(5e8)
	for id in Game.ORDER:
		Game.levels[id] = mini(6, Game.UPGRADES[id]["max"])
	Game.zones_open[1] = true
	Game.zones_open[2] = true
	Game.leave_slot()
	tree.change_scene_to_file("res://scenes/title.tscn")
	for shape: Array in [["hoch", Vector2i(412, 892)], ["quer", Vector2i(892, 412)]]:
		get_window().size = shape[1]
		await _secs(0.8)
		if tree.current_scene is not Title:
			tree.change_scene_to_file("res://scenes/title.tscn")
			await _secs(0.8)
		await _shot(shape[0] + "_titel")
		tree.current_scene._start(1)
		await _secs(2.5)
		var m := tree.current_scene
		_touch(0, Vector2(200, 250), true)
		var d := InputEventScreenDrag.new()
		d.index = 0
		d.position = Vector2(240, 230)
		Input.parse_input_event(d)
		await _secs(1.2)
		var by := {}
		for n in m.find_children("*", "GeometryInstance3D", true, false):
			if n.is_visible_in_tree() and n.layers != 0 and (n is MeshInstance3D or n is MultiMeshInstance3D):
				var me: Mesh = n.mesh if n is MeshInstance3D else n.multimesh.mesh
				var k: int = 1 if n is MeshInstance3D else (n.multimesh.visible_instance_count if n.multimesh.visible_instance_count >= 0 else n.multimesh.instance_count)
				var tri := 0
				for q in me.get_surface_count():
					var ar := me.surface_get_arrays(q)
					tri += (ar[Mesh.ARRAY_INDEX].size() if ar[Mesh.ARRAY_INDEX] else ar[Mesh.ARRAY_VERTEX].size()) / 3
				var o: String = "%s/%s/%d" % [n.get_parent().get_script().get_global_name() if n.get_parent().get_script() else str(n.get_parent().name).rstrip("0123456789"), "MM" if n is MultiMeshInstance3D else "M", tri]
				by[o] = by.get(o, 0) + tri * k
		var ks := by.keys()
		ks.sort_custom(func(a, b): return by[a] > by[b])
		for k in ks.slice(0, 22):
			print("  TRI ", k, " = ", by[k])
		print(shape[0], " faehrt ", m.player.velocity.length() > 2.0, "  Aufrufe ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), "  Dreiecke ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), "  VRAM MB ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, "  fps ", Engine.get_frames_per_second())
		await _shot(shape[0] + "_spiel")
		_touch(0, Vector2(240, 230), false)
		m.hud._toggle_panel()
		await _secs(0.4)
		await _shot(shape[0] + "_upgrades")
		m.hud._toggle_panel()
		m.office.open()
		await _secs(0.4)
		await _shot(shape[0] + "_buero")
		m.office.close()
		m.hud.toggle_menu()
		await _secs(0.3)
		await _shot(shape[0] + "_pause")
		m.hud.toggle_menu()
	DirAccess.remove_absolute(Game.slot_path(1))
	tree.quit()

func _touch(i: int, p: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = i
	t.position = p
	t.pressed = down
	Input.parse_input_event(t)

func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/h_%s.png" % [dir, n])
