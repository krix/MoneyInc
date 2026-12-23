class_name Hud
extends CanvasLayer
## Geldanzeige, Ladung, Combo, Upgrade-Knöpfe, Tipps und Pausenmenü.

const TIPS: Array[String] = [
	"Lauf mit WASD oder gehaltener Maustaste über den Schrott. Du hebst ihn von selbst auf.",
	"Bring den Schrott zur blauen Presse. Je vier gleiche Teile werden ein Würfel.",
	"Sammle die fertigen Würfel an der Rampe ein.",
	"Verkauf die Würfel auf der grünen Fläche.",
	"Links im Hof steht eine Schubkarre. Spar darauf und stell dich auf die orange Fläche.",
	"Fahr gegen eine Waschmaschine! Darin steckt jede Menge Schrott.",
]
var main: Node
var _info: Label
var _order: RichTextLabel
var _order_box: PanelContainer
var _event: Label
var _turbo: Label
var _pulse: Label
var _company: Button
var _goal: Label
var _toast: Label
var _toast_left := 0.0
var _toasts: Array[String] = []
var _ending: Control
var _ending_text: Label
var _money: Label
var _shown := 0.0
var _load_bar: ProgressBar
var _load_label: Label
var _series: Label ## Lieferserie, über der Ladung
var _combo: Label
var _tip: Label
var _tip_box: PanelContainer
var _buttons := {}
var _menu: Control
var _reset_btn: Button
var _reset_armed := false
var _first: Button       ## oberster Knopf im Pausenmenü
var _full_btn: Button
var _rumble_btn: Button
var _cursor: Panel       ## Rahmen um das gewählte Upgrade
var _cursor_hint: Label
var _selected := "range"
var _hold := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_money = _label(root, 58, Color(1.0, 0.86, 0.35))
	_money.position = Vector2(36, 20)
	_info = _label(root, 19, Color(1, 1, 1, 0.85))
	_info.position = Vector2(40, 96)
	_order_box = PanelContainer.new()
	_order_box.add_theme_stylebox_override("panel", _style(Color(0.08, 0.09, 0.13, 0.82), 12, 14))
	_order_box.position = Vector2(36, 158)
	_order_box.custom_minimum_size = Vector2(290, 0)
	_order_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_order_box)
	_order = RichTextLabel.new()
	_order.bbcode_enabled = true
	_order.fit_content = true
	_order.scroll_active = false
	_order.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_order.add_theme_font_size_override("normal_font_size", 19)
	_order_box.add_child(_order)
	_company = Button.new()
	_company.position = Vector2(36, 356)
	_company.custom_minimum_size = Vector2(290, 60)
	_company.focus_mode = Control.FOCUS_NONE
	_company.add_theme_font_size_override("font_size", 18)
	_company.add_theme_stylebox_override("normal", _style(Color(0.45, 0.30, 0.08, 0.92), 12, 10))
	_company.add_theme_stylebox_override("hover", _style(Color(0.62, 0.42, 0.10, 0.95), 12, 10))
	_company.pressed.connect(func() -> void: main.office.open())
	root.add_child(_company)
	_goal = _label(root, 17, Color(0.75, 0.92, 1.0))
	_goal.position = Vector2(40, 276)
	_goal.size = Vector2(290, 70)
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast = _label(root, 23, Color(0.75, 1.0, 0.75))
	_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.offset_left = -450
	_toast.offset_right = 450
	_toast.offset_top = -112
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event = _label(root, 34, Color(1.0, 0.9, 0.4))
	_event.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_event.offset_left = -400
	_event.offset_right = 400
	_event.offset_top = 66
	_event.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turbo = _ability(root, -400)
	_pulse = _ability(root, 230)

	_combo = _label(root, 44, Color(1.0, 0.6, 0.2))
	_combo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_combo.offset_left = -200
	_combo.offset_right = 200
	_combo.offset_top = 116
	_combo.offset_bottom = 176
	_combo.pivot_offset = Vector2(200, 30)
	_combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_tip_box = PanelContainer.new()
	_tip_box.add_theme_stylebox_override("panel", _style(Color(0.08, 0.09, 0.13, 0.82), 12, 14))
	_tip_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_tip_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tip_box.offset_top = 28
	_tip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_tip_box)
	_tip = _label(_tip_box, 21, Color.WHITE)

	_load_bar = ProgressBar.new()
	_load_bar.show_percentage = false
	_load_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_load_bar.offset_left = -210
	_load_bar.offset_right = 210
	_load_bar.offset_top = -62
	_load_bar.offset_bottom = -26
	_load_bar.add_theme_stylebox_override("background", _style(Color(0.08, 0.09, 0.13, 0.82), 10, 0))
	_load_bar.add_theme_stylebox_override("fill", _style(Color(0.25, 0.65, 0.95), 10, 0))
	root.add_child(_load_bar)
	_series = _label(_load_bar, 16, Color.WHITE)
	_series.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_series.offset_top = -26
	_series.offset_bottom = -3
	_series.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_load_label = _label(_load_bar, 21, Color.WHITE)
	_load_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_load_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_load_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.offset_left = -316
	box.offset_right = -24
	box.add_theme_constant_override("separation", 6)
	root.add_child(box)
	for i in Game.ORDER.size():
		_make_button(box, Game.ORDER[i], i + 1)
	_cursor = Panel.new()
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := _style(Color(1, 1, 1, 0.06), 12, 0)
	frame.set_border_width_all(4)
	frame.border_color = Color(1.0, 0.86, 0.35)
	_cursor.add_theme_stylebox_override("panel", frame)
	root.add_child(_cursor)
	_cursor_hint = _label(_cursor, 18, Color(1.0, 0.92, 0.6))
	_cursor_hint.position = Vector2(-168, 16)
	_cursor_hint.size = Vector2(158, 28)
	_cursor_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_make_menu(root)
	Pad.changed.connect(_on_device)
	Pad.lost.connect(func() -> void:
		if not get_tree().paused:
			toggle_menu())
	_make_ending(root)
	Game.upgrade_bought.connect(_on_bought)
	_shown = Game.money


