extends Node
## Erzeugt die Bilder für Steam (ohne Oberfläche): --shots=<Ordner>
var main: Node3D
var dir := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			dir = a.get_slice("=", 1)
	seed(7)
	Game.reset_values()
	Game.vehicle = 3
	Game.tutorial_step = 9
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.hud.visible = false
	await get_tree().create_timer(2.0).timeout
	main.process_mode = Node.PROCESS_MODE_DISABLED
	var p: Player = main.player
	p._ring.visible = false
	for l in main.find_children("*", "Label3D", true, false):
		l.visible = false
	p.position = Vector3(0, 0, 4)
	p.rotation.y = PI + 0.95
	for w: Wreck in main.wrecks: # Wracks aus dem Bild, eines als Deko dahinter
		w.position = Vector3(-60, 0, 60)
	main.wrecks[0].position = Vector3(-4.6, 0, 1.2)
	main.wrecks[0].rotation.y = 0.5
	for it: Item in main.items:
		if Vector2(it.position.x, it.position.z - 4).length() < 3.4 or it.position.y > 1.5:
			it.visible = false
	var kinds := ["can", "gear", "coil", "battery", "motor", "chip", "titan"]
	for i in 54: # Ladung
		var it := Item.create(kinds[randi() % 7], 1.0, randf() < 0.12)
		p._bed.add_child(it)
		it.position = Vector3((i % 3 - 1) * 0.42 + randf_range(-0.08, 0.08), i / 9 * 0.33, (i / 3 % 3 - 1) * 0.42 + randf_range(-0.08, 0.08))
		it.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	var mag := p.magnet_pos()
	var ahead := -p.global_basis.z
	var side := p.global_basis.x
	for i in 46: # Schrott fliegt in einer Spirale zum Magneten
		var t := pow(randf(), 0.7)
		var a := t * 7.0 + randf() * 0.9 + (PI if i % 2 else 0.0)
		var r := 0.2 + t * 1.25
		var it := Item.create(kinds[randi() % 7], 1.0, randf() < 0.22)
		main.add_child(it)
		it.position = mag + ahead * (1.0 + t * 4.6) + side * cos(a) * r + Vector3.UP * (sin(a) * r * 0.9 + t * 1.5 + 0.15)
		it.position.y = maxf(it.position.y, 0.25)
		it.scale = Vector3.ONE * 0.72
		it.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	for c: Array in [["can", 3.2, 1.2, 0.0], ["coil", 3.75, 1.1, 0.0], ["motor", 3.5, 1.15, 0.52], ["titan", 4.3, 1.5, 0.0], ["chip", 4.0, 2.0, 0.0]]:
		var q := Item.create(c[0], 1.0, false, true)
		main.add_child(q)
		q.position = Vector3(c[1], 0.26 + c[3], c[2])
		q.rotation.y = randf()
	await _render("hero", Vector2i(3840, 1240), Vector3(3.2, 3.6, 18.0), Vector3(0.4, 2.1, 0.0), 21.0)
	await _render("titel", Vector2i(2560, 1440), Vector3(-0.6, 4.0, 17.5), Vector3(-2.6, 2.7, 0.0), 31.0)
	await _render("cover", Vector2i(1200, 1800), Vector3(2.3, 3.4, 14.6), Vector3(0.2, 3.5, 2.0), 38.0)
	await _render("breit", Vector2i(1840, 860), Vector3(3.6, 3.2, 15.0), Vector3(1.0, 2.5, 2.0), 27.0)
	# Icon: nur das Fahrzeug, durchsichtiger Hintergrund
	for n in main.get_children():
		if n is Node3D and n != p and not n is Light3D and not n is Camera3D:
			if n is Yard:
				for c in n.get_children():
					if c is Node3D and not c is DirectionalLight3D:
						c.visible = false
			else:
				n.visible = false
	for it: Node3D in p._bed.get_children(): # flacherer Stapel
		it.visible = it.position.y < 0.8
	p.rotation.y = PI + 0.55
	await _render("icon_roh", Vector2i(1024, 1024), p.position + Vector3(-1.5, 3.4, 8.2), p.position + Vector3(0.25, 1.0, 0.2), 25.0, true)
	get_tree().quit()

func _render(n: String, size: Vector2i, from: Vector3, to: Vector3, fov: float, clear := false) -> void:
	var v := SubViewport.new()
	v.size = size
	v.msaa_3d = Viewport.MSAA_4X
	v.transparent_bg = clear
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	var c := Camera3D.new()
	c.fov = fov
	c.far = 300
	v.add_child(c)
	c.global_position = from
	c.look_at(to)
	c.make_current()
	for i in 12:
		await RenderingServer.frame_post_draw
	v.get_texture().get_image().save_png("%s/%s.png" % [dir, n])
	print("BILD ", n)
	v.queue_free()
