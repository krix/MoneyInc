class_name ScrapPress
extends Station
## Sortiert den Schrott und presst je vier gleiche Teile zu einem Würfel. Gold wird einzeln zu Gold-Würfeln.

signal cube_ready(kind: String, value: float, pos: Vector3, golden: bool)
signal stomped

var stock := {}  ## Material -> Array der Werte
var gold: Array[Dictionary] = [] ## Goldfunde, jeder ergibt einen eigenen Würfel
var _ram: Node3D
var _label: Label3D
var _sparks: CPUParticles3D
var _busy := 0.0
var _cycle := 1.0
var _stomp_done := true
var _batch: Array[Dictionary] = []


func _ready() -> void:
	_ram = Shapes.model(self, "press").find_child("Ram", true, false)
	_label = Shapes.label(self, "PRESSE", Vector3(0, 6.0, 0), 64, Color(0.6, 0.9, 1.0))
	_sparks = CPUParticles3D.new()
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.amount = 40
	_sparks.lifetime = 0.55
	_sparks.explosiveness = 1.0
	_sparks.direction = Vector3.UP
	_sparks.spread = 75.0
	_sparks.initial_velocity_min = 4.0
	_sparks.initial_velocity_max = 9.0
	_sparks.gravity = Vector3(0, -18, 0)
	_sparks.mesh = Shapes.box(Vector3(0.05, 0.05, 0.05))
	_sparks.mesh.material = Shapes.mat(Color(1.0, 0.65, 0.2), 0, 0.5, 5.0)
	_sparks.position = Vector3(0, 0.9, 0)
	add_child(_sparks)
	make_zone(Color(0.25, 0.7, 1.0), 3.6)


func hopper() -> Vector3:
	return global_position + Vector3(0, 1.0, 0)


func insert(kind: String, value: float, golden := false) -> void:
	if golden:
		gold.append({"kind": kind, "value": value})
	else:
		if not stock.has(kind):
			stock[kind] = []
		stock[kind].append(value)
	Sfx.play("drop", randf_range(0.8, 1.2), -16)
	_refresh_label()


func has_work() -> bool:
	if _busy > 0.0 or not gold.is_empty():
		return true
	for k: String in stock:
		if stock[k].size() >= Game.CUBE_SIZE:
			return true
	return false


func _refresh_label() -> void:
	var lines := PackedStringArray()
	var kinds := Game.SCRAP.keys()
	kinds.reverse()
	if not gold.is_empty():
		lines.append("Gold %d" % gold.size())
	for k: String in kinds: # nur die drei wertvollsten, sonst verdeckt die Liste alles
		if lines.size() < 3 and stock.has(k) and not stock[k].is_empty():
			lines.append("%s %d/%d" % [Game.SCRAP[k]["name"], stock[k].size(), Game.CUBE_SIZE])
	_label.text = "PRESSE" if lines.is_empty() else "\n".join(lines)
	_label.font_size = 64 if lines.is_empty() else 44


func tick(delta: float) -> void:
	if _busy > 0.0:
		_busy -= delta
		var t := 1.0 - maxf(_busy, 0.0) / _cycle
		# langsam ansetzen, zuschlagen, zurückfahren
		var y := pow(t / 0.45, 3.0) if t < 0.45 else 1.0 - (t - 0.45) / 0.55
		_ram.position.y = -1.45 * clampf(y, 0.0, 1.0)
		if t >= 0.45 and not _stomp_done:
			_stomp_done = true
			_sparks.restart()
			Sfx.play("thump", randf_range(0.92, 1.08), -6)
			stomped.emit()
			for b in _batch:
				cube_ready.emit(b["kind"], b["value"], global_position + Vector3(1.6, 1.0, 0), b["golden"])
		return
	_batch.clear()
	while _batch.size() < Game.press_batch() and not gold.is_empty():
		var g: Dictionary = gold.pop_front()
		_batch.append({"kind": g["kind"], "value": g["value"] * Game.cube_bonus(), "golden": true})
	# dann wertvollstes Material zuerst
	var kinds := Game.SCRAP.keys()
	kinds.reverse()
	for k: String in kinds:
		while _batch.size() < Game.press_batch() and stock.has(k) and stock[k].size() >= Game.CUBE_SIZE:
			var sum := 0.0
			for i in Game.CUBE_SIZE:
				sum += stock[k].pop_front()
			_batch.append({"kind": k, "value": sum * Game.cube_bonus(), "golden": false})
	if not _batch.is_empty():
		_cycle = Game.press_time()
		_busy = _cycle
		_stomp_done = false
		_refresh_label()
