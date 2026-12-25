class_name Player
extends Node3D
## Die Spielfigur in vier Stufen (zu Fuß, Schubkarre, Gabelstapler, Magnetfahrzeug): Steuerung, Ladung und Stapel.

const SLOT := 0.42
const COLORS: Array[Color] = [Color(0.4, 0.85, 1.0), Color(1.0, 0.62, 0.2)] ## Erkennungsfarbe je Spieler
var split: SplitView           ## nur im Koop
var index := 0                 ## 0 = Spieler 1, 1 = Spieler 2 im Koop
var turbo_wait := 0.0
var pulse_wait := 0.0
var over_left := Game.OVER_TIME ## Restzeit einer überladenen Fuhre
var pick_wait := 0.0
var heavy_wait := 0.0
var feed_wait := 0.0
var sell_wait := 0.0
var sell_streak := 0
var sell_sum := 0.0
var unloading := false
var full_warned := false
var raw_warned := false
var focus := Vector3.ZERO      ## Blickpunkt der Kamera
var rocket_view := 0.0
var pulse_ring: MeshInstance3D
var pulse_mat: StandardMaterial3D
var pulse_t := 1.0
var velocity := Vector3.ZERO
var cargo: Array[Item] = []
var incoming := 0              ## Teile, die gerade zum Magneten fliegen
var mouse_drive := false
var touch_dir := Vector2.ZERO ## Daumenstick der Handyversion
var bot_target: Variant = null ## nur für den Testfahrer in dev/
var areas: Array[Rect2] = []       ## befahrbare Flächen (x, z)
var boxes: Array[Rect2] = []       ## rechteckige Hindernisse
var dash := 0.0                    ## Restzeit des Turbos
var stun := 0.0                    ## kurzer Rückstoß nach einem Aufprall
var bot_dash := false
var obstacles: Array[Vector3] = [] ## x, z, Radius in y

var _body: Node3D
var _bed: Node3D
var _magnet: Node3D
var _wheels: Array[Node3D] = []
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _tag: Label3D
var _lean := Vector3.ZERO
var _time := 0.0
var _pulse := 0.0
var lifted: Wreck                  ## Wrack auf der Gabel
var _limbs := {}                   ## Arme und Beine der Figur
var _forks: Node3D
var _step := 0.0
var _grid := Vector3i(3, 3, 0)     ## Spalten, Reihen des Stapels


func _ready() -> void:
	_body = Node3D.new()
	add_child(_body)
	_bed = Node3D.new()
	_body.add_child(_bed)
	set_vehicle()
	# Reichweitenring
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(0.4, 0.85, 1.0, 0.4)
	_ring = Shapes.add(self, Shapes.torus(0.975, 1.0), _ring_mat, Vector3(0, 0.05, 0))
	(_ring.mesh as TorusMesh).rings = 64
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if Game.coop: # farbiger Bodenring und Nummer, damit jeder sich wiederfindet
		var mark := Shapes.add(self, Shapes.torus(0.82, 0.95), Shapes.mat(COLORS[index], 0, 0.5, 1.6), Vector3(0, 0.04, 0))
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tag = Shapes.label(self, str(index + 1), Vector3(0, 2.9, 0), 72, COLORS[index])


## Baut das Modell der aktuellen Stufe auf; die Ladung bleibt erhalten.
func set_vehicle() -> void:
	for c in _body.get_children():
		if c != _bed:
			c.queue_free()
	_wheels.clear()
	_limbs.clear()
	_forks = null
	_magnet = null
	var m: Node3D
	match Game.vehicle:
		0:
			_add_worker(Vector3.ZERO)
			_bed.position = Vector3(0, 0.98, -0.42)
			_grid = Vector3i(1, 1, 0)
		1:
			_add_worker(Vector3(0, 0, 0.42))
			m = Shapes.model(_body, "barrow")
			_bed.position = Vector3(0, 0.62, -1.0)
			_grid = Vector3i(2, 2, 0)
		2:
			m = Shapes.model(_body, "forklift")
			_forks = m.find_child("Forks", true, false)
			_bed.position = Vector3(0, 1.15, 1.33)
			_grid = Vector3i(2, 2, 0)
		_:
			m = Shapes.model(_body, "truck")
			_magnet = m.find_child("Magnet", true, false)
			_bed.position = Vector3(0, 1.0, 0.62)
			_grid = Vector3i(3, 3, 0)
	if m:
		for w: Node3D in m.find_children("Wheel*", "Node3D", true, false):
			_wheels.append(w)
	if _magnet == null: # Zielpunkt für aufgehobene Teile
		_magnet = Node3D.new()
		_magnet.position = _bed.position
		_body.add_child(_magnet)


func _add_worker(pos: Vector3) -> void:
	var m := Shapes.model(_body, "worker", pos)
	for id: String in ["LegL", "LegR", "ArmL", "ArmR"]:
		_limbs[id] = m.find_child(id, true, false)


