extends Node
## Fingersteuerung der Handyfassung: --mobile --test
var errors := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _ok(good: bool, what: String) -> void:
	print("ok     " if good else "FEHLER ", what)
	errors += int(not good)

func _run() -> void:
	get_tree().current_scene = null
	Mobile.setup(get_window())
	get_window().size = Vector2i(560, 1210)
	Game.start_slot(1)
	Game.vehicle = 3
	Game.tutorial_step = 9
	Game.levels["turbo"] = 1
	Game.levels["pulse"] = 1
	Game.earn(1e6)
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	await _secs(1.0)
	var m := get_tree().current_scene
	var h: HudMobile = m.hud
	_finger(0, Vector2(280, 700), true)
	_drag(0, Vector2(340, 700))
	await _secs(0.5)
	_ok(m.player.velocity.length() > 1.0, "Daumen fährt")
	var turbo := h._round_turbo.get_global_rect().get_center()
	_finger(1, turbo, true)
	await _secs(0.1)
	_ok(m.turbo_wait > 0.0, "Turbo mit zweitem Finger")
	_finger(1, turbo, false)
	await _secs(0.1)
	_ok(h._finger == 0 and m.player.touch_dir.length() > 0.5, "erster Finger lenkt weiter")
	_finger(1, h._open.get_global_rect().get_center(), true)
	await _secs(0.1)
	_finger(1, h._open.get_global_rect().get_center(), false)
	await _secs(0.3)
	_ok(h._panel.visible, "Upgrades öffnen mit zweitem Finger")
	_finger(0, Vector2(340, 700), false)
	await _secs(0.4)
	_ok(m.player.touch_dir == Vector2.ZERO, "Loslassen hält an")
	var lv := Game.lv("range")
	var at: Vector2 = h._buttons["range"]["b"].get_global_rect().get_center()
	_finger(0, at, true)
	await _secs(0.08)
	_finger(0, at, false)
	await _secs(0.2)
	_ok(Game.lv("range") == lv + 1, "Tippen kauft genau eine Stufe, gekauft: %d" % (Game.lv("range") - lv))
	_ok(m.player.touch_dir == Vector2.ZERO and not m.player.mouse_drive, "Tippen auf Knöpfe lenkt nicht")
	at = h._pause.get_global_rect().get_center()
	_finger(0, at, true)
	await _secs(0.08)
	_finger(0, at, false)
	await _secs(0.2)
	_ok(get_tree().paused, "Pause")
	h.toggle_menu()
	print("fehler=", errors)
	DirAccess.remove_absolute(Game.slot_path(1))
	get_tree().quit(errors)

func _finger(i: int, p: Vector2, down: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = i
	t.position = get_viewport().get_screen_transform() * p
	t.pressed = down
	Input.parse_input_event(t)

func _drag(i: int, p: Vector2) -> void:
	var d := InputEventScreenDrag.new()
	d.index = i
	d.position = get_viewport().get_screen_transform() * p
	Input.parse_input_event(d)

func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout
