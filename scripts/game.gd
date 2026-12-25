extends Node
## Spielstand und Wirtschaft (Autoload "Game"). Alle Balance-Werte stehen hier.

signal upgrade_bought(id: String)
signal zone_opened(index: int)
signal milestone_reached(text: String)
signal vehicle_changed

## unlock = ab so viel verdientem Geld (in dieser Firma) taucht das Upgrade auf.
const UPGRADES := {
	"range": {"name": "Magnetfeld", "cost": 200.0, "growth": 1.85, "max": 25, "unlock": 0.0},
	"capacity": {"name": "Ladefläche", "cost": 30.0, "growth": 1.82, "max": 25, "unlock": 0.0},
	"turbo": {"name": "Turbo", "cost": 600.0, "growth": 4.0, "max": 5, "unlock": 1000.0},
	"ram": {"name": "Rammbock", "cost": 500.0, "growth": 1.85, "max": 25, "unlock": 2500.0},
	"speed": {"name": "Motor", "cost": 120.0, "growth": 2.1, "max": 15, "unlock": 160.0},
	"press": {"name": "Presse", "cost": 150.0, "growth": 2.0, "max": 15, "unlock": 250.0},
	"price": {"name": "Verkaufspreis", "cost": 250.0, "growth": 2.1, "max": 40, "unlock": 400.0},
	"pulse": {"name": "Magnetpuls", "cost": 4000.0, "growth": 4.0, "max": 5, "unlock": 12000.0},
	"drones": {"name": "Drohnen", "cost": 2500.0, "growth": 3.2, "max": 8, "unlock": 2500.0},
	"luck": {"name": "Goldnase", "cost": 8000.0, "growth": 2.8, "max": 10, "unlock": 12000.0},
	"belt": {"name": "Förderband", "cost": 15000.0, "growth": 1.0, "max": 1, "unlock": 15000.0},
	"drone_power": {"name": "Drohnenkraft", "cost": 20000.0, "growth": 2.3, "max": 15, "unlock": 30000.0},
}
const ORDER: Array[String] = ["range", "capacity", "turbo", "ram", "speed", "press", "price", "pulse", "drones", "luck", "belt", "drone_power"]
const STAR := 5  ## alle 5 Stufen gibt es bei diesen Upgrades einen Sprung
const STAR_IDS: Array[String] = ["range", "capacity", "speed", "ram", "press", "price", "drone_power"]

const SCRAP := {
	"can": {"name": "Blech", "value": 1.0, "color": Color(0.72, 0.80, 0.86)},
	"gear": {"name": "Stahl", "value": 4.0, "color": Color(0.45, 0.58, 0.82)},
	"coil": {"name": "Kupfer", "value": 12.0, "color": Color(1.0, 0.52, 0.25)},
	"battery": {"name": "Batterien", "value": 10.0, "color": Color(0.60, 0.90, 0.30)},
	"motor": {"name": "Motoren", "value": 25.0, "color": Color(1.0, 0.65, 0.15)},
	"chip": {"name": "Elektronik", "value": 45.0, "color": Color(0.25, 0.90, 0.60)},
	"titan": {"name": "Titan", "value": 130.0, "color": Color(0.80, 0.70, 1.0)},
	"rocket": {"name": "Düsen", "value": 300.0, "color": Color(1.0, 0.72, 0.55)},
	"star": {"name": "Sternenstaub", "value": 900.0, "color": Color(0.45, 0.75, 1.0)},
	"plasma": {"name": "Plasma", "value": 2500.0, "color": Color(1.0, 0.45, 0.80)},
	"anti": {"name": "Antimaterie", "value": 8000.0, "color": Color(0.72, 0.50, 1.0)},
}
## Gebiete: rect = befahrbare Fläche (x, z), gate = x-Position des Tors, shares = nötige Firmenanteile,
## post = eigener Außenposten mit Presse und Verkauf. Das erste ist von Anfang an offen.
const SLOTS := 3
const ZONES: Array[Dictionary] = [
	{"name": "Hinterhof", "cost": 0.0, "gate": 0.0, "shares": 0, "post": false, "rect": Rect2(-19, -14, 38, 28), "scrap": {"can": 70.0, "gear": 24.0, "coil": 6.0},
		"wreck": "washer", "wreck_hp": 4.0, "wreck_loot": 9, "wreck_radius": 1.1, "wrecks": 3},
	{"name": "Autofriedhof", "cost": 5000.0, "gate": 20.6, "shares": 0, "post": false, "rect": Rect2(21.5, -14, 30, 28), "scrap": {"gear": 45.0, "battery": 40.0, "motor": 15.0},
		"wreck": "car", "wreck_hp": 24.0, "wreck_loot": 14, "wreck_radius": 1.9, "wrecks": 5},
	{"name": "Industriehafen", "cost": 400000.0, "gate": -20.6, "shares": 0, "post": false, "rect": Rect2(-51.5, -14, 30, 28), "scrap": {"motor": 45.0, "chip": 42.0, "titan": 13.0},
		"wreck": "turbine", "wreck_hp": 220.0, "wreck_loot": 18, "wreck_radius": 2.1, "wrecks": 4},
	{"name": "Raumhafen", "cost": 50000000.0, "gate": 53.6, "shares": 15, "post": true, "rect": Rect2(54.5, -14, 30, 28), "scrap": {"titan": 40.0, "rocket": 45.0, "star": 15.0},
		"wreck": "stage", "wreck_hp": 1500.0, "wreck_loot": 20, "wreck_radius": 2.1, "wrecks": 4},
	{"name": "Geheimlabor", "cost": 500000000000.0, "gate": -53.6, "shares": 150, "post": true, "rect": Rect2(-84.5, -14, 30, 28), "scrap": {"star": 45.0, "plasma": 42.0, "anti": 13.0},
		"wreck": "ufo", "wreck_hp": 9000.0, "wreck_loot": 24, "wreck_radius": 2.2, "wrecks": 4},
]
## Fahrzeugstufen. load/speed = Anteil der normalen Werte, grip = Lenkverhalten (klein = träge),
## reach = Greifweite, pick = Sekunden zwischen zwei aufgehobenen Teilen.
const VEHICLES: Array[Dictionary] = [
	{"name": "Zu Fuß", "cost": 0.0, "load": 0.25, "speed": 0.75, "grip": 14.0, "reach": 1.3, "pick": 0.2, "zoom": 0.76},
	{"name": "Schubkarre", "cost": 250.0, "load": 0.75, "speed": 0.9, "grip": 3.2, "reach": 1.35, "pick": 0.07, "zoom": 0.84},
	{"name": "Gabelstapler", "cost": 4000.0, "load": 0.9, "speed": 0.95, "grip": 5.5, "reach": 1.6, "pick": 0.04, "zoom": 0.92},
	{"name": "Magnetfahrzeug", "cost": 75000.0, "load": 1.0, "speed": 1.0, "grip": 9.0, "reach": 0.0, "pick": 0.0, "zoom": 1.0},
]
const MAGNET := 3 ## ab dieser Stufe gibt es Magnet, Rammen, Turbo und Puls
const NEEDS := {"range": 3, "turbo": 3, "ram": 3, "pulse": 3, "capacity": 1, "speed": 2} ## Upgrade -> nötige Stufe
const CUBE_SIZE := 4       ## gleiche Teile pro Würfel
const COMBO_WINDOW := 1.1
const REP_BONUS := 0.05    ## je erledigtem Auftrag
const REP_RANK := 1.5      ## je Rang, dafür braucht es 10, 25, 45, 70, 100 ... Aufträge
const OVER_TIME := 12.0    ## so lange hält eine überladene Fuhre
const OVER_MAX := 2.0      ## mehr als das Doppelte zieht der Puls nicht auf die Ladefläche
const SERIES_TIME := 60.0  ## so schnell muss die nächste Fuhre an der Presse sein
const SERIES_BONUS := 0.10
const SERIES_MAX := 10
const SHARE_BONUS := 0.10  ## je Firmenanteil, auch wenn er ausgegeben ist
const MILESTONE_BONUS := 0.03
const SELL_COMPANY_AT := 5000000.0
const SHARE_BASE := 8.0    ## Anteile beim frühesten Verkauf
const SHARE_POWER := 0.2
const OVER_IDS: Array[String] = ["capacity", "ram", "press", "price", "drone_power"]
const OFFLINE_MAX := 8.0 * 3600.0

## Dauerhafte Fähigkeiten, bezahlt mit Anteilen. Kosten je Stufe.
const PERKS := {
	"capital": {"name": "Startkapital", "costs": [2, 4, 8, 16, 32], "text": ["2.000 € zum Start", "20.000 € zum Start", "200.000 € zum Start", "2 Mio. € zum Start", "20 Mio. € zum Start"]},
	"refine": {"name": "Veredelung", "costs": [3, 8, 20, 50, 120], "text": ["Würfel sind 4-fach wert", "Würfel sind 5-fach wert", "Würfel sind 6-fach wert", "Würfel sind 7-fach wert", "Würfel sind 8-fach wert"]},
	"crew": {"name": "Stammbelegschaft", "costs": [4, 14, 45], "text": ["Start mit Förderband und 2 Drohnen", "Start mit 4 Drohnen", "Start mit 6 Drohnen"]},
	"keys": {"name": "Generalschlüssel", "costs": [5, 25, 200], "text": ["Autofriedhof ist sofort offen", "Industriehafen ist sofort offen", "Raumhafen ist sofort offen"]},
	"chain": {"name": "Kettenreaktion", "costs": [8, 30], "text": ["Zerlegte Wracks reißen andere in der Nähe mit", "Doppelte Reichweite und Wucht"]},
	"discount": {"name": "Mengenrabatt", "costs": [5, 12, 30, 75, 180], "text": ["Upgrades 10 % billiger", "Upgrades 20 % billiger", "Upgrades 30 % billiger", "Upgrades 40 % billiger", "Upgrades 50 % billiger"]},
	"gold": {"name": "Goldrausch", "costs": [6, 24, 90], "text": ["Goldfunde doppelt so wertvoll", "Goldfunde 4-mal so wertvoll", "Goldfunde 8-mal so wertvoll"]},
	"combo": {"name": "Endlos-Combo", "costs": [5, 20, 80], "text": ["Combo-Bonus bis +200 %", "Combo-Bonus bis +300 %", "Combo-Bonus bis +400 %"]},
	"auto_pulse": {"name": "Dauerpuls", "costs": [15], "text": ["Magnetpuls zündet von selbst"]},
	"offline": {"name": "Nachtschicht", "costs": [3, 12, 50], "text": ["5 % Einkommen, wenn das Spiel aus ist", "10 % Einkommen, wenn das Spiel aus ist", "20 % Einkommen, wenn das Spiel aus ist"]},
	"fleet": {"name": "Fuhrpark", "costs": [2, 5, 12, 15], "text": ["Fahrzeuge 20 % billiger", "Fahrzeuge 40 % billiger", "Fahrzeuge 60 % billiger", "Start direkt mit dem Magnetfahrzeug"]},
	"over": {"name": "Überlimit", "costs": [15, 40, 100, 250, 600], "text": ["Fünf Upgrades gehen 5 Stufen weiter", "... 10 Stufen weiter", "... 15 Stufen weiter", "... 20 Stufen weiter", "... 25 Stufen weiter"]},
}
const PERK_ORDER: Array[String] = ["fleet", "capital", "refine", "crew", "keys", "chain", "discount", "gold", "combo", "auto_pulse", "offline", "over"]

## Mondrakete: Bauteile bleiben über Neustarts erhalten, jedes bringt dauerhaft x1,5 Einkommen.
const ROCKET_PARTS: Array[String] = ["Startturm", "Erste Stufe", "Zweite Stufe", "Kapsel", "Raketenspitze"]
const ROCKET_COST := 2e10
const ROCKET_STEP := 15.0
const ROCKET_BONUS := 1.5
const LAUNCH_BONUS := 3.0  ## je gestarteter Rakete, statt der Bauteil-Boni

## [Zähler, Ziel, Text]
const MILESTONES: Array[Array] = [
	["wrecks", 10, "10 Wracks zerlegt"], ["wrecks", 100, "100 Wracks zerlegt"], ["wrecks", 1000, "1.000 Wracks zerlegt"],
	["cubes", 100, "100 Würfel verkauft"], ["cubes", 2000, "2.000 Würfel verkauft"], ["cubes", 25000, "25.000 Würfel verkauft"],
	["gold", 10, "10 Goldfunde"], ["gold", 200, "200 Goldfunde"], ["gold", 2500, "2.500 Goldfunde"],
	["orders", 10, "10 Aufträge erledigt"], ["orders", 75, "75 Aufträge erledigt"], ["orders", 400, "400 Aufträge erledigt"],
	["combo", 50, "Combo 50"], ["combo", 150, "Combo 150"], ["combo", 400, "Combo 400"],
	["vaults", 1, "Einen Tresor geknackt"], ["vaults", 25, "25 Tresore geknackt"],
	["sales", 1, "Firma zum ersten Mal verkauft"], ["sales", 5, "Firma 5-mal verkauft"], ["sales", 15, "Firma 15-mal verkauft"],
	["launches", 1, "Zum Mond geflogen"],
]

var money := 0.0
var run_earned := 0.0
var levels := {}
var zones_open: Array[bool] = []
var zones_paid: Array[float] = []
var reputation := 0
var shares := 0            ## insgesamt verdient, zählt für den Bonus
var shares_spent := 0
var vehicle := 0          ## Index in VEHICLES
var vehicle_paid := 0.0
var magnet_at := 0.0      ## Umsatz beim Kauf des Magnetfahrzeugs, ab da zählen dessen Upgrades
var perks := {}
var stats := {}            ## Zähler für Meilensteine, bleiben immer erhalten
var milestones := 0        ## erreichte Meilensteine
var rocket_parts := 0
var rocket_paid := 0.0
var play_time := 0.0
var income_rate := 0.0     ## letztes Einkommen pro Sekunde, für die Nachtschicht
var first_start := true
var just_sold := false     ## nach dem Verkauf öffnet sich das Büro von selbst
var offline_gain := 0.0    ## beim Laden gutgeschrieben, einmal anzeigen
var tutorial_step := 0
var price_boost := 1.0     ## gesetzt vom Ereignis "Preisrausch"
var coop := false          ## zwei Spieler an einem PC, gemeinsame Firma; Spielstände gelten für beide Modi
var save_path := ""        ## leer = Titelbildschirm, dann wird nichts gespeichert
var _autosave := 0.0
var _announced := {}


func _ready() -> void:
	reset_values()
	for i in SLOTS:
		Mobile.recover(slot_path(i + 1))
	if testing():
		save_path = slot_path(1)
		load_game()


func testing() -> bool:
	return OS.get_cmdline_user_args().has("--test")


## Slot 1 ist die Datei, die es schon vor den Slots gab.
func slot_path(slot: int) -> String:
	var n := "save" if not testing() else "test_save_%d" % OS.get_process_id()
	return "user://%s%s.json" % [n, "" if slot == 1 else "_%d" % slot]


func start_slot(slot: int) -> void:
	_announced.clear()
	just_sold = false
	reset_values()
	_autosave = 0.0
	save_path = slot_path(slot)
	load_game()
	if not testing():
		var c := ConfigFile.new()
		c.load(Pad.CONFIG)
		c.set_value("game", "slot", slot)
		c.save(Pad.CONFIG)


## Zuletzt gewählter Modus, allein oder zu zweit.
func load_mode() -> void:
	var c := ConfigFile.new()
	if not testing() and c.load(Pad.CONFIG) == OK:
		coop = bool(c.get_value("game", "coop", false))


func set_mode(two: bool) -> void:
	coop = two
	if not testing():
		var c := ConfigFile.new()
		c.load(Pad.CONFIG)
		c.set_value("game", "coop", two)
		c.save(Pad.CONFIG)


## Speichert und geht zurück zum Titelbildschirm.
func leave_slot() -> void:
	save_game()
	save_path = ""


func last_slot() -> int:
	var c := ConfigFile.new()
	c.load(Pad.CONFIG)
	return 1 if testing() else clampi(int(c.get_value("game", "slot", 1)), 1, SLOTS)


## Gelöschte Stände bleiben als eine Sicherung liegen, falls es ein Versehen war.
func delete_slot(slot: int) -> void:
	var path := slot_path(slot)
	var backup := path.replace(".json", "_geloescht.json")
	if FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	DirAccess.rename_absolute(path, backup)
	Mobile.forget(path)


