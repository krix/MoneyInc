extends Node3D
## Verbindet alles: Kamera, Nachschub, Magnet, Wracks, Presse, Verkauf, Aufträge, Ereignisse.

const CAM_OFFSET := Vector3(17.5, 24.0, 17.5)

var player: Player
var press: ScrapPress
var shop: Shop
var belt: Belt
var hud: Hud
var stations: Array[Dictionary] = [] ## je {press, shop, belt, zone}; die erste steht im Hinterhof
var rocket: MoonRocket
var office: Office
var gates: Array[Gate] = []
var garage: Garage
var _pick := 0.0
var _heavy_wait := 0.0
var wrecks: Array[Wreck] = []
var drones: Array[Drone] = []
var items: Array[Item] = []
var combo := 0
var combo_left := 0.0
var cubes_made := 0
var gold_found := 0
var wrecks_smashed := 0
var order := {}            ## kind, need, have, reward
var turbo_wait := 0.0
var pulse_wait := 0.0
var event_name := ""
var event_left := 0.0
var income := 0.0          ## geglättet, pro Sekunde

var _cam: Camera3D
var _rocket_view := 0.0
var _felt := 0.0
var _fov := 30.0
var over_left := Game.OVER_TIME ## Restzeit einer überladenen Fuhre
var series := 0            ## Lieferserie: zügige Fuhren zur Presse hintereinander
var series_left := 0.0
var _unloading := false
var _series_told := false
var _spawn_wait := 0.0
var _sort_wait := 0.0
var _awake: Array[Item] = [] ## siehe _awake_items
var _batch: ItemBatch
var _zoom := 0.8
var _focus := Vector3.ZERO
var _shake := 0.0
var _spawn: Array[float] = []
var _vault: Wreck
var forced_event := "" ## nur für Tests
var _feed := 0.0
var _sell := 0.0
var _sell_streak := 0
var _sell_sum := 0.0
var _full_warned := false
var _raw_warned := false
var _event_wait := 45.0
var _event_kind := ""
var _event_tick := 0.0
var _income_acc := 0.0
var _income_time := 0.0
var _burst: CPUParticles3D
var _pulse_ring: MeshInstance3D
var _pulse_mat: StandardMaterial3D
var _pulse_t := 1.0


func _ready() -> void:
	randomize()
	add_child(Yard.new())
	player = Player.new()
	player.position = Vector3(0, 0, 1)
	add_child(player)
	_add_station(0, Vector3(-6, 0, -6))
	press = stations[0]["press"]
	shop = stations[0]["shop"]
	for i in range(1, Game.ZONES.size()):
		var g := Gate.new()
		add_child(g)
		g.setup(i)
		gates.append(g)
	garage = Garage.new()
	add_child(garage)
	if garage.visible:
		player.obstacles.append(Garage.BLOCK)
	rocket = MoonRocket.new()
	rocket.position = Vector3(79.5, 0, -9.0)
	rocket.launched.connect(_on_launched)
	add_child(rocket)
	player.obstacles.append(Vector3(79.5, 3.6, -9.0))
	if Game.save_path == "": # ohne Titelbildschirm gestartet (Entwicklung)
		Game.start_slot(1)
	hud = HudMobile.new() if Mobile.on else Hud.new()
	hud.main = self
	add_child(hud)
	office = Office.new()
	add_child(office)
	_cam = Camera3D.new()
	_cam.fov = 30
	_cam.far = 220
	_cam.h_offset = 1.6 # Platz für die Upgrade-Leiste rechts
	add_child(_cam)
	_focus = player.position
	_cam.position = _focus + CAM_OFFSET
	_cam.look_at(_focus)
	if Mobile.on:
		_batch = ItemBatch.new()
		_batch.main = self
		_batch.process_priority = 10
		add_child(_batch)
		frame_for(get_viewport().get_visible_rect().size)
	_make_effects()
	Game.upgrade_bought.connect(_on_upgrade)
	Game.zone_opened.connect(_on_zone)
	Game.vehicle_changed.connect(_on_vehicle)
	Game.milestone_reached.connect(_on_milestone)
	for i in Game.ZONES.size():
		_spawn.append(0.0)
		if Game.zones_open[i]:
			_open_post(i)
			_fill_zone(i)
	_update_areas()
	_sync_machines()
	_new_order()
	if Game.just_sold:
		Game.just_sold = false
		if not OS.get_cmdline_user_args().has("--bot"):
			office.open()
	if Game.offline_gain > 0.0:
		_popup("Nachtschicht: +" + Game.format_money(Game.offline_gain), player.position + Vector3.UP * 3.0, Color(0.7, 0.9, 1.0), 100)
		Game.offline_gain = 0.0
	if OS.get_cmdline_user_args().has("--bot"):
		add_child(load("res://dev/bot.gd").new())


## Presse, Verkauf und Platz für ein Förderband in einer Reihe.
func _add_station(zone: int, pos: Vector3) -> void:
	var p := ScrapPress.new()
	p.position = pos
	add_child(p)
	var s := Shop.new()
	s.position = pos + Vector3(12, 0, 0)
	add_child(s)
	var st := {"press": p, "shop": s, "belt": null, "zone": zone}
	stations.append(st)
	player.obstacles.append(Vector3(pos.x, 2.1, pos.z))
	player.obstacles.append(Vector3(pos.x + 12, 2.0, pos.z))
	p.cube_ready.connect(func(kind: String, value: float, at: Vector3, golden: bool) -> void: _on_cube(st, kind, value, at, golden))
	p.stomped.connect(func() -> void:
		if _flat_dist(player.position, pos) < 14.0:
			_shake = maxf(_shake, 0.12))


