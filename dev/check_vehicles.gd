extends Node
## Spielt die vier Fahrzeugstufen durch. Mit --shots=<Ordner> entstehen Bilder.
var main: Node3D
var p: Player
var dir := ""
var fails := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			dir = a.get_slice("=", 1)
	Game.reset_values()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	p = main.player
	await _secs(1.0)
	for i in 8:
		main._spawn_scrap(0, Vector3(3, 0, 1.5 + i * 0.4), false)
	await _drive(Vector3(3, 0, 5), 1.6)
	await _drive(Vector3(3, 0, 1), 1.4)
	await _shot("stufe_0")
	print("  Ladung ", p.cargo.size(), " unterwegs ", p.incoming, " Platz ", Game.capacity())
	_check("Zu Fuß höchstens 4 Teile", p.cargo.size() > 0 and p.cargo.size() + p.incoming <= 4 and Game.capacity() == 4)
	_check("Kein Magnet-Upgrade zu Fuß", not Game.is_visible("range") and not Game.is_visible("turbo"))
	var w: Wreck = main.wrecks[0]
	await _secs(1.0)
	await _to_wreck(w)
	_check("Zu Fuß kein Rammen", w.hp == w.max_hp and p.lifted == null)
	await _buy(1)
	await _drive(Vector3(3, 0, 6), 2.6)
	await _shot("stufe_1")
	_check("Schubkarre fasst 12", Game.capacity() == 12)
	await _buy(2)
	w = main.wrecks[1]
	await _to_wreck(w)
	await _secs(0.7)
	_check("Gabelstapler hebt Wrack", p.lifted != null)
	await _shot("stufe_2")
	var n: int = Game.stats["wrecks"]
	await _drive(main.press.position + Vector3(2.2, 0, 2.6), 6.0)
	await _secs(1.0)
	_check("Presse zerlegt Wrack", p.lifted == null and Game.stats["wrecks"] == n + 1)
	await _shot("stufe_2b")
	Game.money = 50000.0 # quer über den Fuhrpark fahren darf nichts kosten
	var spot: Vector3 = main.garage.zone_center()
	p.position = spot + Vector3(7, 0, 0)
	await _drive(spot + Vector3(-7, 0, 0), 2.2)
	_check("Vorbeifahren kostet nichts", p.position.x < spot.x - 1.6 and Game.vehicle_paid == 0.0)
	var gate: Vector3 = main.gates[1].zone_center()
	p.position = gate + Vector3(0, 0, 7)
	Game.money = 50000.0
	await _drive(gate + Vector3(0, 0, -7), 2.4)
	_check("Am Tor vorbeifahren kostet nichts", p.position.z < gate.z - 2.0 and Game.zones_paid[2] == 0.0)
	await _buy(3)
	await _shot("stufe_3")
	_check("Magnetfahrzeug mit Upgrades", Game.is_visible("range") and Game.capacity() == 16 and not main.garage.visible)
	Game.save_game()
	Game.reset_values()
	Game.load_game()
	_check("Stufe wird gespeichert", Game.vehicle == 3)
	Game.reset_values(true)
	_check("Verkauf beginnt zu Fuß", Game.vehicle == 0)
	Game.shares = 19
	for i in 3:
		Game.buy_perk("fleet")
	Game.reset_values(true)
	_check("Händlerrabatt macht billiger, schenkt aber nichts", Game.vehicle == 0 and Game.vehicle_cost() == 100.0)
	print("FAHRZEUGE fehler=%d" % fails)
	DirAccess.remove_absolute(Game.save_path)
	get_tree().quit()

func _buy(stage: int) -> void:
	var price := Game.vehicle_cost()
	Game.money = price + 500.0
	await _drive(main.garage.zone_center() + Vector3(1.5, 0, 0), 8.0)
	await _shot("kauf_%d" % stage, 0.0)
	await _drive(main.garage.zone_center(), 2.6)
	_check("Kauf Stufe %d" % stage, Game.vehicle == stage)
	if stage == Game.MAGNET:
		return
	await _secs(2.5)
	_check("Stehenbleiben lässt das Restgeld in Ruhe", Game.vehicle_paid == 0.0 and Game.money >= 499.0)
	await _drive(main.garage.zone_center() + Vector3(3.5, 0, 0), 1.6)
	_check("Verlassen kostet nichts", Game.vehicle_paid == 0.0)
	await _drive(main.garage.zone_center(), 2.6)
	_check("Wiederkommen und warten zahlt ein", Game.vehicle_paid > 400.0)
	Game.vehicle_paid = 0.0

func _to_wreck(w: Wreck) -> void:
	var side := -1.0 if w.position.z > 0.0 else 1.0 # immer von innen, sonst steht man hinter dem Zaun
	p.position = w.position + Vector3(0, 0, side * (w.radius + 3.0))
	print("  Wrack bei ", w.position)
	await _drive(w.position, 1.2)

func _drive(to: Vector3, secs: float) -> void:
	p.bot_target = to
	await _secs(secs)
	p.bot_target = p.position

func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(n: String, _x := 0.0) -> void:
	if dir == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])

func _check(what: String, ok: bool) -> void:
	fails += int(not ok)
	print("  ", "ok     " if ok else "FEHLER ", what)
