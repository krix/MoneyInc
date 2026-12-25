extends Node
## Controller (Autoload "Pad"): merkt sich das zuletzt benutzte Eingabegerät, benennt Knöpfe und vibriert.

signal changed        ## Wechsel zwischen Controller und Maus/Tastatur
signal joined(seat: int) ## Koop: ein Controller ist eingestiegen
signal lost           ## benutzter Controller wurde getrennt

const DEADZONE := 0.22
const CONFIG := "user://settings.cfg"
const PLAYSTATION := {JOY_BUTTON_A: "Kreuz", JOY_BUTTON_B: "Kreis", JOY_BUTTON_X: "Quadrat", JOY_BUTTON_Y: "Dreieck"}
const NINTENDO := {JOY_BUTTON_A: "B", JOY_BUTTON_B: "A", JOY_BUTTON_X: "Y", JOY_BUTTON_Y: "X"}
const XBOX := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y"}

var active := false
var device := 0
var rumble := true
var rumbles := 0      ## Zähler, nur für Tests
## Koop: Controller je Spieler, -1 = keiner. Wer keinen hat, spielt an der Tastatur.
var seats: Array[int] = [-1, -1]
var _pending := {}    ## Knopfdruck eines noch freien Controllers, wartet kurz auf einen Steam-Doppelgänger
var _seat_press := {} ## Gerät -> [Knopf, Zeit]
var _names := XBOX
var _last_button := -1
var _last_device := -1
var _last_time := 0
var _last_use := 0
var _mouse_way := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var ok := InputEventJoypadButton.new() # Godot belegt "Bestätigen" nicht mit dem Controller
	ok.device = -1
	ok.button_index = JOY_BUTTON_A
	InputMap.action_add_event("ui_accept", ok)
	var c := ConfigFile.new()
	if not _testing() and c.load(CONFIG) == OK:
		rumble = bool(c.get_value("controller", "rumble", true))
	Input.joy_connection_changed.connect(func(id: int, connected: bool) -> void:
		if Game.coop and Game.save_path != "":
			if not connected and seats.has(id):
				seats[seats.find(id)] = -1
				_seats_changed()
				lost.emit()
			return
		if not connected and active and id == device:
			_use(false, 0)
			lost.emit())


## Koop beginnt: Wer den Titelbildschirm mit dem Controller bedient hat, ist Spieler 1.
func begin_coop() -> void:
	seats = [device if active else -1, -1]
	_pending.clear()
	_seat_press.clear()
	_seats_changed()


## Zurück zum Titelbildschirm: wieder ein Spieler am zuletzt benutzten Gerät.
func end_coop() -> void:
	if seats[0] >= 0 or seats[1] >= 0:
		device = seats[0] if seats[0] >= 0 else seats[1]
	seats = [-1, -1]
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if active else Input.MOUSE_MODE_VISIBLE
	changed.emit()


func swap_seats() -> void:
	seats.reverse()
	_seats_changed()


func seat_of(id: int) -> int:
	return maxi(0, seats.find(id)) if Game.coop else 0


## Spieler an Tastatur und Maus. Haben beide einen Controller, hilft die Tastatur Spieler 1.
func keyboard_seat() -> int:
	return 1 if Game.coop and seats[0] >= 0 and seats[1] < 0 else 0


## Beide ohne Controller: Die Tastatur wird geteilt.
func shared_keyboard() -> bool:
	return Game.coop and seats[0] < 0 and seats[1] < 0


func _seats_changed() -> void:
	active = seats[0] >= 0 or seats[1] >= 0
	if active:
		device = seats[0] if seats[0] >= 0 else seats[1]
		_names = _names_of(device)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if seats[0] >= 0 and seats[1] >= 0 else Input.MOUSE_MODE_VISIBLE
	changed.emit()


func _coop_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.relative.length() > 4.0:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var j := event as InputEventJoypadButton
	if j == null:
		return
	var now := Time.get_ticks_msec()
	if seats.has(j.device):
		if j.pressed:
			_seat_press[j.device] = [j.button_index, now]
			if _pending.get("button", -1) == j.button_index: # derselbe Druck, doppelt gemeldet
				_pending.clear()
			if seats[0] >= 0 and seats[1] >= 0:
				Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		return
	get_viewport().set_input_as_handled() # fremde Controller steuern nichts
	if not j.pressed or not seats.has(-1) or not _pending.is_empty():
		return
	for id: int in _seat_press:
		if _seat_press[id][0] == j.button_index and now - _seat_press[id][1] < 150:
			return
	_pending = {"device": j.device, "button": j.button_index, "time": now}