## Kurzbeschreibung für den Titelbildschirm, leer = freier Slot.
func slot_info(slot: int) -> Dictionary:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		return {"title": "Unlesbar", "text": "Dieser Spielstand ist beschädigt"}
	var zone := 0
	var zo: Array = d.get("zones", [])
	for i in mini(zo.size(), ZONES.size()):
		if zo[i]:
			zone = i
	var n := int(d.get("shares", 0))
	var minutes := int(float(d.get("time", 0.0)) / 60.0)
	var when := Time.get_datetime_dict_from_unix_time(int(d.get("saved_at", 0.0)) + int(Time.get_time_zone_from_system()["bias"]) * 60)
	return {
		"title": "%s, %s" % [ZONES[zone]["name"], VEHICLES[clampi(int(d.get("vehicle", MAGNET)), 0, MAGNET)]["name"]],
		"text": "%s%s   %s gespielt   %02d.%02d. %02d:%02d" % [format_money(float(d.get("money", 0.0))), "" if n == 0 else ("   1 Anteil" if n == 1 else "   %d Anteile" % n),
			"%d min" % minutes if minutes < 60 else "%d h %d min" % [minutes / 60, minutes % 60], when["day"], when["month"], when["hour"], when["minute"]]}


func _process(delta: float) -> void:
	if save_path == "":
		return
	_autosave += delta
	play_time += delta
	if _autosave > 10.0:
		_autosave = 0.0
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or Mobile.on and what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		save_game()


## keep_shares = Firmenverkauf, sonst kompletter Neuanfang.
func reset_values(keep_shares := false) -> void:
	if not keep_shares:
		shares = 0
		shares_spent = 0
		tutorial_step = 0
		rocket_parts = 0
		rocket_paid = 0.0
		play_time = 0.0
		for id in PERK_ORDER:
			perks[id] = 0
		stats = {"wrecks": 0, "cubes": 0, "gold": 0, "orders": 0, "combo": 0, "vaults": 0, "sales": 0, "launches": 0}
		milestones = 0
	run_earned = 0.0
	income_rate = 0.0
	offline_gain = 0.0
	reputation = 0
	vehicle = 0
	vehicle_paid = 0.0
	magnet_at = 0.0
	price_boost = 1.0
	zones_open.clear()
	zones_paid.clear()
	for i in ZONES.size():
		zones_open.append(i == 0)
		zones_paid.append(0.0)
	for id in ORDER:
		levels[id] = 0
	money = 0.0
	apply_start_perks()


## Startvorteile beim Neustart; only = nur der gerade gekaufte, wirkt dann sofort im laufenden Spiel.
func apply_start_perks(only := "") -> void:
	if only == "" or only == "capital":
		money = maxf(money, start_capital())
	if only == "" or only == "keys":
		for i in range(1, perk("keys") + 1):
			if not zones_open[i]:
				zones_open[i] = true
				if only != "":
					zone_opened.emit(i)
	if perk("crew") > 0 and (only == "" or only == "crew"):
		levels["belt"] = 1
		levels["drones"] = maxi(lv("drones"), 2 * perk("crew"))
	if perk("fleet") > 3 and vehicle < MAGNET and (only == "" or only == "fleet"):
		vehicle = MAGNET
		vehicle_paid = 0.0
		magnet_at = run_earned
		if only != "":
			vehicle_changed.emit()


func perk(id: String) -> int: return perks[id]
func start_capital() -> float: return 0.0 if perk("capital") == 0 else 200.0 * pow(10.0, perk("capital"))
func cube_bonus() -> float: return 3.0 + perk("refine")
func gold_mult() -> float: return 15.0 * pow(2.0, perk("gold"))
func combo_cap() -> int: return 50 * (1 + perk("combo"))
func shares_free() -> int: return shares - shares_spent
func offline_part() -> float: return [0.0, 0.05, 0.1, 0.2][perk("offline")]


func perk_cost(id: String) -> int:
	var costs: Array = PERKS[id]["costs"]
	return -1 if perk(id) >= costs.size() else int(costs[perk(id)])


func buy_perk(id: String) -> bool:
	var c := perk_cost(id)
	if c < 0 or shares_free() < c:
		return false
	shares_spent += c
	perks[id] += 1
	apply_start_perks(id)
	save_game()
	return true


func count(id: String, amount := 1) -> void:
	stats[id] += amount
	_check_milestones()