func _add_belt(st: Dictionary) -> void:
	var b := Belt.new()
	var pos: Vector3 = st["press"].position
	b.position = pos + Vector3(6, 0, 0)
	b.arrived.connect(func(cube: Item) -> void: _on_belt(st, cube))
	add_child(b)
	st["belt"] = b
	player.boxes.append(Rect2(pos.x + 2.2, pos.z - 1.4, 8.4, 2.8))


## Außenposten der fernen Gebiete: Presse und Verkauf mit fertigem Förderband.
func _open_post(zone: int) -> void:
	if not Game.ZONES[zone]["post"]:
		return
	var r: Rect2 = Game.ZONES[zone]["rect"]
	_add_station(zone, Vector3(r.position.x + 6.5, 0, -6))
	_add_belt(stations[-1])


func station_near(pos: Vector3) -> Dictionary:
	var best := stations[0]
	for st in stations:
		if _flat_dist(st["press"].position, pos) < _flat_dist(best["press"].position, pos):
			best = st
	return best


func _make_effects() -> void:
	_burst = CPUParticles3D.new()
	_burst.emitting = false
	_burst.one_shot = true
	_burst.amount = 60
	_burst.lifetime = 0.8
	_burst.explosiveness = 1.0
	_burst.direction = Vector3.UP
	_burst.spread = 80.0
	_burst.initial_velocity_min = 4.0
	_burst.initial_velocity_max = 13.0
	_burst.gravity = Vector3(0, -20, 0)
	_burst.mesh = Shapes.box(Vector3(0.09, 0.09, 0.09))
	_burst.mesh.material = Shapes.mat(Color(1.0, 0.6, 0.15), 0, 0.5, 4.0)
	add_child(_burst)
	_pulse_mat = StandardMaterial3D.new()
	_pulse_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pulse_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pulse_ring = Shapes.add(self, Shapes.torus(0.93, 1.0), _pulse_mat)
	(_pulse_ring.mesh as TorusMesh).rings = 64
	_pulse_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pulse_ring.visible = false


func _unhandled_input(event: InputEvent) -> void:
	var m := event as InputEventMouseButton
	if m and m.pressed and not (Mobile.on and m.device == InputEvent.DEVICE_ID_EMULATION):
		if m.button_index == MOUSE_BUTTON_LEFT:
			player.mouse_drive = true
		elif m.button_index == MOUSE_BUTTON_RIGHT:
			use_pulse()
	var j := event as InputEventJoypadButton
	if j and j.pressed:
		if j.button_index == JOY_BUTTON_A or j.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			use_turbo()
		elif j.button_index == JOY_BUTTON_B or j.button_index == JOY_BUTTON_LEFT_SHOULDER:
			use_pulse()
	var k := event as InputEventKey
	if k and k.pressed and not k.echo:
		if k.physical_keycode == KEY_SPACE:
			use_turbo()
		elif k.physical_keycode == KEY_E:
			use_pulse()


func _process(delta: float) -> void:
	if player.mouse_drive and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		player.mouse_drive = false
	combo_left -= delta
	if combo_left <= 0.0:
		combo = 0
	turbo_wait = maxf(0.0, turbo_wait - delta)
	pulse_wait = maxf(0.0, pulse_wait - delta)
	_spawn_tick(delta)
	_items_tick(delta)
	_wreck_tick(delta)
	_load_tick(delta)
	for st in stations:
		st["press"].update_zone(player.position, delta)
		st["shop"].update_zone(player.position, delta)
		st["shop"].tick(delta)
		if st["belt"]:
			st["belt"].tick(delta)
	var near := station_near(player.position)
	_press_tick(near["press"], delta)
	_shop_tick(near["shop"], delta)
	rocket.tick(player.position, delta)
	garage.tick(player.position, delta)
	if Game.perk("auto_pulse") > 0 and player.velocity.length() > 1.0:
		use_pulse(false)
	for g in gates:
		g.tick(player.position, delta)
	for d in drones:
		d.tick(delta)
	_event_step(delta)
	_effects_tick(delta)
	_camera_tick(delta)
	_income_time += delta
	if _income_time >= 1.0:
		income = lerpf(income, _income_acc / _income_time, 0.12)
		_income_acc = 0.0
		Game.income_rate = income
		_income_time = 0.0
	hud.refresh(delta)


# ---------------------------------------------------------------- Fähigkeiten
func use_turbo() -> void:
	if Game.lv("turbo") == 0 or turbo_wait > 0.0:
		return
	turbo_wait = Game.turbo_cooldown()
	player.dash = 0.55
	player.stun = 0.0
	Sfx.play("turbo", 1.0, -6)


## Zieht alles im dreifachen Umkreis an und überlädt dabei die Ladefläche.
func use_pulse(by_hand := true) -> void:
	if Game.lv("pulse") == 0 or pulse_wait > 0.0:
		return
	if station_near(player.position)["press"].active: # sonst bräuchte man die Presse nie zu verlassen
		if by_hand:
			Sfx.play("full", 1.0, -10)
			_popup("Die Presse stört den Puls", player.position + Vector3.UP * 3.0, Color(1.0, 0.6, 0.45), 80)
		return
	if player.cargo.size() + player.incoming >= Game.capacity(): # überladen geht, aber nur aus einer nicht vollen Fuhre
		if by_hand:
			Sfx.play("full", 1.0, -10)
			_popup("Voll! Erst zur Presse", player.position + Vector3.UP * 3.0, Color(1.0, 0.6, 0.45), 80)
		return
	pulse_wait = Game.pulse_cooldown()
	Sfx.play("pulse", 1.0, -4)
	_shake = maxf(_shake, 0.2)
	_pulse_t = 0.0
	var reach := Game.magnet_range() * 3.0
	var found: Array[Item] = []
	for it in items:
		if it.state == Item.State.GROUND and _flat_dist(it.position, player.position) < reach:
			found.append(it)
	found.sort_custom(func(a: Item, b: Item) -> bool: return _worth(a) > _worth(b))
	for it in found.slice(0, int(Game.capacity() * Game.OVER_MAX) - player.cargo.size() - player.incoming):
		_attract(it)


