extends Node
## Testfahrer: spielt den Loop automatisch und protokolliert das Tempo.
## Aufruf: godot --path . [--headless --fixed-fps 60] -- --test --bot --seconds=600 [--shots=ORDNER]
## Nutzt einen eigenen Spielstand (test_save_PID.json), nie den echten.

var main: Node
var who := 0              ## Spieler; der zweite sammelt und liefert nur, kaufen und melden macht der erste
static var t := 0.0
static var run_start := 0.0
static var started := false
var target_perks := true
var limit := 600.0
var shots := ""
static var next_shot := 3.0
static var shot_nr := 0
var mode := "collect"
var wait := 0.0
static var last_buy := 0.0
static var longest_gap := 0.0
var trips := 0
static var buys := 0
var saving := false
var ram_time := 0.0
var seen_vehicle := Game.vehicle
var parts := Game.rocket_parts
var verbose := false
var shot_every := 5.0
var _idle_from := 0.0     ## Zeitpunkt der letzten Einnahme
var _idle_run := -1.0
var _aim: Variant = null  ## angesteuertes Teil und seit wann; nach 5 s nimmt der Testfahrer ein anderes
var _aim_since := 0.0
var _skip := {}


func _ready() -> void:
	main = get_parent()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seconds="):
			limit = float(a.get_slice("=", 1))
		elif a.begins_with("--shots="):
			shots = a.get_slice("=", 1)
		elif a == "--verbose-buys":
			verbose = true
		elif a.begins_with("--every="):
			shot_every = float(a.get_slice("=", 1))
		elif a.begins_with("--shares=") and not started:
			Game.shares = int(a.get_slice("=", 1))
			_spend()
			Game.reset_values(true)
			started = true
			get_tree().reload_current_scene.call_deferred()
		elif a.begins_with("--parts=") and Game.rocket_parts == 0:
			Game.rocket_parts = int(a.get_slice("=", 1))
		elif a.begins_with("--money=") and Game.run_earned == 0.0:
			Game.earn(float(a.get_slice("=", 1)))
		elif a.begins_with("--seed="):
			seed(int(a.get_slice("=", 1)))


func _process(delta: float) -> void:
	if who > 0:
		_drive(delta)
		_route()
		return
	if int(t / 60.0) != int((t + delta) / 60.0):
		print("  min %2d  %s  %s/s  kaeufe %d" % [(t + delta) / 60.0, Game.format_money(Game.run_earned), Game.format_money(main.income), buys])
	t += delta
	if _maybe_sell():
		return
	_buy()
	_drive(delta)
	if Game.run_earned != _idle_run:
		_idle_run = Game.run_earned
		_idle_from = t
	elif t - _idle_from > 60.0: # lange keine Einnahme: hängt der Spieler fest?
		_idle_from = t
		var pp: Player = main.player
		print("HAENGT t=%d mode=%s pos=%s ziel=%s v=%s ladung=%d frei=%d lifted=%s fahrzeug=%d geld=%.2f gezahlt=%s fz=%.1f" % [t, mode, pp.position, pp.bot_target, pp.velocity, pp.cargo.size(), pp.free_slots(), pp.lifted, Game.vehicle, Game.money, Game.zones_paid, Game.vehicle_paid])
	_route()
	if shots != "" and t > next_shot:
		next_shot += shot_every
		shot_nr += 1
		get_viewport().get_texture().get_image().save_png("%s/shot_%02d.png" % [shots, shot_nr])
	if t >= limit:
		print("ENDE t=%d verdient=%s kaeufe=%d wuerfel=%d wracks=%d gold=%d ruf=%d gebiete=%s laengste_pause=%ds items=%d fps=%d gpu=%.1fms" % [
			t, Game.format_money(Game.run_earned), buys, main.cubes_made, main.wrecks_smashed, main.gold_found, Game.reputation, Game.zones_open, longest_gap, main.items.size(),
			Engine.get_frames_per_second(), RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())])
		DirAccess.remove_absolute(Game.save_path)
		get_tree().quit()


