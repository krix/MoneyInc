class_name HudMobile
extends Hud
## Handyfassung der Anzeige: Daumenstick, runde Knöpfe, Upgrades in einem Fenster. Hochkant und quer.

const STICK := 62.0
const FULL := 36.0         ## ab hier volle Fahrt, der Daumen muss nicht bis zum Rand

var _root: Control
var _panel: PanelContainer
var _scroll: ScrollContainer
var _grid: GridContainer
var _open: Button
var _pause: Button
var _round_turbo: TouchButton
var _round_pulse: TouchButton
var _knob: Control
var _finger := -1          ## Finger am Daumenstick
var _origin := Vector2.ZERO
var _point := Vector2.ZERO
var _frames := 0
var _text_wait := 1.0
var _stick_shown := false
var _age := 0.0
var _n := 0
var _worst := 0.0
var _windows := 0
var _slow := 0             ## Messungen hintereinander unter 55 Bildern
var _first_fps := 0.0
var _given_up := false
var _rate: Label
static var _show_rate := false
var _on_saved: Variant     ## muss für JavaScript erhalten bleiben


func _ready() -> void:
	super()
	_root = _money.get_parent()
	_turbo.modulate.a = 0.0
	_money.add_theme_font_size_override("font_size", 44)
	_info.add_theme_font_size_override("font_size", 17)
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ending_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ending_text.custom_minimum_size.x = 440
	_ending_text.add_theme_font_size_override("font_size", 21)
	_full_btn.visible = false
	_rumble_btn.visible = false
	_menu.find_children("*", "Button", true, false)[-1].visible = false # Beenden gibt es im Browser nicht
	var graphic := _menu_button(_full_btn.get_parent(), Mobile.quality_name(), func() -> void: pass)
	graphic.get_parent().move_child(graphic, _full_btn.get_index())
	graphic.pressed.connect(func() -> void:
		Mobile.set_high(get_window(), not Mobile.high)
		_given_up = false
		_first_fps = 0.0
		graphic.text = Mobile.quality_name())
	_rate = _label(_root, 15, Color(0.8, 1.0, 0.8))
	_rate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rate.visible = _show_rate
	var rate := _menu_button(_full_btn.get_parent(), "Bildrate: %s" % ("An" if _show_rate else "Aus"), func() -> void: pass)
	rate.get_parent().move_child(rate, _full_btn.get_index())
	rate.pressed.connect(func() -> void:
		_show_rate = not _show_rate
		_rate.visible = _show_rate
		rate.text = "Bildrate: %s" % ("An" if _show_rate else "Aus"))
	Mobile.version_label(_menu)
	_event.add_theme_font_size_override("font_size", 27)
	_combo.add_theme_font_size_override("font_size", 34)

	_knob = Control.new()
	_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_knob.set_anchors_preset(Control.PRESET_FULL_RECT)
	_knob.draw.connect(_draw_stick)
	_root.add_child(_knob)
	_root.move_child(_knob, 0)
	_round_turbo = _round("Turbo", Color(0.95, 0.5, 0.15), main.use_turbo)
	_round_pulse = _round("Puls", Color(0.25, 0.6, 1.0), main.use_pulse)
	_pause = _flat_button("II", toggle_menu)
	_open = _flat_button("Upgrades", _toggle_panel)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _style(Color(0.06, 0.07, 0.11, 0.94), 16, 10))
	_panel.visible = false
	_root.add_child(_panel)
	_root.move_child(_panel, _menu.get_index())
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_scroll.add_child(_grid)
	for id in Game.ORDER:
		var u: Dictionary = _buttons[id]
		var b: Button = u["b"]
		b.reparent(_grid, false)
		b.custom_minimum_size = Vector2(250, 66)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.mouse_filter = Control.MOUSE_FILTER_PASS # damit Wischen die Liste bewegt
		(u["name"] as Label).position.y = 7
		(u["name"] as Label).add_theme_font_size_override("font_size", 17)
		(u["cost"] as Label).add_theme_font_size_override("font_size", 17)
		(u["stat"] as Label).position.y = 36
		for l: Label in [u["cost"], u["star"]]:
			l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			l.offset_left = -142
			l.offset_right = -10
		(u["cost"] as Label).offset_top = 6
		(u["star"] as Label).offset_top = 36
	get_viewport().size_changed.connect(_layout)
	_layout()
	if Mobile.web:
		_on_saved = JavaScriptBridge.create_callback(func(_a: Array) -> void:
			Game.save_game()
			_release())
		JavaScriptBridge.get_interface("window").miHidden = _on_saved