## Beine laufen mit, die Arme tragen, schieben oder schwingen.
func _walk(delta: float) -> void:
	if _limbs.is_empty():
		return
	var v := velocity.length()
	_step += v * delta * 2.6
	var swing := sin(_step) * minf(v / 3.0, 1.0) * 0.75
	_limbs["LegL"].rotation.x = swing
	_limbs["LegR"].rotation.x = -swing
	var hold := 0.95 if Game.vehicle == 1 else 1.25 if not cargo.is_empty() else 0.0
	var k := 1.0 - exp(-12.0 * delta)
	_limbs["ArmL"].rotation.x = lerpf(_limbs["ArmL"].rotation.x, hold if hold > 0.0 else -swing, k)
	_limbs["ArmR"].rotation.x = lerpf(_limbs["ArmR"].rotation.x, hold if hold > 0.0 else swing, k)
	_body.position.y = absf(sin(_step)) * 0.05 * minf(v / 3.0, 1.0)


## Greifpunkt: beim Schieben und Gabeln vor dem Fahrzeug.
func pick_pos() -> Vector3:
	var ahead: float = [0.2, 1.0, 1.1, 0.0][Game.vehicle]
	return position - global_basis.z * ahead


func fork_pos() -> Vector3:
	return _forks.global_position - global_basis.z * 0.75


func magnet_pos() -> Vector3:
	return _magnet.global_position


func free_slots() -> int:
	return maxi(0, Game.capacity() - cargo.size() - incoming)


func has_kind(cubes: bool) -> bool:
	for it in cargo:
		if it.is_cube() == cubes:
			return true
	return false


func add_item(it: Item) -> void:
	it.state = Item.State.CARRIED
	it.reparent(_bed)
	cargo.append(it)
	_pulse = 1.0


## Nimmt das oberste Teil vom Stapel: Würfel oder losen Schrott.
func take(cubes: bool) -> Item:
	for i in range(cargo.size() - 1, -1, -1):
		if cargo[i].is_cube() == cubes:
			return cargo.pop_at(i)
	return null


func _process(delta: float) -> void:
	_time += delta
	var dir := _wish_dir()
	var v: Dictionary = Game.VEHICLES[Game.vehicle]
	if lifted:
		dir *= 0.75
	var old := velocity
	dash = maxf(0.0, dash - delta)
	stun = maxf(0.0, stun - delta)
	if stun > 0.0:
		velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-5.0 * delta))
	elif dash > 0.0:
		var ahead := dir if dir != Vector3.ZERO else -global_basis.z
		velocity = velocity.lerp(ahead.normalized() * Game.speed() * 2.8, 1.0 - exp(-14.0 * delta))
	else:
		velocity = velocity.lerp(dir * Game.speed(), 1.0 - exp(-float(v["grip"]) * delta))
	var step := velocity * delta
	if _allowed(position + Vector3(step.x, 0, 0)):
		position.x += step.x
	if _allowed(position + Vector3(0, 0, step.z)):
		position.z += step.z
	for b in boxes:
		if b.has_point(Vector2(position.x, position.z)):
			position.z = b.end.y if position.z > b.get_center().y else b.position.y
	for o in obstacles:
		var off := Vector3(position.x - o.x, 0, position.z - o.z)
		if off.length() < o.y:
			position += off.normalized() * (o.y - off.length())
			slide(off, delta)
	keep_inside()
	if velocity.length() > 0.4 and stun <= 0.0:
		rotation.y = lerp_angle(rotation.y, atan2(-velocity.x, -velocity.z), 1.0 - exp(-(7.0 if Game.vehicle == 1 else 11.0) * delta))
	# Federung: Fahrzeug nickt, Stapel schwankt gegen die Beschleunigung
	var acc := (velocity - old) / maxf(delta, 0.001)
	_lean = _lean.lerp(global_basis.inverse() * acc * 0.0035, 1.0 - exp(-7.0 * delta))
	_body.rotation.x = _lean.z * 0.7
	_body.position.y = sin(_time * 28.0) * 0.008 * velocity.length() / 6.0
	var roll := velocity.dot(-global_basis.z) * delta / 0.27
	for w in _wheels:
		w.rotation.x -= roll
	_walk(delta)
	if _forks:
		_forks.position.y = lerpf(_forks.position.y, 0.75 if lifted else 0.12, 1.0 - exp(-7.0 * delta))
		if lifted:
			lifted.global_position = lifted.global_position.lerp(fork_pos(), 1.0 - exp(-14.0 * delta))
			lifted.rotation.y = rotation.y
	_pulse = move_toward(_pulse, 0.0, delta * 5.0)
	_ring.visible = Game.vehicle >= Game.MAGNET
	_magnet.scale = Vector3.ONE * (1.0 + _pulse * 0.25)
	_ring.scale = Vector3(Game.magnet_range(), 1.0, Game.magnet_range())
	var full := free_slots() <= 0
	_ring_mat.albedo_color = Color(1, 0.35, 0.25, 0.55) if full else Color(COLORS[index], 0.35 + 0.1 * sin(_time * 4.0))
	_update_stack(delta)
	if _tag: # über dem Stapel bleiben
		var layers := ceili(mini(cargo.size(), 216) / float(_grid.x * _grid.y))
		_tag.position.y = lerpf(_tag.position.y, maxf(2.6, _bed.position.y + 0.36 * layers + 0.7), 1.0 - exp(-6.0 * delta))


