extends Node
## Gold-Würfel, Zaun, Position zurücksetzen, freier Platz um die Presse.
var fails := 0
var main: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.vehicle = 3
	main = load("res://scenes/main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await _secs(0.2)
	var p: Player = main.player
	# Nachschub hält Abstand, in jeder Magnetstufe
	var bad := 0
	for lv in [0, 10, Game.UPGRADES["range"]["max"]]:
		Game.levels["range"] = lv
		var near := 0
		var pulse := 0
		for i in 600:
			var s: Vector3 = main._free_spot(0)
			if main._near_press(s):
				bad += 1
			var d: float = main._flat_dist(s, main.press.position)
			near += int(d < Game.magnet_range() + 3.6)
			pulse += int(d < Game.magnet_range() * 3.0)
		print("  Magnet Stufe %d: Reichweite %.1f m, am Kreisrand der Presse erreichbar %d %%, Puls aus der Mitte %d %%" % [lv, Game.magnet_range(), near / 6, pulse / 6])
	_check("Kein Nachschub an der Presse", bad == 0)
	Game.levels["range"] = 0
	p.position = main.press.position + Vector3(0, 0, 3)
	bad = 0
	for i in 200:
		bad += int(main._near_press(main._near_player()))
	_check("Auch Ereignisse halten Abstand", bad == 0)
	Game.levels["pulse"] = 1
	await _secs(0.1)
	main.use_pulse()
	_check("Puls zündet nicht in der Presse", main.pulse_wait == 0.0)
	p.position = Vector3(8, 0, 6)
	await _secs(0.1)
	main.use_pulse()
	_check("Puls zündet daneben", main.pulse_wait > 0.0)
	# durch den Zaun geschoben
	for out: Vector3 in [Vector3(0, 0, -16), Vector3(-21, 0, 9), Vector3(5, 0, 15.5), Vector3(22, 0, 16)]:
		p.position = out
		await _secs(0.1)
		_check("zurück von %s" % out, p._allowed(p.position))
	var w: Wreck = main.wrecks[0]
	w.position = Vector3(5, 0, 12.0)
	p.position = Vector3(5, 0, 13.6)
	p.bot_target = Vector3(5, 0, 5)
	var stuck := false
	for i in 60:
		await get_tree().process_frame
		stuck = stuck or not p._allowed(p.position)
	_check("Wrack drückt nicht durch den Zaun", not stuck)
	p.bot_target = p.position
	p.position = Vector3(-18, 0, 13)
	main.hud.toggle_menu()
	for b: Button in main.hud._menu.find_children("*", "Button", true, false):
		if b.text == "Position zurücksetzen":
			b.pressed.emit()
	_check("Menü setzt zurück und schließt sich", p.position.distance_to(Vector3(0, 0, 3)) < 0.1 and not get_tree().paused)
	# ein Goldfund wird ein Gold-Würfel
	p.position = Vector3(10, 0, 8)
	main.items.map(func(i: Item) -> void: i.queue_free())
	main.items.clear()
	main.press.insert("can", 15.0, true)
	for i in 3:
		main.press.insert("can", 1.0)
	await _secs(2.5)
	var cubes: Array = main.items.filter(func(i: Item) -> bool: return i.cube)
	_check("genau ein Gold-Würfel", cubes.size() == 1 and cubes[0].golden and cubes[0].value == 15.0 * Game.cube_bonus())
	_check("normales Blech wartet weiter", main.press.stock["can"].size() == 3 and main.press.gold.is_empty())
	var before := Game.money
	if cubes.size() == 1:
		main.items.erase(cubes[0])
		p.add_item(cubes[0])
	p.position = main.shop.position + Vector3(0, 0, 2.6)
	await _secs(0.7)
	var seen := false
	for l in main.get_children():
		seen = seen or l is Label3D and l.text.begins_with("Gold-Würfel +")
	_check("Verkauf zeigt das Gold an und zahlt", seen and Game.money > before)
	print("HOF fehler=%d" % fails)
	get_tree().quit()

func _check(what: String, ok: bool) -> void:
	print("HOF ", "ok " if ok else "FEHLER ", what)
	fails += int(not ok)

func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout
