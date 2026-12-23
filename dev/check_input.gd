extends Node
## Prüft echte Eingaben: Tasten, Maus, Upgrade-Knopf, Pause.

var fails := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.vehicle = 3
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await _wait(5)
	var p: Player = main.player
	var a := p.position
	_key(KEY_S, true)
	await _wait(40)
	_key(KEY_S, false)
	await _wait(30)
	_check("Taste S fährt zur Kamera", p.position.x > a.x + 1 and p.position.z > a.z + 1)
	a = p.position
	var spot := Vector2(500, 450)
	_mouse(spot, true)
	await _wait(40)
	_check("Maus halten fährt", p.position.distance_to(a) > 1)
	_mouse(spot, false)
	await _wait(40)
	a = p.position
	await _wait(20)
	_check("Loslassen hält an", p.position.distance_to(a) < 0.1)
	Game.earn(1000)
	_key(KEY_1, true)
	_key(KEY_1, false)
	await _wait(3)
	_check("Taste 1 kauft", Game.levels["range"] == 1)
	var b: Button = main.hud._buttons["capacity"]["b"]
	var mid := b.get_global_rect().get_center()
	_mouse(mid, true)
	await _wait(3)
	_mouse(mid, false)
	await _wait(3)
	_check("Klick auf Knopf kauft", Game.levels["capacity"] == 1)
	_check("Klick auf Knopf fährt nicht", p.velocity.length() < 0.1)
	Game.levels["turbo"] = 1
	Game.levels["pulse"] = 1
	_key(KEY_SPACE, true)
	_key(KEY_SPACE, false)
	await _wait(10)
	_check("Leertaste gibt Turbo", main.turbo_wait > 0.0 and p.velocity.length() > 8.0)
	_key(KEY_E, true)
	_key(KEY_E, false)
	await _wait(3)
	_check("E löst Magnetpuls aus", main.pulse_wait > 0.0)
	Game.shares = 5
	await _wait(3)
	_key(KEY_F, true)
	_key(KEY_F, false)
	await _wait(3)
	_check("F öffnet das Büro und pausiert", main.office.visible and get_tree().paused)
	var pb: Button = main.office._rows["capital"]["b"]
	var pm := pb.get_global_rect().get_center()
	_mouse(pm, true)
	await _wait(3)
	_mouse(pm, false)
	await _wait(3)
	_check("Klick kauft Fähigkeit", Game.perk("capital") == 1 and Game.shares_free() == 3)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _wait(3)
	_check("Esc schließt das Büro", not main.office.visible and not get_tree().paused)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _wait(3)
	_check("Esc pausiert", get_tree().paused)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _wait(3)
	_check("Esc setzt fort", not get_tree().paused)
	DirAccess.remove_absolute(Game.save_path)
	print("INPUT fehler=%d" % fails)
	get_tree().quit(fails)

func _check(what: String, ok: bool) -> void:
	print(("ok      " if ok else "FEHLER  ") + what)
	fails += int(not ok)

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)

func _mouse(pos: Vector2, down: bool) -> void:
	var at := get_window().get_final_transform() * pos
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	Input.parse_input_event(m)
	var e := InputEventMouseButton.new()
	e.position = at
	e.global_position = at
	e.button_index = MOUSE_BUTTON_LEFT
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.pressed = down
	Input.parse_input_event(e)
