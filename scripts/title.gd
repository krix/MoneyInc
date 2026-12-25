class_name Title
extends Control
## Titelbildschirm: Spielstand wählen, löschen, Vollbild, Beenden.

const GOLD := Color(1.0, 0.86, 0.35)

var _slots: Array[Button] = []
var _deletes: Array[Button] = []
var _armed := -1          ## Slot, dessen Löschen schon einmal gedrückt wurde
var _picture: TextureRect
var _full: Button
var _hint: Label
var _starting := false
var _install: Button
var _mode: Button         ## allein oder zu zweit


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if OS.get_cmdline_user_args().has("--bot"): # der Testfahrer überspringt den Titel
		get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")
		return
	if Game.first_start and not FileAccess.file_exists("res://project.godot") and not Game.testing():
		get_window().mode = Window.MODE_FULLSCREEN # die Exe startet im Vollbild, F11 schaltet um
	Game.first_start = false
	get_window().title = "MoneyInc"
	if Game.coop:
		Pad.end_coop()
	if Mobile.on:
		Mobile.setup(get_window())
	_picture = TextureRect.new()
	_picture.texture = load("res://textures_handy/titel.png" if Mobile.on else "res://ui/titel.jpg")
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_picture)
	var shade := TextureRect.new() # links dunkler, damit die Schrift lesbar bleibt
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(0.03, 0.04, 0.08, 0.88))
	g.gradient.set_color(1, Color(0.03, 0.04, 0.08, 0.0))
	g.fill_to = Vector2(0.62, 0)
	shade.texture = g
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_sparks()

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	v.offset_left = 90
	v.offset_right = 690
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	var logo := TextureRect.new()
	logo.texture = load("res://ui/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, 270)
	v.add_child(logo)
	if not Mobile.on:
		Game.load_mode()
		_mode = _button(v, "", _toggle_mode)
	for i in Game.SLOTS:
		_make_slot(v, i + 1)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	_full = _button(row, "", toggle_fullscreen)
	_button(row, "Beenden", func() -> void: get_tree().quit())
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 17)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	v.add_child(_hint)
	_refresh()
	_on_device()
	Pad.changed.connect(_on_device)
	if not Mobile.on:
		_slots[Game.last_slot() - 1].grab_focus()
	if Mobile.on:
		_mobile(v, logo, row)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.35)