## Holt die Figur zurück, wenn ein Wrack oder Hindernis sie durch den Zaun geschoben hat.
func keep_inside() -> void:
	if areas.is_empty() or _allowed(position):
		return
	var best := position
	var shortest := INF
	for a in areas:
		var r := a.grow(-0.05)
		var p := Vector3(clampf(position.x, r.position.x, r.end.x), position.y, clampf(position.z, r.position.y, r.end.y))
		if p.distance_to(position) < shortest:
			shortest = p.distance_to(position)
			best = p
	position = best


## Gleitet an runden Hindernissen seitlich vorbei, statt frontal hängen zu bleiben.
func slide(off: Vector3, delta: float) -> void:
	var n := Vector3(off.x, 0, off.z).normalized()
	if velocity.dot(n) > -0.5:
		return
	var side := n.cross(Vector3.UP)
	if velocity.dot(side) < 0.0:
		side = -side
	var step := side * velocity.length() * 0.7 * delta
	if _allowed(position + step):
		position += step


func _allowed(p: Vector3) -> bool:
	for a in areas:
		if a.has_point(Vector2(p.x, p.z)):
			return true
	return false


func _update_stack(delta: float) -> void:
	var half := Mobile.on and cargo.size() > 24 # hohe Stapel auf dem Handy abwechselnd zur Hälfte
	var k := 1.0 - exp(-14.0 * delta * (2.0 if half else 1.0))
	for i in cargo.size():
		if half and i % 2 == Engine.get_process_frames() % 2:
			continue
		cargo[i].visible = i < 216 # höher wird der Turm nicht
		if i >= 216:
			continue
		var per := _grid.x * _grid.y
		var layer := i / per
		var c := i % per
		var h := layer * (0.3 if per == 1 else 0.36)
		var target := Vector3((c % _grid.x - (_grid.x - 1) * 0.5) * SLOT, h, (c / _grid.x - (_grid.y - 1) * 0.5) * SLOT)
		target -= Vector3(_lean.x, 0, _lean.z) * h * h * 0.8
		target.x += sin(_time * 3.0 + h) * h * 0.012
		cargo[i].position = cargo[i].position.lerp(target, k)
		var want := Vector3(0, 0, 0) if cargo[i].is_cube() else Vector3(0.3 * (c % 2), c * 1.3, 0.25)
		cargo[i].rotation = cargo[i].rotation.lerp(want, k)


func _wish_dir() -> Vector3:
	if bot_target != null:
		var to: Vector3 = bot_target - position
		to.y = 0
		return to.normalized() if to.length() > 0.3 else Vector3.ZERO
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector3.ZERO
	var v := Vector2.ZERO
	if Pad.shared_keyboard(): # links WASD, rechts die Pfeiltasten
		var k: Array = [[KEY_D, KEY_A, KEY_S, KEY_W], [KEY_RIGHT, KEY_LEFT, KEY_DOWN, KEY_UP]][index]
		v.x = float(_down(k[0], k[0])) - float(_down(k[1], k[1]))
		v.y = float(_down(k[2], k[2])) - float(_down(k[3], k[3]))
	elif Pad.keyboard_seat() == index:
		v.x = float(_down(KEY_D, KEY_RIGHT)) - float(_down(KEY_A, KEY_LEFT))
		v.y = float(_down(KEY_S, KEY_DOWN)) - float(_down(KEY_W, KEY_UP))
	if v != Vector2.ZERO:
		v = v.normalized()
	else:
		v = Pad.stick(index)
	if v == Vector2.ZERO:
		v = touch_dir
	if v != Vector2.ZERO:
		var right := cam.global_basis.x
		var fwd := Vector3.UP.cross(right)
		return right * v.x - fwd * v.y
	if mouse_drive:
		var mp := get_viewport().get_mouse_position()
		if split:
			cam = split.camera_of(index)
			mp = split.to_view(index, mp)
		var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(cam.project_ray_origin(mp), cam.project_ray_normal(mp))
		if hit != null:
			var to: Vector3 = hit - position
			to.y = 0
			if to.length() > 0.4:
				return to.normalized() * clampf(to.length() / 2.0, 0.3, 1.0)
	return Vector3.ZERO


func _down(a: Key, b: Key) -> bool:
	# physische Tasten: WASD-Position gilt auf jedem Tastaturlayout
	return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)
