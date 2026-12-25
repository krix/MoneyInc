extends Node
## Spielt mit einem simulierten Controller: Fahren, Fähigkeiten, Upgrades, Büro, Pause.
const DEV := 5 ## eigene Nummer, damit ein echter Controller nicht dazwischenfunkt
var fails := 0
var main: Node
var dir := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			dir = a.get_slice("=", 1)
	Game.vehicle = 3
	Game.shares = 12
	Game.tutorial_step = 9
	main = load("res://scenes/main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await _wait(5)
	var p: Player = main.player
	_check("Vor der ersten Eingabe kein Rahmen", not main.hud._cursor.visible)
	var a := p.position
	_axis(JOY_AXIS_LEFT_X, 0.1)
	await _wait(20)
	_check("Totzone hält still", p.position.distance_to(a) < 0.05)
	_axis(JOY_AXIS_LEFT_X, 0.55)
	await _wait(40)
	_nudge(80)
	await _wait(2)
	_check("Mausrempler beim Fahren stört nicht", Pad.active)
	var slow := p.velocity.length()
	_check("Stick rechts fährt nach rechts", p.position.x > a.x and p.position.z < a.z)
	_axis(JOY_AXIS_LEFT_X, 1.0)
	await _wait(40)
	_check("Stick ist stufenlos", slow > 0.5 and p.velocity.length() > slow * 1.4)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_check("Hinweise zeigen Controller-Knöpfe", main.hud._company.text.contains("(Y)"))
	Game.earn(240)
	await _wait(5)
	await _tap(JOY_BUTTON_X)
	_check("X kauft gewähltes Upgrade", Game.lv("range") == 1)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_X)
	_check("Steuerkreuz wechselt Upgrade", Game.lv("capacity") == 1)
	await _tap(JOY_BUTTON_DPAD_UP)
	_check("Steuerkreuz zurück", main.hud._selected == "range")
	Game.earn(1e5)
	Game.levels["range"] = 0
	_button(JOY_BUTTON_X, true)
	await _wait(120)
	_button(JOY_BUTTON_X, false)
	await _wait(3)
	_check("X halten kauft weiter", Game.lv("range") >= 5)
	Game.earn(1e9)
	var before := Game.lv("range")
	_button(JOY_BUTTON_X, true, DEV)
	_button(JOY_BUTTON_X, true, DEV + 1)
	await _wait(2)
	_button(JOY_BUTTON_X, false, DEV)
	_button(JOY_BUTTON_X, false, DEV + 1)
	await _wait(2)
	_check("Doppelt gemeldeter Knopf zählt einmal", Game.lv("range") == before + 1)
	Game.levels["turbo"] = 1
	Game.levels["pulse"] = 1
	_axis(JOY_AXIS_LEFT_Y, 1.0)
	await _wait(5)
	await _tap(JOY_BUTTON_A)
	await _wait(6)
	_check("A gibt Turbo", main.turbo_wait > 0.0 and p.velocity.length() > 8.0)
	print("  Ladung vor dem Puls %d/%d" % [p.cargo.size() + p.incoming, Game.capacity()])
	await _tap(JOY_BUTTON_B)
	_check("B löst Magnetpuls aus", main.pulse_wait > 0.0)
	await _wait(5)
	_check("Vibration kommt an", Pad.rumbles > 0)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _wait(30)
	await _shot("pad_spiel")
	await _tap(JOY_BUTTON_Y)
	_check("Y öffnet das Büro", main.office.visible and get_tree().paused)
	await _tap(JOY_BUTTON_A)
	print("  Fokus ", get_viewport().gui_get_focus_owner(), " Anteile ", Game.shares_free())
	_check("A kauft Fähigkeit", Game.perk("fleet") == 1)
	await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_A)
	_check("Steuerkreuz im Büro", Game.perk("capital") == 1)
	await _shot("pad_buero")
	for i in 14:
		await _tap(JOY_BUTTON_DPAD_DOWN)
	_check("Fokus bleibt im Büro", get_viewport().gui_get_focus_owner() != null)
	Game.earn(1e7)
	main.office._refresh()
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	for i in 14:
		if get_viewport().gui_get_focus_owner() == main.office._sell:
			break
		await _tap(JOY_BUTTON_DPAD_UP)
	print("  Fokus ", get_viewport().gui_get_focus_owner().text)
	_check("Verkaufsknopf erreichbar", get_viewport().gui_get_focus_owner() == main.office._sell)
	await _tap(JOY_BUTTON_B)
	_check("B schließt das Büro ohne Puls", not main.office.visible and not get_tree().paused)
	await _tap(JOY_BUTTON_START)
	_check("Start pausiert", get_tree().paused)
	await _shot("pad_pause")
	for i in 2:
		await _tap(JOY_BUTTON_DPAD_DOWN)
	await _tap(JOY_BUTTON_A)
	_check("Vibration im Menü abschaltbar", not Pad.rumble)
	await _tap(JOY_BUTTON_START)
	_check("Start setzt fort", not get_tree().paused)
	main.hud._ending.visible = true
	await _tap(JOY_BUTTON_A)
	_check("A schließt das Ende", not main.hud._ending.visible)
	Input.joy_connection_changed.emit(DEV, false)
	await _wait(3)
	_check("Getrennter Controller pausiert", get_tree().paused and not Pad.active)
	var k := InputEventKey.new()
	k.keycode = KEY_ESCAPE
	k.physical_keycode = KEY_ESCAPE
	k.pressed = true
	Input.parse_input_event(k)
	await _wait(3)
	_check("Tastatur übernimmt wieder", not get_tree().paused and main.hud._company.text.contains("(F)") and not main.hud._cursor.visible)
	DirAccess.remove_absolute(Game.save_path)
	print("PAD fehler=%d" % fails)
	get_tree().quit(fails)

func _nudge(px: float) -> void:
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(px, 0)
	m.position = Vector2(300, 300)
	Input.parse_input_event(m)

func _tap(b: JoyButton) -> void:
	_button(b, true)
	await _wait(3)
	_button(b, false)
	await _wait(3)

func _button(b: JoyButton, down: bool, dev := DEV) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	e.pressure = float(down)
	e.device = dev
	Input.parse_input_event(e)

func _axis(axis: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = DEV
	e.axis = axis
	e.axis_value = v
	Input.parse_input_event(e)

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(n: String) -> void:
	if dir != "":
		await _wait(10)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])

func _check(what: String, ok: bool) -> void:
	print(("ok      " if ok else "FEHLER  ") + what)
	fails += int(not ok)
