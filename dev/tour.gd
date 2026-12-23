extends Node
## Fotografiert die Stationen des Spätspiels: --shots=<Ordner>
var main: Node3D
var dir := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			dir = a.get_slice("=", 1)
	Game.reset_values()
	Game.vehicle = 3
	Game.tutorial_step = 9
	Game.shares = 320
	Game.stats["sales"] = 4
	Game.rocket_parts = 3
	for i in 5:
		Game.zones_open[i] = i < 4
	Game.run_earned = 9e10
	Game.money = 4e10
	for id in ["range", "capacity", "speed", "ram"]:
		Game.levels[id] = 10
	Game.levels["belt"] = 1
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _shot("tour_1_hafen", Vector3(66, 0, 3), 3.0)
	await _shot("tour_2_rakete", Vector3(76, 0, 0), 2.0)
	main.office.open()
	Game.buy_perk("keys")
	main.office._refresh()
	await _shot("tour_3_buero", Vector3.INF, 0.5)
	main.office.close()
	await _shot("tour_4_labortor", Vector3(-48, 0, 2), 2.5)
	Game.money = 1e13
	for k in 400:
		Game.pay_zone(4, 0.05)
	await _shot("tour_5_labor", Vector3(-66, 0, 3), 3.5)
	Game.rocket_parts = 5
	main.rocket._show_parts()
	main.rocket._start()
	await _shot("tour_6_start", Vector3(76, 0, 1), 3.6)
	await _shot("tour_7_ende", Vector3.INF, 6.0)
	get_tree().quit()

func _shot(n: String, pos: Vector3, secs: float) -> void:
	if pos.is_finite():
		main.player.position = pos
	await get_tree().create_timer(secs, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir + "/" + n + ".png")
	print("FOTO ", n)
