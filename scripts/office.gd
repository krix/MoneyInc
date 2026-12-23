class_name Office
extends CanvasLayer
## Firmenbüro: Anteile ausgeben, Firma verkaufen, Meilensteine ansehen. Pausiert das Spiel.

var _rows := {}
var _head: Label
var _sale: Label
var _sell: Button
var _armed := false
var _close: Button
var _goals: RichTextLabel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.06, 0.78)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(Color(0.09, 0.10, 0.15, 0.98), 18, 26))
	center.add_child(panel)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 32)
	panel.add_child(cols)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	cols.add_child(left)
	_text(left, "Firmenbüro", 34, Color(1.0, 0.86, 0.4))
	_head = _text(left, "", 19, Color(0.85, 0.9, 1.0))
	for id in Game.PERK_ORDER:
		var b := Button.new()
		b.custom_minimum_size = Vector2(620, 50)
		b.focus_mode = Control.FOCUS_ALL
		b.add_theme_stylebox_override("focus", Hud.focus_style(10))
		b.pressed.connect(func() -> void: _buy(id))
		for state: Array in [["normal", Color(0.16, 0.19, 0.28)], ["hover", Color(0.24, 0.29, 0.42)], ["pressed", Color(0.10, 0.12, 0.18)], ["disabled", Color(0.12, 0.13, 0.18)]]:
			b.add_theme_stylebox_override(state[0], _style(state[1], 9, 0))
		left.add_child(b)
		var n := _text(b, "", 19, Color.WHITE)
		n.position = Vector2(14, 3)
		var d := _text(b, "", 15, Color(0.75, 0.82, 0.92))
		d.position = Vector2(14, 27)
		var c := _text(b, "", 19, Color(1.0, 0.86, 0.4))
		c.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		c.offset_left = -180
		c.offset_right = -14
		c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_rows[id] = {"b": b, "name": n, "text": d, "cost": c}

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.custom_minimum_size = Vector2(430, 0)
	cols.add_child(right)
	_text(right, "Firma verkaufen", 26, Color(1.0, 0.86, 0.4))
	_sale = _text(right, "", 18, Color(0.9, 0.93, 1.0))
	_sale.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sale.custom_minimum_size = Vector2(430, 0)
	_sell = Button.new()
	_sell.custom_minimum_size = Vector2(430, 58)
	_sell.focus_mode = Control.FOCUS_ALL
	_sell.add_theme_stylebox_override("focus", Hud.focus_style(10))
	_sell.add_theme_font_size_override("font_size", 20)
	_sell.add_theme_stylebox_override("normal", _style(Color(0.62, 0.36, 0.06), 10, 8))
	_sell.add_theme_stylebox_override("hover", _style(Color(0.80, 0.48, 0.10), 10, 8))
	_sell.add_theme_stylebox_override("disabled", _style(Color(0.16, 0.16, 0.19), 10, 8))
	_sell.pressed.connect(_on_sell)
	right.add_child(_sell)
	_text(right, "Meilensteine", 26, Color(1.0, 0.86, 0.4))
	_goals = RichTextLabel.new()
	_goals.bbcode_enabled = true
	_goals.fit_content = true
	_goals.scroll_active = false
	_goals.custom_minimum_size = Vector2(430, 0)
	_goals.add_theme_font_size_override("normal_font_size", 16)
	right.add_child(_goals)
	_close = Button.new()
	var close_b := _close
	close_b.custom_minimum_size = Vector2(430, 50)
	close_b.focus_mode = Control.FOCUS_ALL
	close_b.add_theme_stylebox_override("focus", Hud.focus_style(10))
	close_b.add_theme_font_size_override("font_size", 20)
	close_b.pressed.connect(close)
	right.add_child(close_b)
	Pad.changed.connect(_on_device)
	# Feste Wege fürs Steuerkreuz: links die Fähigkeiten, rechts Verkaufen und Weiterspielen
	var first: Button = _rows[Game.PERK_ORDER[0]]["b"]
	for id in Game.PERK_ORDER:
		_rows[id]["b"].focus_neighbor_right = _sell.get_path()
	_sell.focus_neighbor_left = first.get_path()
	_sell.focus_neighbor_top = _sell.get_path()
	_sell.focus_neighbor_bottom = _close.get_path()
	_close.focus_neighbor_top = _sell.get_path()
	_close.focus_neighbor_left = first.get_path()
	if Mobile.on:
		center.visible = false
		_mobile(panel, left, right)