## Ein neuer Controller steigt ein, zuerst als Spieler 2.
func _process(_delta: float) -> void:
	if _pending.is_empty() or Time.get_ticks_msec() - _pending["time"] < 150:
		return
	var id: int = _pending["device"]
	_pending.clear()
	if not Game.coop or not seats.has(-1):
		return
	var seat := 1 if seats[1] < 0 else 0
	seats[seat] = id
	_seats_changed()
	shake(0.4)
	joined.emit(seat)


func _names_of(id: int) -> Dictionary:
	var n := Input.get_joy_name(id).to_lower()
	for word: String in ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony"]:
		if n.contains(word):
			return PLAYSTATION
	return NINTENDO if n.contains("nintendo") or n.contains("switch") else XBOX


func _input(event: InputEvent) -> void:
	if Game.coop and Game.save_path != "": # auf dem Titelbildschirm gilt noch die einfache Regel
		_coop_input(event)
		return
	if event is InputEventJoypadButton and event.pressed:
		# Steam meldet manche Controller doppelt (echt und nachgebildet): zweiten Druck verwerfen
		var now := Time.get_ticks_msec()
		var twin: bool = event.button_index == _last_button and event.device != _last_device and now - _last_time < 150
		if twin:
			get_viewport().set_input_as_handled()
			return
		_last_button = event.button_index
		_last_device = event.device
		_last_time = now
		_use(true, event.device)
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		_use(true, event.device)
	elif event is InputEventKey and event.pressed or event is InputEventMouseButton and event.pressed:
		_use(false, device)
	elif event is InputEventMouseMotion and active:
		# Ein Rempler am Tisch zählt nicht: nur deutliche Bewegung, während der Controller ruht
		if _raw_stick().length() > DEADZONE or Time.get_ticks_msec() - _last_use < 1000:
			_mouse_way = 0.0
			return
		_mouse_way += event.relative.length()
		if _mouse_way > 60.0:
			_use(false, device)


func _use(pad: bool, id: int) -> void:
	device = id
	_mouse_way = 0.0
	if pad:
		_last_use = Time.get_ticks_msec()
	if pad == active:
		return
	active = pad
	if pad:
		_names = _names_of(id)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if pad else Input.MOUSE_MODE_VISIBLE
	changed.emit()


## Linker Stick mit weicher Totzone, Länge 0 bis 1.
func stick(seat := 0) -> Vector2:
	var id := seats[seat] if Game.coop else device
	if not active or id < 0:
		return Vector2.ZERO
	var v := _raw_stick(id)
	var l := v.length()
	return Vector2.ZERO if l < DEADZONE else v / l * clampf((l - DEADZONE) / (0.95 - DEADZONE), 0.0, 1.0)


func _raw_stick(id := device) -> Vector2:
	return Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), Input.get_joy_axis(id, JOY_AXIS_LEFT_Y))


func down(button: JoyButton) -> bool:
	if Game.coop:
		return seats.any(func(id: int) -> bool: return id >= 0 and Input.is_joy_button_pressed(id, button))
	return active and Input.is_joy_button_pressed(device, button)


## Knopfname passend zum Controller; button wie auf dem Xbox-Controller.
func key(button: JoyButton, keyboard: String) -> String:
	return _names[button] if active else keyboard


## Knopfname für einen Spieler im Koop; keys = [ganze Tastatur, linke Hälfte, rechte Hälfte].
func seat_key(seat: int, button: JoyButton, keys: Array[String]) -> String:
	if seats[seat] >= 0:
		return _names_of(seats[seat])[button]
	return keys[1 + seat] if shared_keyboard() else keys[0]


func shake(strength: float) -> void:
	if active and rumble:
		rumbles += 1
		for id in (seats if Game.coop else [device]):
			if id >= 0:
				Input.start_joy_vibration(id, clampf(strength * 1.2, 0.0, 1.0), clampf(strength * 2.0 - 0.3, 0.0, 1.0), 0.1 + strength * 0.4)


func toggle_rumble() -> void:
	rumble = not rumble
	shake(0.4)
	if not _testing():
		var c := ConfigFile.new()
		c.load(CONFIG)
		c.set_value("controller", "rumble", rumble)
		c.save(CONFIG)


func _testing() -> bool:
	return OS.get_cmdline_user_args().has("--test")
