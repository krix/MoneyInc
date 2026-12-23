extends Node
## Controller (Autoload "Pad"): merkt sich das zuletzt benutzte Eingabegerät, benennt Knöpfe und vibriert.

signal changed        ## Wechsel zwischen Controller und Maus/Tastatur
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
		if not connected and active and id == device:
			_use(false, 0)
			lost.emit())


func _input(event: InputEvent) -> void:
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
		var n := Input.get_joy_name(id).to_lower()
		_names = XBOX
		for word: String in ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony"]:
			if n.contains(word):
				_names = PLAYSTATION
		if n.contains("nintendo") or n.contains("switch"):
			_names = NINTENDO
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if pad else Input.MOUSE_MODE_VISIBLE
	changed.emit()


## Linker Stick mit weicher Totzone, Länge 0 bis 1.
func stick() -> Vector2:
	if not active:
		return Vector2.ZERO
	var v := _raw_stick()
	var l := v.length()
	return Vector2.ZERO if l < DEADZONE else v / l * clampf((l - DEADZONE) / (0.95 - DEADZONE), 0.0, 1.0)


func _raw_stick() -> Vector2:
	return Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))


func down(button: JoyButton) -> bool:
	return active and Input.is_joy_button_pressed(device, button)


## Knopfname passend zum Controller; button wie auf dem Xbox-Controller.
func key(button: JoyButton, keyboard: String) -> String:
	return _names[button] if active else keyboard


func shake(strength: float) -> void:
	if active and rumble:
		rumbles += 1
		Input.start_joy_vibration(device, clampf(strength * 1.2, 0.0, 1.0), clampf(strength * 2.0 - 0.3, 0.0, 1.0), 0.1 + strength * 0.4)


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