func _worth(it: Item) -> float:
	return it.value * (100.0 if it.golden or it.is_cube() else 1.0)


## Überladung hält nur kurz, dann rutscht das Billigste wieder herunter. Dazu läuft die Lieferserie ab.
func _load_tick(delta: float) -> void:
	series_left = maxf(0.0, series_left - delta)
	if series_left <= 0.0:
		series = 0
	var extra := player.cargo.size() - Game.capacity()
	if extra <= 0:
		over_left = Game.OVER_TIME
		return
	var st := station_near(player.position)
	if st["press"].active or st["shop"].active: # beim Abladen drängelt niemand
		return
	var before := over_left
	over_left -= delta
	if before == Game.OVER_TIME:
		Sfx.play("full", 1.3, -10)
	elif over_left < 4.0 and ceilf(before) != ceilf(over_left):
		Sfx.play("full", 1.6, -14)
	if over_left > 0.0:
		return
	over_left = Game.OVER_TIME
	var order_by := player.cargo.duplicate()
	order_by.sort_custom(func(a: Item, b: Item) -> bool: return _worth(a) < _worth(b))
	for it: Item in order_by.slice(0, extra):
		player.cargo.erase(it)
		_drop(it)
	Sfx.play("crash", 1.5, -10)
	_shake = maxf(_shake, 0.2)
	_popup("%d Teile verloren" % extra, player.position + Vector3.UP * 3.4, Color(1.0, 0.6, 0.45), 100)


func _drop(it: Item) -> void:
	it.reparent(self)
	it.state = Item.State.FALLING
	it.zone = -1
	it.claimed = false
	var a := randf() * TAU
	it.vel = Vector3(cos(a), 0, sin(a)) * randf_range(1.0, 3.5) + Vector3.UP * randf_range(2.0, 5.0)
	items.append(it)


func series_bonus() -> float:
	return Game.SERIES_BONUS * series


## Eine Fuhre zählt ab halber Ladung, erst mit dem Magnetfahrzeug und einmal je Besuch.
func _count_delivery() -> void:
	var loose := 0
	for it in player.cargo:
		loose += int(not it.is_cube())
	if Game.vehicle < Game.MAGNET or loose < Game.capacity() / 2:
		return
	series = mini(series + 1, Game.SERIES_MAX)
	series_left = Game.SERIES_TIME
	Sfx.play("event", 0.9 + 0.06 * series, -12)
	_popup("Serie %d! Ladung +%d %%" % [series, roundi(series_bonus() * 100)], player.position + Vector3.UP * 3.6, Color(0.55, 0.9, 1.0), 90)
	if series == 1 and not _series_told:
		_series_told = true
		hud.toast("Lieferserie: Bring innerhalb von 60 s die nächste halbvolle Fuhre zur Presse, dann steigt ihr Wert.")


# ---------------------------------------------------------------- Schrott
func _spawn_tick(delta: float) -> void:
	if Mobile.on: # Nachzählen reicht auf dem Handy fünfmal pro Sekunde
		_spawn_wait += delta
		if _spawn_wait < 0.2:
			return
		delta = _spawn_wait
		_spawn_wait = 0.0
	var counts: Array[int] = []
	counts.resize(Game.ZONES.size())
	var here := current_zone()
	for it in items:
		if it.zone >= 0:
			counts[it.zone] += 1
	var lv := Game.total_levels()
	for z in Game.ZONES.size():
		if not Game.zones_open[z]:
			continue
		_spawn[z] = minf(_spawn[z] + delta * (3.0 + 0.3 * lv), 20.0 if Mobile.on else 6.0) # Handy zählt seltener nach
		while _spawn[z] >= 1.0:
			_spawn[z] -= 1.0
			if counts[z] < (mini(85 + lv, 130) if z == here else 75):
				counts[z] += 1
				_spawn_scrap(z, _free_spot(z), true)


func _fill_zone(z: int) -> void:
	for i in 75:
		_spawn_scrap(z, _free_spot(z), false)
	for i in int(Game.ZONES[z]["wrecks"]):
		var w := Wreck.new()
		w.position = _free_spot(z, 4.5)
		add_child(w)
		w.setup(z)
		wrecks.append(w)


func _free_spot(z: int, gap := 0.0) -> Vector3:
	var r: Rect2 = Game.ZONES[z]["rect"]
	var pos := Vector3.ZERO
	for attempt in 30:
		pos = Vector3(randf_range(r.position.x + 1, r.end.x - 1), 0, randf_range(r.position.y + 1, r.end.y - 1))
		if _near_station(pos, gap) or gap == 0.0 and _near_press(pos):
			continue
		if gap > 0.0 and (absf(pos.z) < 4.0 and (absf(absf(pos.x) - 20.6) < 7.0 or absf(absf(pos.x) - 53.6) < 7.0) or _flat_dist(pos, player.position) < 5.0):
			continue
		var clear := true
		for w in wrecks:
			if _flat_dist(pos, w.position) < w.radius + 0.6 + gap:
				clear = false
				break
		if clear:
			break
	return pos