func _spend() -> void:
	while true:
		var best := ""
		for id in Game.PERK_ORDER:
			if Game.perk_cost(id) > 0 and (best == "" or Game.perk_cost(id) < Game.perk_cost(best)):
				best = id
		if best == "" or not Game.buy_perk(best):
			return


## Verkauft wie ein vernünftiger Spieler: wenn der Bonus sich deutlich lohnt und Käufe selten werden.
func _maybe_sell() -> bool:
	var gain := Game.shares_on_sale()
	if Game.shares + gain < 15 or t - run_start < 480.0 or t - last_buy < 25.0 or gain < Game.shares * 0.35:
		return false
	print("t=%4d  VERKAUF nach %d min: +%d Anteile, Umsatz %s, Gebiete %s, Rakete %d" % [t, (t - run_start) / 60.0, gain, Game.format_money(Game.run_earned), Game.zones_open, Game.rocket_parts])
	Game.sell_company()
	_spend()
	Game.reset_values(true)
	run_start = t
	last_buy = t
	get_tree().reload_current_scene()
	set_process(false)
	return true


func _next_gate() -> int:
	for z in range(1, Game.ZONES.size()):
		if not Game.zones_open[z] and not Game.zone_locked(z):
			return z
	return 0


func _buy() -> void:
	var best := ""
	for id in Game.ORDER:
		if Game.is_visible(id) and not Game.is_maxed(id) and (best == "" or Game.cost(id) < Game.cost(best)):
			best = id
	var g := _next_gate()
	saving = g > 0 and best != "" and (Game.ZONES[g]["cost"] < 4.0 * Game.cost(best) or Game.vehicle < Game.MAGNET and Game.ZONES[g]["cost"] < Game.vehicle_cost())
	# erst das nächste Fahrzeug, daneben nur Kleinkram
	if Game.vehicle < Game.MAGNET and best != "" and Game.cost(best) > 0.25 * Game.vehicle_cost():
		return
	if best != "" and Game.can_buy(best) and not saving:
		var c := Game.cost(best)
		Game.buy(best)
		longest_gap = maxf(longest_gap, t - last_buy)
		buys += 1
		if verbose or Game.lv(best) == 1:
			print("t=%4d  +%3ds  %s -> %d  (%s)  %s/s" % [t, t - last_buy, best, Game.lv(best), Game.format_money(c), Game.format_money(main.income)])
		last_buy = t


