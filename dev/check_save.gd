extends Node
## Prüft Kaufen, Speichern/Laden und kaputte Spielstände. Aufruf: siehe check_save.tscn

func _ready() -> void:
	var fails := 0
	Game.reset_values()
	Game.vehicle = 3
	Game.earn(1000)
	fails += int(not Game.buy("range"))
	fails += int(Game.money != 800.0 or Game.levels["range"] != 1)
	Game.reset_values()
	fails += int(Game.buy("range")) # ohne Geld darf es nicht gehen
	Game.load_game()
	fails += int(Game.money != 800.0 or Game.levels["range"] != 1)
	var f := FileAccess.open(Game.save_path, FileAccess.WRITE)
	f.store_string("[1,2")
	f.close()
	Game.reset_values()
	Game.load_game()
	fails += int(Game.money != 0.0)
	for p in [[999.0, "999 €"], [1000.0, "1.000 €"], [123456.0, "123.456 €"], [2.5e6, "2,50 Mio. €"]]:
		if Game.format_money(p[0]) != p[1]:
			fails += 1
			print(Game.format_money(p[0]), " != ", p[1])
	# Firmenverkauf: Anteile bleiben, der Rest beginnt neu
	Game.reset_values()
	Game.earn(5000000)
	Game.buy("range")
	Game.sell_company()
	fails += int(Game.shares != 8 or Game.money != 0.0 or Game.lv("range") != 0)
	Game.load_game()
	fails += int(Game.shares != 8)
	# Fähigkeiten: kosten Anteile, der Bonus bleibt, Startvorteile greifen nach dem Verkauf
	fails += int(not Game.buy_perk("capital") or Game.shares_free() != 6 or Game.buy_perk("chain"))
	Game.earn(Game.earned_for_shares(12) * 1.001)
	fails += int(Game.shares_on_sale() != 12)
	Game.sell_company()
	fails += int(Game.shares != 20 or Game.money != 2000.0 or Game.stats["sales"] != 2)
	fails += int(not Game.buy_perk("crew") or not Game.buy_perk("offline"))
	Game.reset_values(true)
	fails += int(Game.lv("drones") != 2 or Game.lv("belt") != 1)
	# Raumhafen braucht Anteile, Geheimlabor bleibt zu
	Game.money = 1e12
	Game.pay_zone(4, 1.0)
	fails += int(Game.zones_paid[4] != 0.0 or Game.zone_locked(3))
	# Rakete: fünf Teile, Start gibt bleibenden Bonus
	Game.money = 1e18
	for i in 5:
		for k in 200:
			if Game.pay_rocket(0.05):
				break
	fails += int(Game.rocket_parts != 5)
	Game.finish_launch()
	fails += int(Game.rocket_parts != 0 or absf(Game.rocket_mult() - 3.0) > 0.001)
	# Nachtschicht: 5 % für höchstens 8 Stunden
	Game.income_rate = 100.0
	Game.money = 0.0
	Game.apply_offline(1000000.0)
	fails += int(absf(Game.money - 144000.0) > 1.0)
	Game.save_game()
	Game.reset_values()
	Game.load_game()
	fails += int(Game.perk("crew") != 1 or Game.stats["launches"] != 1 or Game.shares_spent != 9)
	print("  Zwischenstand fehler=%d" % fails)
	# Echter Spielstand als Kopie: --copy=<Datei>
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--copy="):
			var c := FileAccess.open(Game.save_path, FileAccess.WRITE)
			c.store_string(FileAccess.get_file_as_string(a.get_slice("=", 1)))
			c.close()
			Game.reset_values()
			Game.load_game()
			print("  KOPIE Anteile ", Game.shares, " frei ", Game.shares_free(), " Geld ", Game.money, " Gebiete ", Game.zones_open, " Fahrzeug ", Game.vehicle)
	# Spielstand der Vorversion (nur drei Gebiete, 15 Anteile) wird übernommen
	var old := FileAccess.open(Game.save_path, FileAccess.WRITE)
	old.store_string('{"levels":{"belt":0,"range":4},"money":50.0,"paid":[0,0,0],"rep":2,"run":0.0,"shares":15,"tutorial":6,"version":2,"zones":[true,true,false]}')
	old.close()
	Game.reset_values()
	Game.load_game()
	fails += int(Game.shares_free() != 15 or Game.lv("range") != 4 or not Game.zones_open[1] or Game.zones_open.size() != 5 or Game.zone_locked(3) or Game.vehicle != 3)
	Game.reset_values()
	Game.money = 6000.0
	for i in 200:
		Game.pay_zone(1, 0.05)
	fails += int(not Game.zones_open[1] or absf(Game.money - 1000.0) > 1.0)
	Game.reset_values()
	Game.load_game()
	fails += int(not Game.zones_open[1] or Game.zones_open[2])
	# Alter Prototyp-Spielstand wird gesichert, nicht übernommen
	f = FileAccess.open(Game.save_path, FileAccess.WRITE)
	f.store_string('{"version":1,"money":99999,"levels":{"range":9}}')
	f.close()
	Game.reset_values()
	Game.load_game()
	var backup := Game.save_path.replace(".json", "_prototyp1.json")
	fails += int(Game.money != 0.0 or not FileAccess.file_exists(backup))
	DirAccess.remove_absolute(backup)
	# Slots sind getrennt, im Titel wird nichts gespeichert
	Game.start_slot(1)
	Game.earn(111)
	Game.shares = 7
	Game.leave_slot()
	Game.start_slot(2)
	fails += int(Game.money != 0.0 or Game.shares != 0)
	Game.earn(222)
	Game.leave_slot()
	Game.earn(999)
	Game.save_game()
	Game.start_slot(1)
	fails += int(Game.money != 111.0 or Game.shares != 7)
	Game.leave_slot()
	fails += int(Game.slot_info(1).is_empty() or Game.slot_info(2).is_empty() or not Game.slot_info(3).is_empty())
	Game.delete_slot(2)
	fails += int(not Game.slot_info(2).is_empty() or Game.slot_info(1).is_empty())
	DirAccess.remove_absolute(Game.slot_path(2).replace(".json", "_geloescht.json"))
	for i in 3:
		DirAccess.remove_absolute(Game.slot_path(i + 1).replace(".json", "_defekt.json"))
	Game.save_path = Game.slot_path(1)
	DirAccess.remove_absolute(Game.save_path)
	print("CHECK fehler=%d" % fails)
	get_tree().quit(fails)
