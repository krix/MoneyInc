extends Node
## Klickt den Firmenverkauf im Büro durch und prüft den Neustart.
static var phase := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if phase == 0:
		Game.reset_values()
		Game.tutorial_step = 6
		Game.vehicle = 3 # muss beim Verkauf weg sein
		Game.earn(1e9)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await _wait(5)
	if phase == 0:
		phase = 1
		main.office.open()
		await _wait(3)
		await _click(main.office._sell)
		print("SALE ", "ok" if Game.shares == 0 and main.office._armed else "FEHLER", " erster Klick fragt nur nach")
		await _click(main.office._sell)
		return
	var ok: bool = main.office.visible and get_tree().paused and Game.shares == 23 and Game.money == 0.0 and Game.vehicle == 0 and main.garage.visible
	print("SALE ", "ok" if ok else "FEHLER", " Neustart mit offenem Büro, Anteile ", Game.shares)
	await _click(main.office._rows["keys"]["b"])
	await _click(main.office._rows["crew"]["b"])
	await _click(main.office._rows["chain"]["b"])
	main.office.close()
	await _wait(10)
	ok = Game.zones_open[1] and main.belt != null and main.drones.size() == 2 and not get_tree().paused
	print("SALE ", "ok" if ok else "FEHLER", " Startvorteile wirken sofort ", Game.perks, " Band ", main.belt != null, " Drohnen ", main.drones.size())
	await _wait(60) # Wracks müssen erst landen
	for w: Wreck in main.wrecks:
		w.hp = 0.1
	var before: int = main.wrecks_smashed
	main._chain(main.wrecks[0].position)
	await _wait(3)
	print("SALE ", "ok" if main.wrecks_smashed > before else "FEHLER", " Kettenreaktion")
	main.forced_event = "vault"
	main.event_left = 0.0
	main._event_wait = 0.0
	await _wait(3)
	var m := Game.money
	var v: Wreck = main._vault
	if v and v.hit(1e12):
		main._smash(v)
	await _wait(30)
	print("SALE ", "ok" if Game.money > m and Game.stats["vaults"] == 1 and main._vault == null else "FEHLER", " Tresor")
	get_tree().quit()

func _click(b: Button) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = get_viewport().get_screen_transform() * b.get_global_rect().get_center()
		e.global_position = e.position
		Input.parse_input_event(e)
		await _wait(3)

func _wait(n: int) -> void:
	for i in n:
		if not is_inside_tree():
			return # Szene wurde neu geladen
		await get_tree().process_frame
