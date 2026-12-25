extends Node
## Koop: geteilte Tastatur, einsteigende Controller, eigene Ladung je Spieler, Bildteilung.
## Mit --shots=<Ordner> (ohne --headless) entstehen dazu Bilder.
const A := 5 ## eigene Gerätenummern, damit echte Controller nicht dazwischenfunken
const B := 6
var fails := 0
var main: Node
var dir := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			dir = a.get_slice("=", 1)
	Game.save_path = ""
	var title: Control = load("res://scenes/title.tscn").instantiate()
	add_child(title)
	await _pause(0.6)
	title._mode.pressed.emit()
	_check("Modus auf dem Titelbildschirm umschalten", Game.coop and title._mode.text.contains("zweit"))
	await _shot("koop_titel")
	title.free()
	Game.save_path = Game.slot_path(1)
	Game.tutorial_step = 9
	Pad.active = false
	Pad.begin_coop()
	_check("Fahrzeug kostet für zwei", Game.vehicle_cost() == 500.0)
	Game.vehicle = 3
	main = load("res://scenes/main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await _wait(5)
	var p: Player = main.players[0]
	var q: Player = main.players[1]
	_check("Zwei Spieler", main.players.size() == 2 and Pad.shared_keyboard())
	var a := p.position
	var b := q.position
	_key(KEY_S, true)
	await _wait(30)
	_check("S bewegt nur Spieler 1", p.position.distance_to(a) > 1.0 and q.position.distance_to(b) < 0.3)
	_key(KEY_S, false)
	await _wait(30)
	a = p.position
	b = q.position
	_key(KEY_RIGHT, true)
	await _wait(30)
	_check("Pfeiltaste bewegt nur Spieler 2", q.position.distance_to(b) > 1.0 and p.position.distance_to(a) < 0.3)
	_key(KEY_RIGHT, false)
	Game.levels["turbo"] = 1
	Game.levels["pulse"] = 1
	await _tap_key(KEY_ENTER)
	_check("Enter: Turbo nur für Spieler 2", q.turbo_wait > 0.0 and p.turbo_wait == 0.0)
	await _tap_key(KEY_SPACE)
	_check("Leertaste: Turbo für Spieler 1", p.turbo_wait > 0.0)
	await _tap_key(KEY_CTRL, KEY_LOCATION_RIGHT)
	_check("Strg rechts: Puls nur für Spieler 2", q.pulse_wait > 0.0 and p.pulse_wait == 0.0)
	await _wait(100)

	# Presse und Verkauf je Spieler
	p.cargo.clear()
	q.cargo.clear()
	p.position = main.press.position + Vector3(0, 0, 3)
	q.position = main.shop.position + Vector3(0, 0, 2.6)
	for i in 8:
		p.add_item(_loose())
		q.add_item(_loose())
	await _wait(60)
	_check("Nur wer an der Presse steht, lädt ab", not p.has_kind(false) and q.has_kind(false))
	_check("Nur Spieler 2 steht am Verkauf", main.shop.holds(1) and not main.shop.holds(0))
	var m := Game.money
	q.add_item(_cube())
	await _wait(40)
	_check("Spieler 2 verkauft in die gemeinsame Kasse", Game.money > m)

	# Bildteilung
	p.position = Vector3(0, 0, 4)
	q.position = Vector3(3, 0, 4)
	await _wait(120)
	_check("Nah beieinander: ein Bild", not main.split._rect.visible)
	await _shot("koop_nah")
	p.position = Vector3(-15, 0, 8)
	q.position = Vector3(15, 0, -4)
	await _wait(120)
	_check("Weit auseinander: geteiltes Bild", main.split._rect.visible)
	var s: Vector2 = get_viewport().get_visible_rect().size
	var at: Vector2 = main.split.cam.unproject_position(p.position) / s
	var bt: Vector2 = main.split.cam2.unproject_position(q.position) / Vector2(main.split._view.size)
	print("  Bildpositionen ", at, " ", bt)
	_check("Beide sind auf ihrer Hälfte zu sehen", _inside(at) and _inside(bt) and _side(at) < 0.0 and _side(bt) > 0.0)
	await _shot("koop_weit")

	# Controller steigen ein
	await _tap(JOY_BUTTON_A, A)
	await _pause(0.3)
	_check("Erster Controller wird Spieler 2", Pad.seats == [-1, A] and Pad.keyboard_seat() == 0)
	_axis(JOY_AXIS_LEFT_X, 1.0, A)
	b = q.position
	a = p.position
	await _wait(30)
	_axis(JOY_AXIS_LEFT_X, 0.0, A)
	_check("Stick bewegt nur Spieler 2", q.position.distance_to(b) > 1.0 and p.position.distance_to(a) < 0.3)
	_button(JOY_BUTTON_X, true, A)
	_button(JOY_BUTTON_X, true, B)
	_button(JOY_BUTTON_X, false, A)
	_button(JOY_BUTTON_X, false, B)
	await _pause(0.3)
	_button(JOY_BUTTON_X, true, B)
	_button(JOY_BUTTON_X, true, A)
	_button(JOY_BUTTON_X, false, B)
	_button(JOY_BUTTON_X, false, A)
	await _pause(0.3)
	_check("Doppelt gemeldeter Controller steigt nicht ein", Pad.seats == [-1, A])
	await _tap(JOY_BUTTON_A, B)
	await _pause(0.3)
	_check("Zweiter Controller wird Spieler 1", Pad.seats == [B, A])
	p.turbo_wait = 0.0
	q.turbo_wait = 0.0
	_button(JOY_BUTTON_A, true, A)
	_button(JOY_BUTTON_A, true, B)
	await _wait(3)
	_button(JOY_BUTTON_A, false, A)
	_button(JOY_BUTTON_A, false, B)
	_check("Beide drücken gleichzeitig: beide haben Turbo", p.turbo_wait > 0.0 and q.turbo_wait > 0.0)
	Pad.swap_seats()
	_check("Geräte tauschen", Pad.seats == [A, B])
	Input.joy_connection_changed.emit(A, false)
	await _wait(3)
	_check("Getrennter Controller pausiert, Tastatur übernimmt Spieler 1", get_tree().paused and Pad.seats == [-1, B] and Pad.keyboard_seat() == 0)
	await _shot("koop_pause")
	await _tap_key(KEY_ESCAPE)
	_check("Weiter", not get_tree().paused)

	# Firmenverkauf lädt die Szene neu, der Modus bleibt
	Game.coop = false
	_check("Allein kostet das Fahrzeug normal", _cost_at(0) == 250.0)
	DirAccess.remove_absolute(Game.save_path)
	print("KOOP fehler=%d" % fails)
	get_tree().quit(fails)

func _cost_at(v: int) -> float:
	var old := Game.vehicle
	Game.vehicle = v
	var c := Game.vehicle_cost()
	Game.vehicle = old
	return c

func _loose() -> Item:
	var it := Item.create("can", 1.0)
	main.add_child(it)
	return it

func _cube() -> Item:
	var it := Item.create("can", 12.0, false, true)
	main.add_child(it)
	return it

func _inside(v: Vector2) -> bool:
	return v.x > 0.1 and v.x < 0.85 and v.y > 0.1 and v.y < 0.88

## Seite der Trennlinie: negativ = Spieler 1.
func _side(v: Vector2) -> float:
	var m: ShaderMaterial = main.split._mat
	return ((v - m.get_shader_parameter("center")) * m.get_shader_parameter("size")).dot(m.get_shader_parameter("normal"))

func _tap(b: JoyButton, dev: int) -> void:
	_button(b, true, dev)
	await _wait(3)
	_button(b, false, dev)
	await _wait(3)

func _button(b: JoyButton, down: bool, dev: int) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	e.device = dev
	Input.parse_input_event(e)

func _axis(axis: JoyAxis, v: float, dev: int) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = dev
	e.axis = axis
	e.axis_value = v
	Input.parse_input_event(e)

func _tap_key(k: Key, where := KEY_LOCATION_UNSPECIFIED) -> void:
	_key(k, true, where)
	await _wait(3)
	_key(k, false, where)
	await _wait(3)

func _key(k: Key, down: bool, where := KEY_LOCATION_UNSPECIFIED) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.location = where
	e.pressed = down
	Input.parse_input_event(e)

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

## Echte Zeit, denn das Einsteigen misst sie auch.
func _pause(secs: float) -> void:
	var end := Time.get_ticks_msec() + int(secs * 1000)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame

func _shot(n: String) -> void:
	if dir != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])

func _check(what: String, ok: bool) -> void:
	print(("ok      " if ok else "FEHLER  ") + what)
	fails += int(not ok)