func count_max(id: String, value: int) -> void:
	if value > stats[id]:
		stats[id] = value
		_check_milestones()


func _check_milestones() -> void:
	var n := 0
	for m in MILESTONES:
		n += int(stats[m[0]] >= m[1])
	if n > milestones:
		for m in MILESTONES:
			# nur den gerade erreichten melden
			if stats[m[0]] >= m[1] and not _announced.has(m[2]):
				_announced[m[2]] = true
				milestone_reached.emit(m[2])
	milestones = n


func rocket_mult() -> float:
	return pow(ROCKET_BONUS, rocket_parts) * pow(LAUNCH_BONUS, stats["launches"])


func rocket_cost() -> float:
	return ROCKET_COST * pow(ROCKET_STEP, rocket_parts + ROCKET_PARTS.size() * int(stats["launches"]))


## Zahlt auf das nächste Raketenteil ein; true, wenn es fertig ist.
func pay_rocket(delta: float) -> bool:
	if rocket_parts >= ROCKET_PARTS.size():
		return false
	var part := minf(minf(money, rocket_cost() * delta / 3.0), rocket_cost() - rocket_paid)
	money -= part
	rocket_paid += part
	if rocket_paid < rocket_cost() * 0.99999:
		return false
	rocket_paid = 0.0
	rocket_parts += 1
	save_game()
	return true


func finish_launch() -> void:
	rocket_parts = 0
	rocket_paid = 0.0
	count("launches")
	save_game()


func lv(id: String) -> int: return levels[id]
func magnet_range() -> float: return stat("range", lv("range")) if vehicle >= MAGNET else float(VEHICLES[vehicle]["reach"])
func capacity() -> int: return int(stat("capacity", lv("capacity")))
func speed() -> float: return stat("speed", lv("speed"))
func press_time() -> float: return stat("press", lv("press"))
func press_batch() -> int: return 1 + stars("press")
func ram_damage() -> float: return stat("ram", lv("ram"))
func turbo_cooldown() -> float: return stat("turbo", lv("turbo"))
func pulse_cooldown() -> float: return stat("pulse", lv("pulse"))
func gold_chance() -> float: return stat("luck", lv("luck")) / 100.0
func drone_speed() -> float: return 5.0 * stat("drone_power", lv("drone_power"))
func drone_load() -> int: return 3 + lv("drone_power")
func stars(id: String) -> int: return lv(id) / STAR


func rep_rank() -> int:
	var r := 0
	while reputation >= rep_needed(r + 1):
		r += 1
	return r


## Aufträge bis zum Rang r.
func rep_needed(r: int) -> int: return 5 * r * (r + 3) / 2
func rep_mult() -> float: return (1.0 + REP_BONUS * reputation) * pow(REP_RANK, rep_rank())
func share_mult() -> float: return 1.0 + SHARE_BONUS * shares


## Faktor zum Anzeigen: x1,25 x51 x1.200
func times(v: float) -> String:
	return "x" + (comma("%.2f" % v) if v < 10.0 else comma("%.1f" % v) if v < 100.0 else format_number(v))


## Gesamtfaktor auf jeden Verkauf.
func income_mult() -> float:
	return stat("price", lv("price")) * rep_mult() * share_mult() * (1.0 + MILESTONE_BONUS * milestones) * rocket_mult() * price_boost


func stat(id: String, l: int) -> float:
	var s := l / STAR
	match id:
		"range": return 2.4 + 0.22 * l + 0.7 * s
		"capacity": return floorf((16.0 + 4.0 * l + 10.0 * s) * VEHICLES[vehicle]["load"])
		"speed": return 6.0 * (1.0 + 0.07 * l + 0.1 * s) * VEHICLES[vehicle]["speed"]
		"price": return (1.0 + 0.2 * l) * pow(1.5, s)
		"press": return 1.3 * pow(0.87, l)
		"ram": return (1.0 + l) * pow(2.0, s)
		"turbo": return 5.5 - 0.8 * l
		"pulse": return 15.0 - 2.0 * l
		"luck": return 1.2 + 0.4 * l
		"drones": return float(l)
		"drone_power": return 1.0 + 0.15 * l + 0.2 * s
	return 0.0