## Rund um die Pressen fällt nichts herunter, sonst könnte man dort stehen bleiben. Wächst mit dem Magneten.
func _near_press(pos: Vector3) -> bool:
	var keep := clampf(Game.magnet_range() + 5.0, 6.0, 12.0)
	for st in stations:
		if _flat_dist(pos, st["press"].position) < keep:
			return true
	return false


## Aus dem Menü, falls man doch einmal feststeckt: zurück in die Mitte des Gebiets.
func reset_position() -> void:
	var c := (Game.ZONES[current_zone()]["rect"] as Rect2).get_center()
	player.position = Vector3(c.x, 0, 3.0)
	player.velocity = Vector3.ZERO
	player.dash = 0.0
	player.stun = 0.0
	player.keep_inside()


func _near_station(pos: Vector3, gap: float) -> bool:
	if _flat_dist(pos, rocket.position) < 4.2 + gap * 0.7:
		return true
	if garage.visible and _flat_dist(pos, Garage.SPOT) < 3.4 + gap:
		return true
	for st in stations:
		var p: Vector3 = st["press"].position
		if _flat_dist(pos, p) < 4.4 + gap or _flat_dist(pos, p + Vector3(12, 0, 0)) < 4.2 + gap:
			return true
		if Rect2(p.x + 2, p.z - 1.2, 8, 2.4).grow(gap * 0.5).has_point(Vector2(pos.x, pos.z)):
			return true
	return false


func _roll_kind(z: int) -> String:
	var table: Dictionary = Game.ZONES[z]["scrap"]
	var total := 0.0
	for k: String in table:
		total += table[k]
	var roll := randf() * total
	for k: String in table:
		roll -= table[k]
		if roll <= 0.0:
			return k
	return table.keys()[0]


func _spawn_scrap(z: int, pos: Vector3, from_sky: bool, force_gold := false) -> Item:
	var kind := _roll_kind(z)
	var golden := force_gold or randf() < Game.gold_chance()
	var it := Item.create(kind, Game.SCRAP[kind]["value"] * (Game.gold_mult() if golden else 1.0), golden)
	it.zone = z
	it.position = pos + Vector3.UP * (randf_range(9, 13) if from_sky else 0.4)
	it.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	add_child(it)
	items.append(it)
	return it


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _attract(it: Item) -> void:
	it.state = Item.State.FLYING
	ItemBatch.dirty = true
	it.fly_time = 0.0
	it.vel = Vector3(randf_range(-1.5, 1.5), randf_range(3.0, 5.0), randf_range(-1.5, 1.5))
	player.incoming += 1


## Handy: Teile, die weit weg am Boden liegen, ruhen. Zehnmal pro Sekunde wird neu sortiert.
func _awake_items(delta: float, hand: Vector3, reach: float) -> Array[Item]:
	_sort_wait -= delta
	if _sort_wait > 0.0 and not ItemBatch.dirty:
		return _awake
	_sort_wait = 0.1
	ItemBatch.dirty = false
	_awake.clear()
	var resting: Array[Item] = []
	for it in items:
		if it.state == Item.State.GROUND and (absf(it.position.x - hand.x) > reach + 4.0 or absf(it.position.z - hand.z) > reach + 4.0):
			resting.append(it)
		else:
			_awake.append(it)
			ItemBatch.moving[it] = true
	_batch.rest(resting)
	return _awake


func _items_tick(delta: float) -> void:
	var reach := Game.magnet_range()
	var target := player.magnet_pos()
	var blocked := false
	var hand := player.pick_pos()
	var gap: float = Game.VEHICLES[Game.vehicle]["pick"]
	_pick = maxf(0.0, _pick - delta)
	var list := _awake_items(delta, hand, reach) if Mobile.on else items
	for i in range(list.size() - 1, -1, -1):
		var it := list[i]
		match it.state:
			Item.State.FALLING:
				it.fall(delta)
			Item.State.GROUND:
				if it.golden:
					it.rotation.y += delta * 2.0
				if absf(it.position.x - hand.x) < reach and _flat_dist(it.position, hand) < reach:
					if player.free_slots() > 0:
						if _pick <= 0.0:
							_attract(it)
							_pick = gap
					elif not it.is_cube():
						blocked = true
			Item.State.FLYING:
				it.fly_time += delta
				var to := target - it.position
				var spd := 5.0 + 60.0 * it.fly_time
				it.vel = it.vel.lerp(to.normalized() * spd, minf(1.0, delta * 14.0))
				it.position += it.vel * delta
				it.rotation += it.spin * delta * 2.0
				if to.length() < maxf(0.55, spd * delta * 1.5) or it.fly_time > 1.5:
					list.remove_at(i)
					if Mobile.on:
						items.erase(it)
					player.incoming -= 1
					_collect(it)
	if blocked and not _full_warned:
		_full_warned = true
		Sfx.play("full", 1.0, -10)
	if player.free_slots() > 0:
		_full_warned = false


func _collect(it: Item) -> void:
	player.add_item(it)
	if it.is_cube():
		Sfx.play("clink", 0.6, -8)
		_tutorial(2)
		return
	combo += 1
	combo_left = Game.COMBO_WINDOW
	Game.count_max("combo", combo)
	it.value *= 1.0 + 0.02 * mini(combo, Game.combo_cap())
	# Tonhöhe steigt mit der Combo
	Sfx.play("clink", 0.85 + 0.025 * mini(combo, 40) + randf_range(-0.02, 0.02), -11)
	if it.golden:
		gold_found += 1
		Game.count("gold")
		Sfx.play("gold", 1.0, -5)
		_shake = maxf(_shake, 0.12)
		_popup("GOLD!", player.position + Vector3.UP * 3.0, Color(1, 0.8, 0.2), 110)
	if player.cargo.size() >= mini(8, Game.capacity()):
		_tutorial(0)