func _round(text: String, color: Color, action: Callable) -> TouchButton:
	var b := TouchButton.new()
	b.text = text
	b.color = color
	b.size = Vector2(104, 104)
	b.pressed.connect(action)
	_root.add_child(b)
	_root.move_child(b, 1)
	return b


func _flat_button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 21)
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, _style(Color(0.08, 0.09, 0.13, 0.85), 14, 8))
	b.pressed.connect(action)
	_root.add_child(b)
	_root.move_child(b, 1)
	return b


func toggle_menu() -> void:
	super()
	_tip_box.visible = not _menu.visible and _tip.text != ""


func _toggle_panel() -> void:
	_panel.visible = not _panel.visible
	_layout()


func _layout() -> void:
	var s := _root.get_viewport_rect().size
	var e := Mobile.insets(get_viewport())
	var tall := Mobile.portrait(s)
	var l := e.x + 16.0
	var r := s.x - e.z - 16.0
	var t := e.y + 10.0
	var b := s.y - e.w - 14.0
	_put(_rate, 0, s.y - e.w - 18.0, s.x, 18)
	_money.position = Vector2(l, t - 6)
	_info.position = Vector2(l + 2, t + 50)
	_put(_pause, r - 62, t, 62, 62)
	_order_box.position = Vector2(l, t + 114)
	_order_box.custom_minimum_size.x = 278
	_goal.position = Vector2(l + 4, t + 216)
	_goal.size = Vector2(250, 70)
	if tall:
		_put(_company, r - 210, t + 76, 210, 62)
	else:
		_put(_company, r - 62 - 12 - 220, t, 220, 62)
	# Mitte oben: Ereignis und Combo, mittig im freien Teil
	for c: Array in [[_event, 296.0 if tall else 70.0], [_combo, 340.0 if tall else 112.0]]:
		c[0].offset_top = t + c[1]
		c[0].offset_bottom = t + c[1] + 50
	var dock := _panel.visible and not tall
	var right := r - (316.0 if dock else 0.0)
	var low := b - (s.y * 0.40 if _panel.visible and tall else 0.0)
	_grid.columns = 2 if tall else 1
	if tall:
		_put(_panel, e.x + 8, low + 10, s.x - e.x - e.z - 16, b - low - 4)
	else:
		_put(_panel, r - 304, t + 76, 312, b - t - 70)
	var bar := 240.0 if tall else 320.0
	_load_bar.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_put(_load_bar, l if tall else (s.x - bar) / 2 - (150.0 if dock else 0.0), low - 44, bar, 40)
	_put(_open, l if tall else right - 176, low - 136 if tall else t + 80, 176, 62)
	if dock:
		_put(_open, right - 132, t + 80, 120, 62)
	_open.text = "Schließen" if _panel.visible else "Upgrades"
	_round_turbo.position = Vector2(right - 108, low - 112)
	_round_pulse.position = Vector2(right - 108, low - 226) if tall else Vector2(right - 224, low - 112)
	_tip_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_tip.custom_minimum_size.x = minf(480.0, s.x - 60)
	_tip_box.reset_size()
	_tip_box.position = Vector2((s.x - _tip.custom_minimum_size.x - 28) / 2, low - 210 if tall else low - 140)
	_toast.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_put(_toast, s.x / 2 - 260, low - 300 if tall else low - 120, 520, 60)
	main.frame_for(s)
	Mobile.sharpness(get_window())


func _put(c: Control, x: float, y: float, w: float, h: float) -> void:
	c.custom_minimum_size = Vector2.ZERO
	c.position = Vector2(x, y)
	c.size = Vector2(w, h)


