extends Node
## Spielt eine Szene für das Gameplay-Video, gesteuert vom Testfahrer.
## Aufruf: godot --path . --write-movie X.avi res://dev/video.tscn -- --test --szene=koop --seconds=20
## Für Full HD vorher eine override.cfg mit viewport_width=1920 und viewport_height=1080 anlegen, danach wieder löschen.
## Nutzt wegen --test einen eigenen Spielstand, nie den echten.

class Driver extends "res://dev/bot.gd":
	var only := -1 ## Gebiet, in dem dieser Fahrer sammelt; -1 = das beste offene

	func _zone() -> int:
		return only if only >= 0 else super()

	## Wer schon voll ist, drückt nicht weiter auf den Puls.
	func _drive(delta: float) -> void:
		var p: Player = main.players[who]
		if p.free_slots() <= 0:
			p.pulse_wait = maxf(p.pulse_wait, 0.1)
		super(delta)

var main: Node3D


func _ready() -> void:
	get_window().content_scale_size = Vector2i(1600, 900) # Anzeige bleibt gleich groß, auch bei Aufnahme in Full HD
	if not Game.testing():
		push_error("Nur mit --test starten")
		get_tree().quit(1)
		return
	var scene := ""
	var secs := 20.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--szene="):
			scene = a.get_slice("=", 1)
		elif a.begins_with("--seconds="):
			secs = float(a.get_slice("=", 1))
	if scene == "titel":
		await _title(secs)
		return
	Game.reset_values()
	Game.tutorial_step = 9
	var zones := [-1, -1]
	match scene:
		"fuss":
			Game.money = 240.0
			Game.run_earned = 240.0
		"stapler":
			_level(2, 3, 1, 9000.0)
		"magnet":
			_level(3, 6, 2, 60000.0)
			Game.levels["drones"] = 2
		"spaet", "koop_spaet":
			_level(3, 25, 5, 5e11)
			Game.rocket_parts = 5
			Game.shares = 400
			Game.levels["drones"] = 8
			zones = [4, 3]
		"koop_fuss":
			Game.money = 420.0
			Game.run_earned = 420.0
		"koop":
			_level(3, 6, 2, 60000.0)
			Game.levels["drones"] = 2
			zones = [1, 0]
		"rakete", "koop_rakete":
			_level(3, 12, 4, 4e10)
			Game.shares = 320
			Game.rocket_parts = 5
	if Game.vehicle == Game.MAGNET:
		Game.levels["press"] = maxi(Game.levels["press"], 12) # kurze Wartezeit an der Presse
	if scene.begins_with("koop"):
		Game.coop = true
		Pad.begin_coop()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	if scene.ends_with("spaet"):
		for p: Player in main.players:
			p.position += Vector3(-66 if p.index == 0 else 66, 0, 3)
			p.focus = p.position
	if scene.ends_with("rakete"):
		for p: Player in main.players:
			p.position += Vector3(74, 0, 1)
			p.focus = p.position
		await get_tree().create_timer(1.5).timeout
		main.rocket._start()
		await get_tree().create_timer(secs - 1.5).timeout
		_end()
		return
	for p: Player in main.players:
		var d := Driver.new()
		d.who = p.index
		d.only = zones[p.index]
		main.add_child(d)
		d.limit = 1e9
	await get_tree().create_timer(secs).timeout
	_end()


func _level(vehicle: int, lv: int, zones: int, money: float) -> void:
	Game.vehicle = vehicle
	Game.money = money
	Game.run_earned = money
	for id in Game.ORDER:
		if Game.NEEDS.get(id, 0) <= vehicle:
			Game.levels[id] = mini(lv, Game.UPGRADES[id]["max"])
	Game.levels["drones"] = 0
	Game.levels["belt"] = 1 if lv > 9 else 0
	for i in zones:
		Game.zones_open[i] = true


## Titelbildschirm, nach der Hälfte wird auf zwei Spieler umgeschaltet.
func _title(secs: float) -> void:
	Game.save_path = ""
	var t: Control = load("res://scenes/title.tscn").instantiate()
	add_child(t)
	await get_tree().process_frame
	t._mode.grab_focus()
	await get_tree().create_timer(secs * 0.5).timeout
	Sfx.play("upgrade")
	t._mode.pressed.emit()
	await get_tree().create_timer(secs * 0.5).timeout
	get_tree().quit()


func _end() -> void:
	DirAccess.remove_absolute(Game.save_path)
	get_tree().quit()