# ---------------------------------------------------------------- Wracks
func _wreck_tick(delta: float) -> void:
	_heavy_wait = maxf(0.0, _heavy_wait - delta)
	for w in wrecks:
		var near := _flat_dist(w.position, player.position)
		if w.tick(delta):
			if near < 16.0:
				Sfx.play("thump", 0.8, -8)
				_shake = maxf(_shake, 0.15)
		if not w.alive or near > w.radius + 1.25:
			continue
		var away := player.position - w.position
		away.y = 0
		away = away.normalized() if away.length() > 0.01 else Vector3.RIGHT
		var ramming := player.velocity.dot(-away) > 2.0
		player.position += away * (w.radius + 1.25 - near)
		player.keep_inside()
		if Game.vehicle < 2 or player.lifted:
			player.slide(away, delta)
		if not ramming or w.hit_wait > 0.0:
			continue
		if Game.vehicle >= Game.MAGNET:
			_ram(w, away)
		elif Game.vehicle == 2 and not w.vault and player.lifted == null:
			_lift(w)
		elif _heavy_wait <= 0.0:
			_heavy_wait = 2.5
			Sfx.play("full", 0.8, -12)
			_popup("Gabel ist belegt" if player.lifted else "Viel zu schwer!", w.position + Vector3.UP * 2.6, Color(1.0, 0.7, 0.5), 70)


## Der Gabelstapler nimmt das ganze Wrack mit.
func _lift(w: Wreck) -> void:
	w.carried = true
	w.alive = false
	w._bar.visible = false
	player.lifted = w
	Sfx.play("thump", 1.3, -7)
	_popup("Ab in die Presse!", w.position + Vector3.UP * 2.8, Color(1.0, 0.85, 0.4), 80)


## Die Presse zerlegt das Wrack, alle Teile landen direkt in ihrem Vorrat.
func _press_wreck(target: ScrapPress) -> void:
	var w := player.lifted
	player.lifted = null
	var tw := create_tween()
	tw.tween_property(w, "global_position", target.global_position + Vector3(0, 0.9, 0), 0.35).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void:
		wrecks_smashed += 1
		Game.count("wrecks")
		_tutorial(5)
		Sfx.play("crash", randf_range(0.9, 1.05), -3)
		_shake = maxf(_shake, 0.35)
		_burst.global_position = w.global_position + Vector3.UP * 0.6
		_burst.restart()
		_popup("Zerlegt!", target.position + Vector3.UP * 4.2, Color(1.0, 0.85, 0.4), 110)
		w.position = _free_spot(w.zone, 4.5)
		w.carried = false
		w.hit(w.hp))
	for i in int(Game.ZONES[w.zone]["wreck_loot"]):
		var kind := _roll_kind(w.zone)
		tw.tween_interval(0.06)
		tw.tween_callback(func() -> void: target.insert(kind, Game.SCRAP[kind]["value"]))


func _ram(w: Wreck, away: Vector3) -> void:
	w.hit_wait = 0.2
	var turbo := player.dash > 0.0
	var dmg := Game.ram_damage() * (3.0 if turbo else 1.0)
	var dead := w.hit(dmg)
	_popup("-" + Game.format_number(dmg), w.position + Vector3.UP * 2.6, Color(1.0, 0.55, 0.3), 90 if turbo else 64)
	_burst.global_position = w.position + away * w.radius + Vector3.UP * 0.8
	_burst.restart()
	if not dead:
		player.velocity = away * (6.0 if turbo else 4.5)
		player.stun = 0.16
		player.dash = 0.0
		Sfx.play("hit", randf_range(0.85, 1.1), -5)
		_shake = maxf(_shake, 0.16)
		_scatter(w, 1)
		return
	_smash(w)


func _smash(w: Wreck) -> void:
	if w.vault:
		_crack_vault(w)
		return
	wrecks_smashed += 1
	Game.count("wrecks")
	_tutorial(5)
	Sfx.play("crash", randf_range(0.9, 1.05), -2)
	_shake = maxf(_shake, 0.42)
	_scatter(w, Game.ZONES[w.zone]["wreck_loot"])
	var from := w.position
	w.position = _free_spot(w.zone, 4.5)
	if Game.perk("chain") > 0:
		get_tree().create_timer(0.18, false).timeout.connect(func() -> void: _chain(from))


## Kettenreaktion: Trümmer treffen die Nachbarn und können sie ebenfalls zerlegen.
func _chain(from: Vector3) -> void:
	var power := Game.perk("chain")
	for w in wrecks:
		if w.alive and not w.vault and _flat_dist(w.position, from) < 9.0 * power:
			var dmg := Game.ram_damage() * 4.0 * power
			_popup("-" + Game.format_number(dmg), w.position + Vector3.UP * 2.6, Color(1.0, 0.75, 0.3), 80)
			if w.hit(dmg):
				_smash(w)