func _label(parent: Node, size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.06, 0.1, 0.9))
	l.add_theme_constant_override("outline_size", maxi(4, size / 6))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _style(c: Color, radius: int, margin: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	return s


func _ability(root: Control, x: float) -> Label:
	var l := _label(root, 19, Color.WHITE)
	l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	l.offset_left = x
	l.offset_right = x + 170
	l.offset_top = -62
	l.offset_bottom = -26
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_stylebox_override("normal", _style(Color(0.08, 0.09, 0.13, 0.82), 10, 4))
	return l


func _make_button(box: Control, id: String, number: int) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(292, 58)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_contents = true
	b.visible = false
	b.add_theme_stylebox_override("normal", _style(Color(0.10, 0.11, 0.16, 0.88), 10, 0))
	b.add_theme_stylebox_override("hover", _style(Color(0.17, 0.19, 0.27, 0.95), 10, 0))
	b.add_theme_stylebox_override("pressed", _style(Color(0.06, 0.07, 0.10, 0.95), 10, 0))
	b.pressed.connect(func() -> void: _try_buy(id))
	box.add_child(b)
	# Füllstand zeigt, wie nah das Upgrade ist
	var fill := Panel.new()
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(fill)
	var name_l := _label(b, 19, Color.WHITE)
	name_l.position = Vector2(12, 3)
	var stat_l := _label(b, 15, Color(0.8, 0.87, 0.95))
	stat_l.position = Vector2(12, 31)
	var cost_l := _label(b, 19, Color.WHITE)
	cost_l.position = Vector2(150, 3)
	cost_l.size = Vector2(130, 28)
	cost_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var star_l := _label(b, 15, Color(1.0, 0.82, 0.3))
	star_l.position = Vector2(180, 31)
	star_l.size = Vector2(100, 22)
	star_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_buttons[id] = {"b": b, "fill": fill, "name": name_l, "stat": stat_l, "cost": cost_l, "star": star_l, "nr": number,
		"ok": _style(Color(0.18, 0.62, 0.30, 0.85), 10, 0), "wait": _style(Color(0.27, 0.32, 0.44, 0.7), 10, 0)}


func _try_buy(id: String) -> void:
	if not Game.buy(id):
		Sfx.play("full", 1.0, -14)


func _on_bought(id: String) -> void:
	Sfx.play("upgrade", 1.0, -8)
	var b: Button = _buttons[id]["b"]
	b.pivot_offset = b.size / 2
	b.scale = Vector2.ONE * 1.12
	create_tween().tween_property(b, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func refresh(delta: float) -> void:
	var count: int = main.player.cargo.size()
	var combo: int = main.combo
	var combo_left: float = main.combo_left
	_info.text = "%s pro Sekunde\nRuf %d/%d (%s)" % [Game.format_money(main.income), Game.reputation, Game.rep_needed(Game.rep_rank() + 1), Game.times(Game.rep_mult())]
	if Game.shares > 0:
		_info.text += "   Anteile %d (%s)" % [Game.shares, Game.times(Game.share_mult())]
	var o: Dictionary = main.order
	var k: Dictionary = Game.SCRAP[o["kind"]]
	_order_box.visible = Game.tutorial_step > 1
	_order.text = "[b]Auftrag[/b]\n[color=#%s]%s-Würfel  %d / %d[/color]\nLohn [color=#ffdb5a]%s[/color] und +1 Ruf" % [
		(k["color"] as Color).to_html(false), k["name"], o["have"], o["need"], Game.format_money(o["reward"])]
	var gain := Game.shares_on_sale()
	_company.visible = gain > 0 or Game.shares > 0
	var lines := PackedStringArray()
	if Game.shares_free() > 0:
		lines.append("%d Anteile zum Ausgeben" % Game.shares_free())
	if gain > 0:
		lines.append("Verkauf bringt +%d Anteile" % gain)
	_company.text = "Firmenbüro (%s)" % Pad.key(JOY_BUTTON_Y, "F") + ("" if lines.is_empty() else "\n" + "\n".join(lines))
	_goal.text = "" if _current_tip() != "" else "Ziel: " + _next_goal()
	_order_box.reset_size()
	_goal.position.y = _order_box.position.y + maxf(102.0 if Mobile.on else 118.0, _order_box.size.y + 6.0) # große Beträge brauchen eine Zeile mehr
	_toast_left -= delta
	if _toast_left <= 0.0 and not _toasts.is_empty():
		_toast.text = _toasts.pop_front()
		_toast_left = 3.5
	_toast.modulate.a = clampf(_toast_left * 2.0, 0.0, 1.0)
	_event.visible = main.event_name != ""
	_event.text = "%s  %d s" % [main.event_name, ceili(main.event_left)]
	_ability_text(_turbo, "turbo", Pad.key(JOY_BUTTON_A, "Leertaste") + ": Turbo", main.turbo_wait)
	_ability_text(_pulse, "pulse", Pad.key(JOY_BUTTON_B, "E") + ": Magnetpuls", main.pulse_wait)
	_shown = lerpf(_shown, Game.money, 1.0 - exp(-12.0 * delta))
	if absf(_shown - Game.money) < 1.0:
		_shown = Game.money
	_money.text = Game.format_money(_shown)
	_pad_tick(delta)
	var cap := Game.capacity()
	_load_bar.max_value = cap
	_load_bar.value = count
	_load_label.text = ("Überladen! %d / %d   %d s" % [count, cap, ceili(main.over_left)]) if count > cap else "Voll! Ab zur Presse" if count >= cap else "Ladung %d / %d" % [count, cap]
	(_load_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Color(0.9, 0.35, 0.22) if count >= cap else Color(0.25, 0.65, 0.95)
	_series.visible = main.series > 0
	if _series.visible:
		_series.text = "Lieferserie %d   +%d %%   noch %d s" % [main.series, roundi(main.series_bonus() * 100), ceili(main.series_left)]
		_series.modulate = Color(1.0, 0.6, 0.45) if main.series_left < 15.0 else Color.WHITE
	_combo.visible = combo >= 5
	if _combo.visible:
		_combo.text = "Combo %d   +%d %%" % [combo, mini(combo, Game.combo_cap()) * 2]
		_combo.modulate.a = clampf(combo_left * 2.5, 0.0, 1.0)
		_combo.scale = Vector2.ONE * (1.0 + 0.2 * clampf(combo_left - 0.9, 0.0, 0.2) / 0.2)
	_tip.text = _current_tip()
	_tip_box.visible = _tip.text != ""
	var number := 0
	for id in Game.ORDER:
		var u: Dictionary = _buttons[id]
		var l: int = Game.lv(id)
		var maxed := Game.is_maxed(id)
		var ok := Game.can_buy(id)
		if not u["b"].visible and Game.is_visible(id):
			u["b"].visible = true
			if main.player.velocity != Vector3.ZERO: # nicht beim Laden
				Sfx.play("event", 1.3, -14)
		if not u["b"].visible:
			continue
		number += 1
		u["nr"] = number
		u["name"].text = ("%d  %s" % [number, Game.UPGRADES[id]["name"]]) if number < 10 else Game.UPGRADES[id]["name"]
		u["stat"].text = Game.stat_text(id, l) if maxed or id == "belt" else "%s → %s" % [Game.stat_text(id, l), Game.stat_text(id, l + 1)]
		u["star"].text = "" if Game.UPGRADES[id]["max"] <= Game.STAR else "Stufe %d%s" % [l, " ★" if (l + 1) % Game.STAR == 0 and not maxed and Game.STAR_IDS.has(id) else ""]
		u["cost"].text = "MAX" if maxed else Game.format_money(Game.cost(id))
		var part := 1.0 if maxed else clampf(Game.money / Game.cost(id), 0.0, 1.0)
		u["fill"].size = Vector2(u["b"].size.x * part, u["b"].size.y)
		u["fill"].visible = part > 0.03 and not maxed
		u["fill"].add_theme_stylebox_override("panel", u["ok"] if ok else u["wait"])


func _ability_text(l: Label, id: String, text: String, wait: float) -> void:
	l.visible = Game.lv(id) > 0
	l.text = text if wait <= 0.0 else Game.comma("%.1f s" % wait)
	l.modulate = Color(1, 1, 1, 1) if wait <= 0.0 else Color(1, 1, 1, 0.55)


func toggle_fullscreen() -> void:
	var full := get_window().mode == Window.MODE_FULLSCREEN
	get_window().mode = Window.MODE_WINDOWED if full else Window.MODE_FULLSCREEN


func toast(text: String) -> void:
	_toasts.append(text)


## Upgrades mit dem Steuerkreuz wählen; Kaufknopf halten kauft weiter.
func _pad_tick(delta: float) -> void:
	var b: Button = _buttons[_selected]["b"]
	if not b.visible:
		_select(1)
		b = _buttons[_selected]["b"]
	_cursor.visible = Pad.active and b.visible and not get_tree().paused
	if not _cursor.visible:
		return
	_cursor.global_position = b.global_position - Vector2(4, 4)
	_cursor.size = b.size + Vector2(8, 8)
	_cursor_hint.text = "" if Game.is_maxed(_selected) else Pad.key(JOY_BUTTON_X, "") + ": kaufen"
	if not Pad.down(JOY_BUTTON_X):
		_hold = 0.0
		return
	_hold = minf(_hold + delta, 0.6) # ohne Geld nichts aufstauen
	if _hold > 0.5 and Game.can_buy(_selected):
		_hold -= 0.14
		_try_buy(_selected)


func _select(step: int) -> void:
	var i := Game.ORDER.find(_selected)
	for n in Game.ORDER.size():
		i = posmod(i + step, Game.ORDER.size())
		if _buttons[Game.ORDER[i]]["b"].visible:
			_selected = Game.ORDER[i]
			return


func _on_device() -> void:
	_full_btn.text = "Vollbild an/aus" if Pad.active else "Vollbild an/aus (F11)"
	if not _menu.visible:
		return
	if Pad.active:
		_first.grab_focus()
	else:
		get_viewport().gui_release_focus()


func _unhandled_input(event: InputEvent) -> void:
	var j := event as InputEventJoypadButton
	if j == null or not j.pressed:
		return
	var b := j.button_index
	if main.office.visible:
		if b == JOY_BUTTON_B or b == JOY_BUTTON_Y or b == JOY_BUTTON_START:
			main.office.close()
	elif _menu.visible:
		if b == JOY_BUTTON_B or b == JOY_BUTTON_START:
			toggle_menu()
	elif _ending.visible and (b == JOY_BUTTON_A or b == JOY_BUTTON_B):
		_ending.visible = false
	elif b == JOY_BUTTON_START:
		toggle_menu()
	elif b == JOY_BUTTON_Y and _company.visible:
		main.office.open()
	elif b == JOY_BUTTON_DPAD_UP or b == JOY_BUTTON_DPAD_DOWN:
		_select(-1 if b == JOY_BUTTON_DPAD_UP else 1)
		Sfx.play("clink", 1.4, -22)
	elif b == JOY_BUTTON_X and _buttons[_selected]["b"].visible:
		_hold = 0.0
		_try_buy(_selected)
	else:
		return
	get_viewport().set_input_as_handled()


func _current_tip() -> String:
	if Pad.active and Game.tutorial_step == 0:
		return "Lauf mit dem linken Stick über den Schrott. Du hebst ihn von selbst auf."
	if Game.tutorial_step >= TIPS.size() or Game.tutorial_step == 4 and Game.vehicle > 0:
		return ""
	if Game.tutorial_step == 5:
		if Game.vehicle < 2:
			return ""
		if main.player.lifted:
			return "Bring das Wrack zur Presse, sie zerlegt es komplett."
		if Game.vehicle == 2:
			return "Fahr mit der Gabel an eine Waschmaschine. So hebst du sie auf."
	return TIPS[Game.tutorial_step]


func _next_goal() -> String:
	if Game.vehicle < Game.MAGNET and (Game.zones_open[1] or Game.vehicle_cost() < Game.ZONES[1]["cost"]):
		return "%s kaufen (%s), links im Hof" % [Game.VEHICLES[Game.vehicle + 1]["name"], Game.format_money(Game.vehicle_cost())]
	for i in [1, 2]:
		if not Game.zones_open[i]:
			return "%s öffnen (%s)" % [Game.ZONES[i]["name"], Game.format_money(Game.ZONES[i]["cost"])]
	for i in [3, 4]:
		if Game.zones_open[i]:
			continue
		var need: int = Game.ZONES[i]["shares"]
		if not Game.zone_locked(i):
			return "%s öffnen (%s)" % [Game.ZONES[i]["name"], Game.format_money(Game.ZONES[i]["cost"])]
		if i == 4 and Game.rocket_parts < 2 and Game.stats["launches"] == 0:
			break # erst die Rakete anfangen
		if Game.shares + Game.shares_on_sale() >= need:
			return "Firma verkaufen, dann ist der Weg zum %s frei" % Game.ZONES[i]["name"]
		return "%d Anteile für das Gebiet %s (du: %d, Verkauf jetzt: +%d)" % [need, Game.ZONES[i]["name"], Game.shares, Game.shares_on_sale()]
	return "Mondrakete bauen: %s (%s)" % [Game.ROCKET_PARTS[mini(Game.rocket_parts, 4)], Game.format_money(Game.rocket_cost())]


func _make_ending(root: Control) -> void:
	_ending = PanelContainer.new()
	_ending.add_theme_stylebox_override("panel", _style(Color(0.05, 0.06, 0.12, 0.94), 18, 36))
	_ending.set_anchors_preset(Control.PRESET_CENTER)
	_ending.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_ending.grow_vertical = Control.GROW_DIRECTION_BOTH
	_ending.visible = false
	root.add_child(_ending)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	_ending.add_child(v)
	_ending_text = _label(v, 26, Color.WHITE)
	_ending_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_button(v, "Weiterspielen", func() -> void: _ending.visible = false)


func show_ending() -> void:
	var n: int = Game.stats["launches"]
	_ending_text.text = "%s\n\nVom Hinterhof bis zum Mond in %d Stunden und %d Minuten.\n%d Wracks zerlegt, %d Würfel verkauft, %d-mal die Firma verkauft.\n\nDein Einkommen ist jetzt dauerhaft %s-mal so hoch.\nDie nächste Rakete wartet schon." % [
		"Geschafft! Deine Rakete ist auf dem Mond." if n == 1 else "Rakete Nummer %d ist gelandet!" % n,
		int(Game.play_time / 3600.0), int(Game.play_time / 60.0) % 60, Game.stats["wrecks"], Game.stats["cubes"], Game.stats["sales"], Game.format_number(pow(Game.LAUNCH_BONUS, n))]
	_ending.visible = true


func _make_menu(root: Control) -> void:
	_menu = ColorRect.new()
	(_menu as ColorRect).color = Color(0, 0, 0, 0.55)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.visible = false
	root.add_child(_menu)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	center.add_child(v)
	var title := _label(v, 44, Color.WHITE)
	title.text = "Pause"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_first = _menu_button(v, "Weiter", toggle_menu)
	_full_btn = _menu_button(v, "Vollbild an/aus (F11)", toggle_fullscreen)
	_rumble_btn = _menu_button(v, "", func() -> void:
		Pad.toggle_rumble()
		_rumble_btn.text = "Vibration: " + ("an" if Pad.rumble else "aus"))
	_rumble_btn.text = "Vibration: " + ("an" if Pad.rumble else "aus")
	_menu_button(v, "Ton an/aus", func() -> void: AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0)))
	_menu_button(v, "Position zurücksetzen", func() -> void:
		main.reset_position()
		toggle_menu())
	_reset_btn = _menu_button(v, "Diesen Slot neu anfangen", _on_reset)
	_menu_button(v, "Zum Titelbildschirm", func() -> void:
		Game.leave_slot()
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/title.tscn"))
	_menu_button(v, "Speichern und beenden", func() -> void:
		Game.save_game()
		get_tree().quit())


func _menu_button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(360, 56)
	b.add_theme_font_size_override("font_size", 23)
	b.add_theme_stylebox_override("focus", focus_style(10))
	b.pressed.connect(action)
	parent.add_child(b)
	return b


static func focus_style(radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.set_border_width_all(4)
	s.border_color = Color(1.0, 0.86, 0.35)
	s.set_corner_radius_all(radius)
	s.set_expand_margin_all(3)
	return s


func _on_reset() -> void:
	if not _reset_armed:
		_reset_armed = true
		_reset_btn.text = "Wirklich alles löschen?"
		return
	Game.reset_values()
	Game.save_game()
	if Mobile.web:
		Mobile.change_scene(get_tree(), "res://scenes/main.tscn")
		return
	get_tree().paused = false
	get_tree().reload_current_scene()


func toggle_menu() -> void:
	_menu.visible = not _menu.visible
	_reset_armed = false
	_reset_btn.text = "Diesen Slot neu anfangen"
	get_tree().paused = _menu.visible
	if _menu.visible and Pad.active:
		_first.grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.keycode == KEY_F11:
		toggle_fullscreen()
	elif main.office.visible:
		if k.keycode == KEY_ESCAPE or k.physical_keycode == KEY_F:
			main.office.close()
	elif k.keycode == KEY_ESCAPE:
		toggle_menu()
	elif k.physical_keycode == KEY_F and _company.visible and not _menu.visible:
		main.office.open()
	elif not _menu.visible and k.physical_keycode >= KEY_1 and k.physical_keycode <= KEY_9:
		for id in Game.ORDER:
			if _buttons[id]["b"].visible and _buttons[id]["nr"] == k.physical_keycode - KEY_0:
				_try_buy(id)
				return