func _drive(delta: float) -> void:
	var p: Player = main.players[who]
	var g := _next_gate()
	if saving and Game.money >= Game.ZONES[g]["cost"] - Game.zones_paid[g] and mode != "gate":
		mode = "gate"
	if p.has_kind(false) and p.cargo.size() > Game.capacity() / 2:
		main.use_pulse(true, p)
	var st: Dictionary = main.station_near(p.position)
	if Game.zones_open[3] and mode == "collect" and Game.rocket_parts < 5 and Game.money > Game.rocket_cost() - Game.rocket_paid:
		mode = "rocket"
	if p.lifted and mode == "collect":
		mode = "press"
	if Game.vehicle < Game.MAGNET and mode in ["collect", "garage"] and Game.money >= Game.vehicle_cost() - Game.vehicle_paid:
		mode = "garage"
	if mode == "garage" and Game.vehicle != seen_vehicle:
		mode = "collect"
	if Game.vehicle != seen_vehicle:
		seen_vehicle = Game.vehicle
		if who == 0:
			print("t=%4d  FAHRZEUG %s  (Umsatz %s)" % [t, Game.VEHICLES[Game.vehicle]["name"], Game.format_money(Game.run_earned)])
		last_buy = t
	match mode:
		"garage":
			p.bot_target = main.garage.zone_center() + (Vector3(4, 0, 0) if main.garage.locked else Vector3.ZERO)
			if Game.money < Game.vehicle_cost() - Game.vehicle_paid - 1.0 and not main.garage.active or Game.money < 1.0:
				mode = "collect"
			if Game.vehicle >= Game.MAGNET:
				mode = "collect"
		"rocket":
			p.bot_target = main.rocket.zone_center()
			if Game.rocket_parts != parts:
				parts = Game.rocket_parts
				print("t=%4d  RAKETE Teil %d  Starts %d" % [t, parts, Game.stats["launches"]])
				last_buy = t
				mode = "rocket" if parts == 5 else "collect"
			elif parts < 5 and Game.money < 1.0:
				mode = "collect"
		"gate":
			if g == 0 or not saving:
				print("t=%4d  GEBIET offen: %s" % [t, Game.zones_open])
				longest_gap = maxf(longest_gap, t - last_buy)
				last_buy = t
				mode = "collect"
				return
			p.bot_target = main.gates[g - 1].zone_center()
			if Game.money < 1.0:
				mode = "collect"
		"collect":
			if p.free_slots() <= 0:
				mode = "press"
				return
			p.bot_target = _nearest(false)
			ram_time += delta
			if ram_time > 6.0 and Game.vehicle >= 2:
				for w: Wreck in main.wrecks:
					if w.alive and w.zone == _zone() and w.hp / Game.ram_damage() < 25.0:
						p.bot_target = w.position
						if p.position.distance_to(w.position) < 6.0:
							main.use_turbo(p)
						break
				if ram_time > 14.0:
					ram_time = 0.0
		"press":
			p.bot_target = st["press"].position + Vector3(2.2, 0, 2.4)
			main.use_turbo(p)
			if not p.has_kind(false) and p.lifted == null:
				mode = "collect" if st["belt"] else "cubes"
				wait = 0.0
		"cubes":
			var n: Variant = _nearest(true)
			if n != null and p.free_slots() > 0:
				p.bot_target = n
				wait = 0.0
			else:
				p.bot_target = main.press.position + Vector3(3.3, 0, 1.0)
				wait += delta
			if (not main.press.has_work() and wait > 1.5) or p.free_slots() <= 0:
				mode = "sell"
		"sell":
			p.bot_target = main.shop.position + Vector3(-1.5, 0, 2.6)
			if not p.has_kind(true):
				trips += 1
				mode = "collect"


func _zone() -> int:
	var best := 0
	for z in Game.ZONES.size():
		if Game.zones_open[z]:
			best = z
	return best


func _nearest(cubes: bool) -> Variant:
	var rect: Rect2 = Game.ZONES[_zone()]["rect"]
	var best: Variant = null
	var bd := 1e9
	var id := 0
	for it: Item in main.items:
		if it.is_cube() == cubes and it.state == Item.State.GROUND and (cubes or rect.has_point(Vector2(it.position.x, it.position.z))):
			var d: float = it.position.distance_to(main.players[who].position)
			# durchs Tor statt gegen den Zaun
			if d < bd and _skip.get(it.get_instance_id(), 0.0) < t:
				bd = d
				best = it.position
				id = it.get_instance_id()
	if id != _aim:
		_aim = id
		_aim_since = t
	elif id != 0 and t - _aim_since > 5.0:
		_skip[id] = t + 15.0
	return best


## Wegpunkte durch die Tore, wenn Ziel und Fahrzeug in verschiedenen Gebieten sind.
func _route() -> void:
	var p: Player = main.players[who]
	if p.bot_target == null:
		return
	var gates: Array[float] = [20.6, 53.6, -20.6, -53.6]
	gates.sort_custom(func(a: float, b: float) -> bool: return absf(a - p.position.x) < absf(b - p.position.x))
	for gx in gates:
		var side := signf(gx)
		var a := (p.position.x - gx) * side
		var b: float = (p.bot_target.x - gx) * side
		if signf(a) != signf(b) and absf(a) > 0.4:
			if absf(p.position.z) > 1.2:
				p.bot_target = Vector3(gx + signf(a) * side * 3.0, 0, 0)
			else:
				p.bot_target = Vector3(gx - signf(a) * side * 3.0, 0, 0)
			return