func _crack_vault(w: Wreck) -> void:
	Game.count("vaults")
	var best := 0
	for z in Game.ZONES.size():
		if Game.zones_open[z]:
			best = z
	var top: String = Game.ZONES[best]["scrap"].keys()[-1]
	var gain := maxf(income * 45.0, Game.cube_value(top) * 4.0 * Game.income_mult())
	Game.earn(gain)
	Sfx.play("crash", 0.8, -3)
	Sfx.play("gold", 0.9, -3)
	_shake = maxf(_shake, 0.5)
	_popup("Tresor geknackt! +" + Game.format_money(gain), w.position + Vector3.UP * 3.0, Color(1.0, 0.85, 0.3), 120)
	for i in 6:
		var it := _spawn_scrap(w.zone, w.position, false, true)
		it.zone = -1
		var a := i * TAU / 6.0
		it.vel = Vector3(cos(a) * 3.0, 8.0, sin(a) * 3.0)
	event_left = minf(event_left, 0.01)


func _remove_vault() -> void:
	if _vault:
		wrecks.erase(_vault)
		_vault.queue_free()
		_vault = null


func _scatter(w: Wreck, count: int) -> void:
	for i in count:
		var it := _spawn_scrap(w.zone, w.position, false, randf() < 0.03)
		it.zone = -1 # Beute zählt nicht gegen den Nachschub
		var a := randf() * TAU
		it.position = w.position + Vector3(cos(a) * 0.6, 1.2, sin(a) * 0.6)
		it.vel = Vector3(cos(a), 0, sin(a)) * randf_range(1.5, 5.0) + Vector3.UP * randf_range(5, 10)


# ---------------------------------------------------------------- Presse und Verkauf
func feed_press(target: ScrapPress, it: Item, height: float) -> void:
	var v := it.value
	var kind := it.kind
	var golden := it.golden
	it.reparent(self)
	it.toss_to(target.hopper(), height, 0.28, func() -> void: target.insert(kind, v, golden))


func _press_tick(target: ScrapPress, delta: float) -> void:
	if target.active and player.lifted:
		_press_wreck(target)
	if not target.active:
		_unloading = false
	elif not _unloading and player.has_kind(false):
		_unloading = true
		_count_delivery()
	if target.active and player.has_kind(false):
		_feed -= delta
		while _feed <= 0.0 and player.has_kind(false):
			_feed += maxf(0.012, 0.07 - 0.0015 * player.cargo.size())
			var it := player.take(false)
			it.value *= 1.0 + series_bonus()
			feed_press(target, it, 2.0)
			_tutorial(1)
	else:
		_feed = 0.0
	for st in stations:
		st["press"].tick(delta)


func _on_cube(st: Dictionary, kind: String, value: float, pos: Vector3, golden: bool) -> void:
	cubes_made += 1
	var cube := Item.create(kind, value, golden, true)
	if st["belt"]:
		st["belt"].put(cube)
		return
	cube.position = pos
	cube.vel = Vector3(randf_range(2.6, 4.2), randf_range(3.5, 5.0), randf_range(-1.3, 1.8))
	add_child(cube)
	items.append(cube)


func _sell_cube(at: Shop, kind: String, value: float, golden: bool) -> float:
	var gain := value * Game.income_mult()
	Game.earn(gain)
	_income_acc += gain
	at.pop()
	if golden and _flat_dist(player.position, at.position) < 14.0:
		Sfx.play("gold", 1.1, -7)
		_popup("Gold-Würfel +" + Game.format_money(gain), at.position + Vector3(randf_range(-1.5, 1.5), 3.4, 1.5), Color(1.0, 0.8, 0.2), 100)
	Game.count("cubes")
	_tutorial(3)
	if order["kind"] == kind:
		order["have"] += 1
		if order["have"] >= order["need"]:
			_finish_order()
	return gain


func _shop_tick(at: Shop, delta: float) -> void:
	if not at.active:
		_raw_warned = false
	elif player.has_kind(false) and not player.has_kind(true) and _sell_streak == 0 and not _raw_warned:
		_raw_warned = true
		Sfx.play("full", 1.0, -10)
		_popup("Erst pressen!", at.position + Vector3.UP * 5.4, Color(1.0, 0.6, 0.45), 90)
	if at.active and player.has_kind(true):
		_sell -= delta
		while _sell <= 0.0 and player.has_kind(true):
			_sell += maxf(0.03, 0.11 - 0.004 * _sell_streak)
			var it := player.take(true)
			var kind := it.kind
			var value := it.value
			var golden := it.golden
			var streak := _sell_streak
			var last := not player.has_kind(true)
			_sell_streak += 1
			_raw_warned = true
			it.reparent(self)
			it.toss_to(at.counter(), 1.6, 0.25, func() -> void:
				_sell_sum += _sell_cube(at, kind, value, golden)
				Sfx.play("cash", 0.8 + 0.03 * mini(streak, 35), -12)
				if last:
					_shake = maxf(_shake, 0.1)
					_popup("+" + Game.format_money(_sell_sum), at.position + Vector3.UP * 5.4, Color(0.6, 1.0, 0.5), 120)
					_sell_sum = 0.0
					_sell_streak = 0)
	else:
		_sell = 0.0


func _on_belt(st: Dictionary, cube: Item) -> void:
	_sell_cube(st["shop"], cube.kind, cube.value, cube.golden)
	if _flat_dist(player.position, st["shop"].position) < 14.0:
		Sfx.play("cash", randf_range(0.9, 1.1), -18)
	cube.queue_free()


