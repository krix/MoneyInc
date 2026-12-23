extends Node
## Titelbildschirm mit Controller und Maus: starten, zurück, anderer Slot, löschen. Hängt am Baum, überlebt Szenenwechsel.
const DEV := 5
var fails := 0
var dir := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			dir = a.get_slice("=", 1)
	Game.start_slot(1)
	Game.vehicle = 3
	Game.shares = 12
	Game.play_time = 5000.0
	Game.earn(123456)
	Game.leave_slot()
	_run.call_deferred()

func _run() -> void:
	var tree := get_tree()
	tree.current_scene = null # sonst räumt der Szenenwechsel diesen Test weg
	tree.change_scene_to_file("res://scenes/title.tscn")
	await _wait(40)
	var t := tree.current_scene as Title
	_check("Belegter und freie Slots", t._slots[0].text.contains("Magnetfahrzeug") and t._slots[1].text.contains("Neues Spiel") and not t._deletes[1].visible)
	await _shot("titel")
	await _tap(JOY_BUTTON_DPAD_DOWN)
	_check("Steuerkreuz wählt Slot 2", get_viewport().gui_get_focus_owner() == t._slots[1])
	await _tap(JOY_BUTTON_A)
	await _wait(60)
	_check("Slot 2 startet neu zu Fuß", tree.current_scene.name == "Main" and Game.vehicle == 0 and Game.shares == 0)
	Game.earn(77)
	await _tap(JOY_BUTTON_START)
	for i in 5:
		await _tap(JOY_BUTTON_DPAD_DOWN)
	await _shot("titel_pause")
	_check("Menüpunkt gefunden", (get_viewport().gui_get_focus_owner() as Button).text == "Zum Titelbildschirm")
	await _tap(JOY_BUTTON_A)
	await _wait(40)
	t = tree.current_scene as Title
	_check("Zurück im Titel, nicht pausiert", t != null and not tree.paused and t._slots[1].text.contains("77 €"))
	var m := InputEventMouseButton.new() # Slot 1 mit der Maus
	m.button_index = MOUSE_BUTTON_LEFT
	m.position = get_window().get_final_transform() * t._slots[0].get_global_rect().get_center()
	m.global_position = m.position
	m.pressed = true
	Input.parse_input_event(m)
	await _wait(3)
	var up: InputEventMouseButton = m.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await _wait(60)
	_check("Slot 1 ist unverändert", tree.current_scene.name == "Main" and Game.vehicle == 3 and Game.shares == 12 and Game.money >= 123456.0)
	Game.buy("capacity")
	await _wait(5)
	tree.current_scene.hud.toggle_menu()
	Game.leave_slot()
	tree.paused = false
	tree.change_scene_to_file("res://scenes/title.tscn")
	await _wait(40)
	t = tree.current_scene
	t._slots[1].grab_focus()
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	await _tap(JOY_BUTTON_A)
	_check("Erstes Löschen fragt nach", t._deletes[1].text == "Wirklich?" and not Game.slot_info(2).is_empty())
	await _tap(JOY_BUTTON_DPAD_LEFT)
	_check("Weggehen bricht ab", t._deletes[1].text == "Löschen")
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	await _tap(JOY_BUTTON_A)
	await _tap(JOY_BUTTON_A)
	_check("Zweites Löschen löscht nur Slot 2", Game.slot_info(2).is_empty() and not Game.slot_info(1).is_empty())
	for f in [Game.slot_path(1), Game.slot_path(2).replace(".json", "_geloescht.json")]:
		DirAccess.remove_absolute(f)
	print("TITEL fehler=%d" % fails)
	tree.quit(fails)

func _tap(b: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		e.device = DEV
		Input.parse_input_event(e)
		await _wait(3)

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(n: String) -> void:
	if dir != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])

func _check(what: String, ok: bool) -> void:
	print(("ok      " if ok else "FEHLER  ") + what)
	fails += int(not ok)