func stat_text(id: String, l: int) -> String:
	var v := stat(id, l)
	match id:
		"range": return comma("%.1f m" % v)
		"capacity": return "%d Teile" % int(v)
		"speed": return comma("%.1f m/s" % v)
		"price": return "%d %%" % roundi(v * 100.0)
		"press": return comma("%.2f s" % v)
		"ram": return "%s Schaden" % format_number(v)
		"turbo", "pulse": return "aus" if l == 0 else comma("alle %.1f s" % v)
		"luck": return comma("%.1f %% Gold" % v)
		"drones": return "%d Stück" % l
		"drone_power": return "%d %%" % roundi(v * 100.0)
		"belt": return "an" if l > 0 else "Würfel fahren von selbst"
	return ""


func comma(s: String) -> String:
	return s.replace(".", ",")


func total_levels() -> int:
	var n := 0
	for id in ORDER:
		n += lv(id)
	return n


func is_visible(id: String) -> bool:
	var need: int = NEEDS.get(id, 0)
	if vehicle < need:
		return false
	return lv(id) > 0 or maxf(run_earned - (magnet_at if need == MAGNET else 0.0), start_capital()) >= UPGRADES[id]["unlock"]


func is_maxed(id: String) -> bool:
	return lv(id) >= UPGRADES[id]["max"] + (5 * perk("over") if OVER_IDS.has(id) else 0)


func cost(id: String) -> float:
	return roundf(UPGRADES[id]["cost"] * pow(UPGRADES[id]["growth"], lv(id)) * (1.0 - 0.1 * perk("discount")))


func can_buy(id: String) -> bool:
	return is_visible(id) and not is_maxed(id) and money >= cost(id)


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	money -= cost(id)
	levels[id] += 1
	upgrade_bought.emit(id)
	save_game()
	return true


## Preis des nächsten Fahrzeugs, im Koop gleich für zwei. Beim Firmenverkauf werden alle Fahrzeuge mitverkauft.
func vehicle_cost() -> float:
	return roundf(float(VEHICLES[mini(vehicle + 1, MAGNET)]["cost"]) * (1.0 - 0.2 * mini(perk("fleet"), 3)) * (2.0 if coop else 1.0))


## Zahlt auf das nächste Fahrzeug ein, solange man davor steht.
func pay_vehicle(delta: float) -> void:
	if vehicle >= MAGNET:
		return
	var price := vehicle_cost()
	var part := clampf(price - vehicle_paid, 0.0, minf(money, price * delta / 1.2)) # im Koop angezahlt, allein weitergespielt: kann schon reichen
	money -= part
	vehicle_paid += part
	if vehicle_paid < price - 0.01:
		return
	vehicle += 1
	vehicle_paid = 0.0
	if vehicle == MAGNET:
		magnet_at = run_earned
	vehicle_changed.emit()
	save_game()


func zone_locked(i: int) -> bool:
	return shares < int(ZONES[i]["shares"])


## Zahlt ein Stück auf ein Gebiet ein, solange man auf der Fläche steht.
func pay_zone(i: int, delta: float) -> void:
	if zone_locked(i) or zones_open[i]:
		return
	var price: float = ZONES[i]["cost"]
	var part := minf(minf(money, price * delta / 1.6), price - zones_paid[i])
	money -= part
	zones_paid[i] += part
	if zones_paid[i] >= price - 0.5:
		zones_open[i] = true
		zone_opened.emit(i)
		save_game()


func earn(amount: float) -> void:
	money += amount
	run_earned += amount


func cube_value(kind: String) -> float:
	return SCRAP[kind]["value"] * CUBE_SIZE * cube_bonus()


## Wächst mit wachsendem Umsatz immer langsamer, damit sich ein Neustart lohnt.
func shares_on_sale() -> int:
	if run_earned < SELL_COMPANY_AT:
		return 0
	return int(SHARE_BASE * pow(run_earned / SELL_COMPANY_AT, SHARE_POWER) + 1e-6)


## Umsatz, ab dem es n Anteile gibt.
func earned_for_shares(n: int) -> float:
	return SELL_COMPANY_AT * pow(maxf(n, SHARE_BASE) / SHARE_BASE, 1.0 / SHARE_POWER)


func sell_company() -> void:
	shares += shares_on_sale()
	count("sales")
	reset_values(true)
	just_sold = true
	save_game()