# ---------------------------------------------------------------- Aufträge
func _new_order() -> void:
	if Game.reputation == 0:
		_set_order("can", 3)
		return
	var best := 0
	for z in Game.ZONES.size():
		if Game.zones_open[z]:
			best = z
	# meist aus dem besten Gebiet, manchmal aus einem alten
	var z := best if randf() < 0.65 else randi() % (best + 1)
	if not Game.zones_open[z]:
		z = 0
	var table: Dictionary = Game.ZONES[z]["scrap"]
	var kind: String = table.keys().pick_random()
	var need := 3 + mini(Game.reputation / 2, 9) + randi() % 3
	if table[kind] < 20.0:
		need = maxi(2, need / 3)
	_set_order(kind, need)


func _set_order(kind: String, need: int) -> void:
	order = {"kind": kind, "need": need, "have": 0, "reward": Game.cube_value(kind) * need * 1.5 * Game.income_mult() / Game.price_boost}


func _finish_order() -> void:
	Game.earn(order["reward"])
	var rank := Game.rep_rank()
	Game.reputation += 1
	if Game.rep_rank() > rank:
		Sfx.play("gold", 0.8, -4)
		hud.toast("Ruf-Rang %d! Alle Verkäufe bringen jetzt die Hälfte mehr" % Game.rep_rank())
	Game.count("orders")
	Sfx.play("upgrade", 1.25, -5)
	_shake = maxf(_shake, 0.15)
	_popup("Auftrag erledigt! +" + Game.format_money(order["reward"]), player.position + Vector3.UP * 4.5, Color(1.0, 0.9, 0.4), 90)
	_new_order()


# ---------------------------------------------------------------- Ereignisse
func current_zone() -> int:
	for z in range(1, Game.ZONES.size()):
		if Game.zones_open[z] and (Game.ZONES[z]["rect"] as Rect2).has_point(Vector2(player.position.x, player.position.z)):
			return z
	return 0


func _event_step(delta: float) -> void:
	if event_left > 0.0:
		event_left -= delta
		if _event_kind == "gold":
			_event_tick -= delta
			if _event_tick <= 0.0:
				_event_tick = 0.9
				_spawn_scrap(current_zone(), _near_player(), true, true).zone = -1
		if event_left <= 0.0:
			Game.price_boost = 1.0
			event_name = ""
			_remove_vault()
		return
	_event_wait -= delta
	if _event_wait > 0.0:
		return
	_event_wait = randf_range(40, 60)
	_event_kind = (["gold", "truck", "boom"] if Game.lv("ram") < 3 else ["gold", "truck", "boom", "vault", "vault"]).pick_random() if forced_event == "" else forced_event
	Sfx.play("event", 1.0, -6)
	match _event_kind:
		"gold":
			event_name = "Goldregen!"
			event_left = 12.0
			_event_tick = 0.0
		"truck":
			event_name = "Schrottlieferung!"
			event_left = 6.0
			var at := _near_player()
			for i in 34:
				var off := Vector3(randfn(0, 1.1), i * 0.35, randfn(0, 1.1))
				_spawn_scrap(current_zone(), at + off, true).zone = -1
		"vault":
			event_name = "Tresor gelandet! Ramm ihn auf"
			event_left = 25.0
			_vault = Wreck.new()
			_vault.vault = true
			_vault.position = _near_player()
			for attempt in 20:
				if not _near_station(_vault.position, 0.5) and _flat_dist(_vault.position, player.position) > 3.5:
					break
				_vault.position = _near_player()
			add_child(_vault)
			_vault.setup(current_zone())
			wrecks.append(_vault)
		"boom":
			event_name = "Preisrausch! Alles doppelt"
			event_left = 25.0
			Game.price_boost = 2.0


func _near_player() -> Vector3:
	var r: Rect2 = Game.ZONES[current_zone()]["rect"]
	for attempt in 12:
		var a := randf() * TAU
		var p := player.position + Vector3(cos(a), 0, sin(a)) * randf_range(4, 8)
		p = Vector3(clampf(p.x, r.position.x + 1.5, r.end.x - 1.5), 0, clampf(p.z, r.position.y + 1.5, r.end.y - 1.5))
		if not _near_press(p):
			return p
	return _free_spot(current_zone())


# ---------------------------------------------------------------- Ausbau
func _on_upgrade(id: String) -> void:
	_shake = maxf(_shake, 0.1)
	var star: bool = Game.lv(id) % Game.STAR == 0 and Game.STAR_IDS.has(id)
	if star:
		Sfx.play("gold", 0.8, -4)
	_popup(Game.UPGRADES[id]["name"] + (" ★ Sprung!" if star else " +"), player.position + Vector3.UP * (2.6 + 0.5 * (Game.ORDER.find(id) % 5)), Color(1.0, 0.85, 0.3) if star else Color(0.5, 0.9, 1.0), 110 if star else 90)
	_sync_machines()


func _on_vehicle() -> void:
	if player.lifted:
		player.lifted.position = _free_spot(player.lifted.zone, 4.5)
		player.lifted.arrive()
		player.lifted = null
	player.set_vehicle()
	garage.refresh()
	_tutorial(4)
	Sfx.play("upgrade", 0.8, -3)
	Sfx.play("gold", 0.9, -5)
	_shake = maxf(_shake, 0.35)
	_burst.global_position = player.position + Vector3.UP
	_burst.restart()
	_popup(Game.VEHICLES[Game.vehicle]["name"] + "!", player.position + Vector3.UP * 4.0, Color(1.0, 0.85, 0.3), 140)
	if Game.vehicle < Game.MAGNET:
		return
	# Großer Moment: Der neue Magnet zieht einmal alles in der Nähe an
	player.obstacles.erase(Garage.BLOCK)
	Sfx.play("pulse", 0.8, -2)
	_pulse_t = 0.0
	for it in items:
		if it.state == Item.State.GROUND and _flat_dist(it.position, player.position) < 9.0:
			_attract(it)


