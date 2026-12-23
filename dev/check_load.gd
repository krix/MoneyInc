extends Node
## Überladen, Lieferserie, Ruf-Ränge und Start mit dem Magnetfahrzeug: -- --test
var errors := 0
var m: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()

func _ok(good: bool, what: String) -> void:
	print("ok     " if good else "FEHLER ", what)
	errors += int(not good)

func _secs(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _fill(n: int) -> void:
	while m.player.cargo.size() < n:
		var it := Item.create("can", 1.0)
		m.add_child(it)
		m.player.add_item(it)

func _run() -> void:
	get_tree().current_scene = null
	Game.shares = 100
	Game.vehicle = 3
	Game.tutorial_step = 9
	Game.levels["pulse"] = 1
	Game.levels["range"] = 10
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	await _secs(0.6)
	m = get_tree().current_scene
	var p: Node = m.player
	var cap := Game.capacity()
	# Überladen
	p.position = Vector3(12, 0, 9)
	m.use_pulse()
	await _secs(1.7)
	_ok(p.cargo.size() > cap and p.cargo.size() <= cap * 2, "Puls überlädt höchstens doppelt: %d von %d" % [p.cargo.size(), cap])
	_ok(m.over_left < 12.0, "Zeit läuft: %.1f" % m.over_left)
	var worst := INF
	var gold: Item = Item.create("can", 15.0, true)
	m.add_child(gold)
	p.add_item(gold)
	m.pulse_wait = 0.0
	m.use_pulse()
	_ok(m.pulse_wait == 0.0, "Volle Fuhre zündet keinen Puls")
	await _secs(12.0)
	_ok(p.cargo.size() == cap, "Zusatzladung ist weg: %d" % p.cargo.size())
	_ok(p.cargo.has(gold), "Gold bleibt oben")
	await _secs(1.5)
	_ok(p.cargo.size() == cap, "und wird nicht wieder aufgehoben")
	m.pulse_wait = 0.0
	m.use_pulse()
	_ok(m.pulse_wait == 0.0, "Voll heißt voll: erst zur Presse")
	# Lieferserie
	var press: Vector3 = m.stations[0]["press"].position
	var series_before: int = m.series
	p.position = press + Vector3(0, 0, 2.6)
	await _secs(0.1)
	_ok(m.series == series_before + 1, "Volle Fuhre zählt: Serie %d" % m.series)
	await _secs(3.0)
	_ok(m.series == series_before + 1, "Stehenbleiben zählt nicht noch einmal")
	for i in 2:
		p.position = Vector3(-14, 0, 9)
		await _secs(0.1)
		_fill(cap / 2 + 1)
		p.position = press + Vector3(0, 0, 2.6)
		await _secs(0.05)
	_ok(m.series == series_before + 3 and is_equal_approx(m.series_bonus(), 0.1 * m.series), "Drei Fuhren, +%d %%" % roundi(m.series_bonus() * 100))
	await _secs(2.0)
	p.position = Vector3(-14, 0, 9)
	await _secs(0.1)
	m.series_left = 0.1
	await _secs(0.4)
	_ok(m.series == 0, "Zu spät: Serie endet")
	# Ruf
	Game.reputation = 9
	var low := Game.rep_mult()
	m._finish_order()
	_ok(Game.rep_rank() == 1 and Game.rep_mult() > low * 1.5, "Rang 1 bei 10 Aufträgen: %s" % Game.times(Game.rep_mult()))
	Game.reputation = 50
	_ok(Game.rep_rank() == 3 and Game.rep_needed(4) == 70, "Rang 3 bei 50 Aufträgen: %s" % Game.times(Game.rep_mult()))
	# Fuhrpark
	Game.vehicle = 1
	m._on_vehicle()
	for i in 4:
		Game.buy_perk("fleet")
	_ok(Game.vehicle == Game.MAGNET and not m.garage.visible, "Fuhrpark Stufe 4 wirkt sofort")
	Game.run_earned = 1e7
	Game.sell_company()
	_ok(Game.vehicle == Game.MAGNET and Game.is_visible("range"), "Neue Firma beginnt mit dem Magnetfahrzeug")
	_ok(Game.reputation == 0, "Ruf beginnt neu")
	print("LADUNG fehler=", errors)
	get_tree().quit()