func _mobile(v: VBoxContainer, logo: TextureRect, row: HBoxContainer) -> void:
	row.visible = false # Vollbild und Beenden regelt das Handy
	_hint.visible = false
	for b in _slots + _deletes:
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 17)
		b.clip_text = true
		if b in _deletes:
			b.custom_minimum_size.x = 104
	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 10)
	v.add_child(low)
	_install = _button(low, "App installieren", func() -> void: JavaScriptBridge.eval("window.miInstall()"))
	_install.focus_mode = Control.FOCUS_NONE
	_install.custom_minimum_size = Vector2(0, 62)
	(_install.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Color(0.16, 0.55, 0.28, 0.95)
	_install.visible = Mobile.can_install()
	var graphic := _button(low, Mobile.quality_name(), func() -> void: pass)
	graphic.pressed.connect(func() -> void:
		Mobile.set_high(get_window(), not Mobile.high)
		graphic.text = Mobile.quality_name())
	graphic.focus_mode = Control.FOCUS_NONE
	graphic.custom_minimum_size = Vector2(0, 62)
	for b: Button in [_install, graphic]:
		b.add_theme_font_size_override("font_size", 19)
	Mobile.version_label(self)
	var clock := Timer.new() # Android meldet sich manchmal erst nach ein paar Sekunden
	clock.wait_time = 0.5
	clock.autostart = true
	clock.timeout.connect(func() -> void: _install.visible = Mobile.can_install())
	add_child(clock)
	var fit := func() -> void:
		var s := get_viewport_rect().size
		var e := Mobile.insets(get_viewport())
		var tall := Mobile.portrait(s)
		v.offset_left = e.x + 20
		v.offset_right = e.x + 20 + minf(560.0, s.x - e.x - e.z - 40)
		v.offset_top = e.y
		v.offset_bottom = -e.w
		logo.custom_minimum_size.y = 250 if tall else 110
		for b in _slots + _deletes:
			b.custom_minimum_size.y = 88 if tall else 74
	get_viewport().size_changed.connect(fit)
	fit.call()


func _process(_delta: float) -> void:
	if _picture: # langsame Kamerafahrt über das Bild
		var t := Time.get_ticks_msec() / 1000.0
		_picture.pivot_offset = _picture.size * Vector2(0.65, 0.6)
		_picture.scale = Vector2.ONE * (1.05 + 0.03 * sin(t * 0.13))
		_picture.position = Vector2(sin(t * 0.17) * 12.0, cos(t * 0.11) * 6.0)


func _make_slot(parent: Node, slot: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var b := _button(row, "", _start.bind(slot))
	b.custom_minimum_size = Vector2(0, 88)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slots.append(b)
	var d := _button(row, "Löschen", _delete.bind(slot))
	d.size_flags_horizontal = Control.SIZE_SHRINK_END
	d.custom_minimum_size = Vector2(132, 88)
	d.focus_exited.connect(_disarm)
	_deletes.append(d)


func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 54)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 21)
	for state: Array in [["normal", Color(0.10, 0.11, 0.17, 0.90)], ["hover", Color(0.19, 0.21, 0.31, 0.96)], ["pressed", Color(0.06, 0.07, 0.11, 0.96)]]:
		var s := StyleBoxFlat.new()
		s.bg_color = state[1]
		s.set_corner_radius_all(12)
		s.set_content_margin_all(12)
		s.content_margin_left = 20
		b.add_theme_stylebox_override(state[0], s)
	b.add_theme_stylebox_override("focus", Hud.focus_style(12))
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _refresh() -> void:
	if _mode:
		_mode.text = "Modus: Zu zweit an diesem PC" if Game.coop else "Modus: Allein"
		_mode.add_theme_color_override("font_color", Player.COLORS[1] if Game.coop else Color.WHITE)
	for i in Game.SLOTS:
		var s := Game.slot_info(i + 1)
		_deletes[i].visible = not s.is_empty()
		_deletes[i].text = "Wirklich?" if _armed == i + 1 else "Löschen"
		if s.is_empty():
			_slots[i].text = "Slot %d\nNeues Spiel" % (i + 1)
			_slots[i].add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
		else:
			_slots[i].text = "Slot %d   %s\n%s" % [i + 1, s["title"], s["text"]]
			_slots[i].add_theme_color_override("font_color", GOLD)
			if Mobile.on:
				_slots[i].text = _slots[i].text.replace(" gespielt", "").replace("   ", "  ")


func _toggle_mode() -> void:
	Game.set_mode(not Game.coop)
	_refresh()


func _on_device() -> void:
	_full.text = "Vollbild an/aus" if Pad.active else "Vollbild an/aus (F11)"
	_hint.text = "%s: auswählen    Steuerkreuz: wechseln" % Pad.key(JOY_BUTTON_A, "") if Pad.active else "Klicken oder mit Pfeiltasten und Enter wählen"
	if get_viewport().gui_get_focus_owner() == null and not Mobile.on:
		_slots[Game.last_slot() - 1].grab_focus()


func _start(slot: int) -> void:
	if _starting:
		return
	_starting = true
	Game.start_slot(slot)
	if Game.coop:
		Pad.begin_coop()
	Sfx.play("upgrade", 1.0, -8)
	if Mobile.web:
		Mobile.change_scene(get_tree(), "res://scenes/main.tscn")
		return
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.25)
	t.tween_callback(func() -> void: get_tree().change_scene_to_file("res://scenes/main.tscn"))


func _delete(slot: int) -> void:
	if _armed != slot:
		_armed = slot
	else:
		_armed = -1
		Game.delete_slot(slot)
		_slots[slot - 1].grab_focus()
	_refresh()


func _disarm() -> void:
	if _armed != -1:
		_armed = -1
		_refresh.call_deferred()


func toggle_fullscreen() -> void:
	var full := get_window().mode == Window.MODE_FULLSCREEN
	get_window().mode = Window.MODE_WINDOWED if full else Window.MODE_FULLSCREEN


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		toggle_fullscreen()


## Goldener Staub in der Abendsonne
func _sparks() -> void:
	var p := CPUParticles2D.new()
	p.amount = 46
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.position = Vector2(1000, 520)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(900, 460)
	p.gravity = Vector2(4, -7)
	p.spread = 180.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 16.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 4.0
	p.color = Color(1.0, 0.85, 0.5, 0.55)
	var r := Gradient.new()
	r.set_color(0, Color(1, 1, 1, 0))
	r.set_color(1, Color(1, 1, 1, 0))
	r.add_point(0.5, Color.WHITE)
	p.color_ramp = r
	add_child(p)