func _sync_machines() -> void:
	while drones.size() < Game.lv("drones"):
		var d := Drone.new()
		d.main = self
		d.index = drones.size()
		d.position = press.position + Vector3(0, 7, 2)
		add_child(d)
		drones.append(d)
	if Game.lv("belt") > 0 and belt == null:
		_add_belt(stations[0])
		belt = stations[0]["belt"]
		# Würfel, die noch auf dem Boden liegen, kommen mit aufs Band
		for i in range(items.size() - 1, -1, -1):
			var it := items[i]
			if it.is_cube() and it.state != Item.State.FLYING:
				items.remove_at(i)
				remove_child(it)
				it.rotation = Vector3.ZERO
				belt.put(it)


func _update_areas() -> void:
	player.areas.clear()
	for i in Game.ZONES.size():
		if Game.zones_open[i]:
			player.areas.append(Game.ZONES[i]["rect"])
			if i > 0:
				player.areas.append(Rect2(Game.ZONES[i]["gate"] - 2.7, -1.7, 5.4, 3.4))


func _on_zone(i: int) -> void:
	gates[i - 1].open()
	_open_post(i)
	_fill_zone(i)
	_update_areas()
	_shake = 0.4
	Sfx.play("upgrade", 0.75, -3)
	_popup(Game.ZONES[i]["name"] + " eröffnet!", player.position + Vector3.UP * 4.0, Color(1.0, 0.85, 0.3), 130)
	_new_order()


func _on_milestone(text: String) -> void:
	Sfx.play("upgrade", 1.5, -7)
	hud.toast("Meilenstein: %s   +%d %% Einkommen" % [text, roundi(Game.MILESTONE_BONUS * 100)])


func _on_launched() -> void:
	_shake = 0.5
	hud.show_ending()


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## Nächstes lohnendes Teil aus einer Stichprobe; jede Drohne hat ein Stammgebiet.
func find_for_drone(from: Vector3, index: int) -> Item:
	if items.is_empty():
		return null
	var open: Array[int] = []
	for z in Game.ZONES.size():
		if Game.zones_open[z]:
			open.append(z)
	var home: Rect2 = Game.ZONES[open[open.size() - 1 - index % open.size()]]["rect"]
	var best: Item = null
	var best_score := 0.0
	for n in 40:
		var it: Item = items.pick_random()
		if it.state != Item.State.GROUND or it.claimed or it.is_cube() or not home.has_point(Vector2(it.position.x, it.position.z)):
			continue
		var score := sqrt(it.value) / (3.0 + _flat_dist(it.position, from))
		if score > best_score:
			best_score = score
			best = it
	return best


## Schaltet den nächsten Tipp frei; wer schon weiter ist, überspringt ältere.
func _tutorial(step: int) -> void:
	if step >= Game.tutorial_step:
		Game.tutorial_step = step + 1


# ---------------------------------------------------------------- Effekte
func _popup(text: String, pos: Vector3, color: Color, size: int) -> void:
	var l := Shapes.label(self, text, pos, size, color)
	l.scale = Vector3.ONE * 0.3
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:y", pos.y + 1.6, 1.1).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.3)
	tw.tween_callback(l.queue_free)


func _effects_tick(delta: float) -> void:
	_pulse_t += delta * 2.2
	_pulse_ring.visible = _pulse_t < 1.0
	if _pulse_ring.visible:
		var r := Game.magnet_range() * 3.0 * (1.0 - _pulse_t)
		_pulse_ring.position = player.position + Vector3.UP * 0.3
		_pulse_ring.scale = Vector3(r + 0.1, 1.0, r + 0.1)
		_pulse_mat.albedo_color = Color(0.5, 0.9, 1.0, 0.8 * _pulse_t + 0.2)


## Handyversion: Bildausschnitt für hochkant oder quer.
func frame_for(size: Vector2) -> void:
	if _cam == null:
		return
	_cam.h_offset = 0.0
	_cam.keep_aspect = Camera3D.KEEP_WIDTH if Mobile.portrait(size) else Camera3D.KEEP_HEIGHT
	_fov = 23.0 if Mobile.portrait(size) else 27.0
	_cam.fov = _fov


func _camera_tick(delta: float) -> void:
	_focus = _focus.lerp(player.position + player.velocity * 0.18, 1.0 - exp(-5.0 * delta))
	if _shake > _felt + 0.03: # jeder neue Stoß ist auch im Controller zu spüren
		Pad.shake(_shake)
	_shake = move_toward(_shake, 0.0, delta * 0.8)
	_felt = _shake
	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake
	_zoom = lerpf(_zoom, float(Game.VEHICLES[Game.vehicle]["zoom"]), 1.0 - exp(-2.0 * delta))
	var zoom := _zoom + 0.012 * Game.lv("range")
	# An der Rakete geht die Kamera zurück, damit sie ganz ins Bild passt
	var near := 1.0 if rocket.flying() else clampf((9.0 - _flat_dist(player.position, rocket.zone_center())) / 5.0, 0.0, 1.0)
	_rocket_view = lerpf(_rocket_view, near, 1.0 - exp(-2.5 * delta))
	var look := _focus.lerp(rocket.position + Vector3(0, 4.5 + rocket.height() * 0.8, 2.0), _rocket_view * 0.85)
	_cam.position = look + CAM_OFFSET * (zoom + 0.35 * _rocket_view) + jitter
	_cam.fov = lerpf(_cam.fov, _fov * (1.1 if player.dash > 0.0 else 1.0), 1.0 - exp(-8.0 * delta))