func format_number(v: float) -> String:
	for u: Array in [[1e18, "Trio."], [1e15, "Brd."], [1e12, "Bio."], [1e9, "Mrd."], [1e6, "Mio."]]:
		if v >= u[0]:
			var x: float = v / u[0]
			return comma(("%.2f" if x < 100.0 else "%.0f") % x) + " " + u[1]
	var s := str(int(floorf(v)))
	if s.length() > 3:
		s = s.substr(0, s.length() - 3) + "." + s.substr(s.length() - 3)
	return s


func format_money(v: float) -> String:
	return format_number(v) + " €"


func save_game() -> void:
	if save_path == "":
		return
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		push_warning("Speichern fehlgeschlagen: %s" % error_string(FileAccess.get_open_error()))
		return
	var text := JSON.stringify({
		"version": 3, "money": money, "run": run_earned, "levels": levels, "tutorial": tutorial_step,
		"zones": zones_open, "paid": zones_paid, "rep": reputation, "shares": shares,
		"spent": shares_spent, "vehicle": vehicle, "vehicle_paid": vehicle_paid, "magnet_at": magnet_at, "perks": perks, "stats": stats, "rocket": rocket_parts, "rocket_paid": rocket_paid,
		"time": play_time, "rate": income_rate, "saved_at": Time.get_unix_time_from_system(),
	})
	f.store_string(text)
	f.close()
	Mobile.mirror(save_path, text)


func load_game() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not data is Dictionary:
		push_warning("Spielstand unlesbar, starte neu.")
		DirAccess.copy_absolute(save_path, save_path.replace(".json", "_defekt.json"))
		return
	if int(data.get("version", 1)) < 2:
		# Der erste Prototyp hatte eine andere Wirtschaft: aufheben, aber neu beginnen.
		DirAccess.copy_absolute(save_path, save_path.replace(".json", "_prototyp1.json"))
		return
	money = float(data.get("money", 0.0))
	run_earned = float(data.get("run", 0.0))
	tutorial_step = int(data.get("tutorial", 0))
	reputation = int(data.get("rep", 0))
	shares = int(data.get("shares", 0))
	shares_spent = int(data.get("spent", 0))
	vehicle = clampi(int(data.get("vehicle", MAGNET)), 0, MAGNET) # ältere Stände fuhren alle schon
	vehicle_paid = float(data.get("vehicle_paid", 0.0))
	magnet_at = float(data.get("magnet_at", 0.0))
	rocket_parts = clampi(int(data.get("rocket", 0)), 0, ROCKET_PARTS.size())
	rocket_paid = float(data.get("rocket_paid", 0.0))
	play_time = float(data.get("time", 0.0))
	income_rate = float(data.get("rate", 0.0))
	var sp: Dictionary = data.get("perks", {})
	for id in PERK_ORDER:
		perks[id] = clampi(int(sp.get(id, 0)), 0, PERKS[id]["costs"].size())
	var ss: Dictionary = data.get("stats", {})
	for id: String in stats:
		stats[id] = int(ss.get(id, 0))
	if ss.is_empty() and shares > 0:
		stats["sales"] = 1 # aus einer Version ohne Zähler
	for m in MILESTONES:
		if stats[m[0]] >= m[1]:
			_announced[m[2]] = true
	_check_milestones()
	var saved: Dictionary = data.get("levels", {})
	for id in ORDER:
		levels[id] = clampi(int(saved.get(id, 0)), 0, UPGRADES[id]["max"] + 25)
	var zo: Array = data.get("zones", [])
	var zp: Array = data.get("paid", [])
	for i in range(1, ZONES.size()):
		zones_open[i] = i < zo.size() and bool(zo[i])
		zones_paid[i] = float(zp[i]) if i < zp.size() else 0.0
	apply_offline(Time.get_unix_time_from_system() - float(data.get("saved_at", Time.get_unix_time_from_system())))


## Nachtschicht: ein Teil des letzten Einkommens für höchstens acht Stunden.
func apply_offline(seconds: float) -> void:
	if seconds < 60.0 or offline_part() <= 0.0:
		return
	offline_gain = income_rate * offline_part() * minf(seconds, OFFLINE_MAX)
	earn(offline_gain)