## Handyfassung: bildschirmfüllend, zum Wischen, hochkant in einer Spalte.
func _mobile(panel: PanelContainer, left: VBoxContainer, right: VBoxContainer) -> void:
	panel.reparent(self, false)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	var old := panel.get_child(0)
	panel.remove_child(old)
	panel.add_child(v)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var cols := BoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 24)
	scroll.add_child(cols)
	for side: VBoxContainer in [right, left]:
		side.reparent(cols, false)
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.custom_minimum_size.x = 0
		for c: Control in side.get_children():
			c.custom_minimum_size.x = 0
			c.mouse_filter = Control.MOUSE_FILTER_PASS if c is Button else Control.MOUSE_FILTER_IGNORE
	old.queue_free()
	right.move_child(_sell, 2)
	cols.move_child(left, 0)
	_head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for id in _rows:
		_rows[id]["b"].custom_minimum_size.y = 60
		_rows[id]["name"].position.y = 6
		_rows[id]["text"].position.y = 32
	_close.reparent(v, false)
	_close.custom_minimum_size.y = 62
	var fit := func() -> void:
		var s := get_viewport().get_visible_rect().size
		var e := Mobile.insets(get_viewport())
		cols.vertical = Mobile.portrait(s)
		panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
		panel.position = Vector2(e.x + 6, e.y + 6)
		panel.size = Vector2(s.x - e.x - e.z - 12, s.y - e.y - e.w - 12)
	get_viewport().size_changed.connect(fit)
	panel.resized.connect(fit, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	fit.call()


func _style(c: Color, radius: int, margin: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	return s


func _text(parent: Node, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func open() -> void:
	_armed = false
	visible = true
	get_tree().paused = true
	_refresh()
	_on_device()


## Beim Wechsel auf den Controller braucht das Büro einen markierten Knopf.
func _on_device() -> void:
	_close.text = "Weiterspielen" if Mobile.on and not Pad.active else "Weiterspielen (%s)" % Pad.key(JOY_BUTTON_B, "F")
	if not visible:
		return
	if Pad.active:
		(_rows[Game.PERK_ORDER[0]]["b"] as Button).grab_focus()
	else:
		get_viewport().gui_release_focus()


func close() -> void:
	visible = false
	get_tree().paused = false


func _buy(id: String) -> void:
	if Game.buy_perk(id):
		get_parent()._sync_machines()
		Sfx.play("upgrade", 1.1, -6)
	else:
		Sfx.play("full", 1.0, -12)
	_refresh()


func _refresh() -> void:
	_head.text = "%d Anteile frei, %d insgesamt (Einkommen %s, auch wenn sie ausgegeben sind)" % [Game.shares_free(), Game.shares, Game.times(Game.share_mult())]
	for id in Game.PERK_ORDER:
		var r: Dictionary = _rows[id]
		var p: Dictionary = Game.PERKS[id]
		var l := Game.perk(id)
		var c := Game.perk_cost(id)
		r["name"].text = "%s   %d/%d" % [p["name"], l, p["costs"].size()]
		r["text"].text = p["text"][mini(l, p["text"].size() - 1)]
		r["cost"].text = "Fertig" if c < 0 else ("1 Anteil" if c == 1 else "%d Anteile" % c)
		r["b"].disabled = c < 0 or Game.shares_free() < c
		r["b"].modulate = Color(0.6, 0.95, 0.65) if c < 0 else (Color.WHITE if Game.shares_free() >= c else Color(1, 1, 1, 0.6))
	var gain := Game.shares_on_sale()
	_sell.disabled = gain == 0
	if gain == 0:
		_sale.text = "Ab %s Umsatz in dieser Firma kannst du verkaufen. Bisher: %s." % [Game.format_money(Game.SELL_COMPANY_AT), Game.format_money(Game.run_earned)]
		_sell.text = "Noch nicht möglich"
	else:
		var now := 1.0 + Game.SHARE_BONUS * Game.shares
		var then := 1.0 + Game.SHARE_BONUS * (Game.shares + gain)
		_sale.text = "Verkauft wird alles, auch deine Fahrzeuge: Du beginnst wieder %s im Hinterhof, auch der Ruf fängt neu an. Du behältst Anteile, Fähigkeiten, Meilensteine und Raketenteile. Anteilsbonus: %s-fach wird %s-fach.\nNächster Anteil bei %s Umsatz." % [
			"mit dem Magnetfahrzeug" if Game.perk("fleet") > 3 else "zu Fuß",
			Game.comma("%.1f" % now), Game.comma("%.1f" % then), Game.format_money(Game.earned_for_shares(gain + 1))]
		_sell.text = "Sicher? Noch einmal klicken" if _armed else "Verkaufen: +%d Anteile" % gain
	var lines := PackedStringArray()
	lines.append("%d von %d, zusammen +%d %% Einkommen" % [Game.milestones, Game.MILESTONES.size(), roundi(Game.milestones * Game.MILESTONE_BONUS * 100)])
	# je Zähler nur das nächste offene Ziel
	var seen := {}
	for m in Game.MILESTONES:
		if Game.stats[m[0]] < m[1] and not seen.has(m[0]):
			seen[m[0]] = true
			lines.append("[color=#b8c4d8]%s[/color]  %d/%d" % [m[2], Game.stats[m[0]], m[1]])
	_goals.text = "\n".join(lines)


func _on_sell() -> void:
	if not _armed:
		_armed = true
		_refresh()
		return
	Game.sell_company()
	if Mobile.web:
		Mobile.change_scene(get_tree(), "res://scenes/main.tscn")
		return
	get_tree().paused = false
	get_tree().reload_current_scene()