func refresh(delta: float) -> void:
	_frames += 1
	if _frames == 5: # die ersten Bilder dauern lange, bis dahin bleibt der Ladebildschirm
		Mobile.loaded()
	_quality(delta)
	if get_tree().paused and _finger != -1:
		_release()
	if _finger != -1 or _stick_shown:
		_stick_shown = _finger != -1
		_knob.queue_redraw()
	# Texte neu zu setzen ist teuer und zwölfmal pro Sekunde genug
	_text_wait += delta
	if _text_wait < 0.08:
		return
	delta = _text_wait
	_text_wait = 0.0
	super(delta)
	var gain := Game.shares_on_sale()
	_company.text = "Firmenbüro\n%d frei%s" % [Game.shares_free(), "" if gain == 0 else ", Verkauf +%d" % gain]
	_company.add_theme_font_size_override("font_size", 15)
	_turbo.visible = false
	_pulse.visible = false
	_round_turbo.visible = Game.lv("turbo") > 0
	_round_pulse.visible = Game.lv("pulse") > 0
	_round_turbo.ready_part = 1.0 - clampf(main.turbo_wait / maxf(0.01, Game.turbo_cooldown()), 0.0, 1.0)
	_round_pulse.ready_part = 1.0 - clampf(main.pulse_wait / maxf(0.01, Game.pulse_cooldown()), 0.0, 1.0)
	var can := 0
	var any := false
	for id in Game.ORDER:
		var u: Dictionary = _buttons[id]
		if u["b"].visible:
			any = true
			can += int(Game.can_buy(id))
			var star: bool = (u["star"].text as String).contains("★")
			u["name"].text = Game.UPGRADES[id]["name"] + (" %d" % Game.lv(id) if Game.UPGRADES[id]["max"] > 1 else "")
			u["star"].text = "★" if star else ""
	_open.visible = any
	if not _panel.visible:
		_open.text = "Upgrades" if can == 0 else "Upgrades (%d)" % can
	(_open.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Color(0.16, 0.55, 0.28, 0.95) if can > 0 and not _panel.visible else Color(0.08, 0.09, 0.13, 0.85)


## Automatisch zielt auf ruhige 60 Bilder. Klappt das nicht, sinkt erst die Auflösung der 3D-Ansicht, dann fallen die
## Schatten weg. Hilft auch das nicht, etwa im Stromsparmodus mit seinen 30 Bildern, kommt die gute Grafik zurück.
func _quality(delta: float) -> void:
	_age += delta
	_n += 1
	_worst = maxf(_worst, delta)
	if _age < 1.5:
		return
	var fps := _n / _age
	if _rate.visible:
		_rate.text = "%d Bilder/s   längstes %d ms   Schärfe %d %%%s" % [roundi(fps), roundi(_worst * 1000), roundi(get_window().scaling_3d_scale * 100), "" if Mobile.shadows else "   ohne Schatten"]
	_age = 0.0
	_n = 0
	_worst = 0.0
	_windows += 1
	if Mobile.high or _given_up or _windows < 5 or get_tree().paused: # beim Aufbau ruckelt es immer kurz
		_slow = 0
		return
	_slow = _slow + 1 if fps < 55.0 else 0
	if _slow < 2:
		return
	_slow = 0
	if _first_fps == 0.0:
		_first_fps = fps
	var had_shadows := Mobile.shadows
	if Mobile.step + 1 < Mobile.STEPS.size():
		Mobile.set_step(Mobile.step + 1)
	else:
		_given_up = true
		if fps < _first_fps * 1.15:
			Mobile.set_step(0)
	if Mobile.shadows == had_shadows: # alles neu einzustellen würde kurz stocken
		Mobile.sharpness(get_window())
	else:
		Mobile.apply(get_window())


func _current_tip() -> String:
	if Game.tutorial_step == 0:
		return "Leg den Daumen irgendwo auf den Hof und zieh ihn. Schrott hebst du von selbst auf."
	return super()


# ---------------------------------------------------------------- Daumenstick
func _input(event: InputEvent) -> void:
	var t := event as InputEventScreenTouch
	if t:
		if not t.pressed and t.index == _finger:
			_release()
	var d := event as InputEventScreenDrag
	if d and d.index == _finger:
		_steer(d.position)


func _unhandled_input(event: InputEvent) -> void:
	var t := event as InputEventScreenTouch
	if t and t.pressed and _finger == -1 and not get_tree().paused:
		_finger = t.index
		_origin = t.position
		_steer(t.position)
		return
	super(event)


func _steer(at: Vector2) -> void:
	_point = at
	var off := at - _origin
	if off.length() > STICK: # der Stick wandert mit, wenn der Daumen weiter zieht
		_origin = at - off.normalized() * STICK
		off = at - _origin
	main.player.touch_dir = Vector2.ZERO if off.length() < 6.0 else (off / FULL).limit_length(1.0)


func _release() -> void:
	_finger = -1
	main.player.touch_dir = Vector2.ZERO


func _draw_stick() -> void:
	if _finger == -1:
		return
	_knob.draw_circle(_origin, STICK, Color(1, 1, 1, 0.10), true, -1.0, true)
	_knob.draw_arc(_origin, STICK, 0, TAU, 48, Color(1, 1, 1, 0.45), 3.0, true)
	_knob.draw_circle(_point, 32, Color(1, 1, 1, 0.5), true, -1.0, true)
