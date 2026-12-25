class_name HudCoop
extends Hud
## Anzeige für zwei Spieler: je ein Feld mit Ladung, Turbo und Puls. Geld, Auftrag und Upgrades sind gemeinsam.

const WIDE := 400.0
var _boxes: Array[Dictionary] = []
var _swap: Button


func _ready() -> void:
	super()
	var root := _load_bar.get_parent() as Control
	for i in 2:
		_boxes.append(_player_box(root, i, -230.0 if i == 0 else 230.0))
	_series.reparent(root, false)
	root.move_child(_series, _load_bar.get_index()) # unter Menü und Büro
	_series.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_series.offset_left = -300
	_series.offset_right = 300
	_series.offset_top = -132
	_series.offset_bottom = -106
	_toast.offset_top = -176
	_load_bar.visible = false
	_swap = _menu_button(_first.get_parent(), "", Pad.swap_seats)
	_swap.get_parent().move_child(_swap, _full_btn.get_index())
	Pad.joined.connect(func(seat: int) -> void: toast("Spieler %d spielt jetzt mit dem Controller" % (seat + 1)))
	_on_device()
	if Game.tutorial_step > 0:
		toast(_controls())


func _player_box(root: Control, index: int, x: float) -> Dictionary:
	var color := Player.COLORS[index]
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.offset_left = x - WIDE / 2
	bar.offset_right = x + WIDE / 2
	bar.offset_top = -60
	bar.offset_bottom = -24
	var back := _style(Color(0.08, 0.09, 0.13, 0.82), 10, 0)
	back.border_color = color
	back.border_width_left = 8
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", _style(Color(color, 0.75), 10, 0))
	root.add_child(bar)
	root.move_child(bar, _load_bar.get_index())
	var text := _label(bar, 20, Color.WHITE)
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var skills: Array[Label] = []
	for n in 2:
		var l := _ability(root, 0.0)
		l.offset_left = x - WIDE / 2 + n * (WIDE / 2 + 3)
		l.offset_right = l.offset_left + WIDE / 2 - 3
		l.offset_top = -100
		l.offset_bottom = -66
		l.add_theme_font_size_override("font_size", 16)
		root.move_child(l, _load_bar.get_index())
		skills.append(l)
	return {"bar": bar, "text": text, "turbo": skills[0], "pulse": skills[1]}


func refresh(delta: float) -> void:
	super(delta)
	_load_bar.visible = false
	_turbo.visible = false
	_pulse.visible = false
	var cap := Game.capacity()
	for p: Player in main.players:
		var box: Dictionary = _boxes[p.index]
		var bar: ProgressBar = box["bar"]
		var n := p.cargo.size()
		bar.max_value = cap
		bar.value = n
		box["text"].text = "Spieler %d   %s" % [p.index + 1, "Überladen! %d/%d  %d s" % [n, cap, ceili(p.over_left)] if n > cap else "Voll! Ab zur Presse" if n >= cap else "%d / %d" % [n, cap]]
		(bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Color(0.9, 0.35, 0.22) if n >= cap else Color(Player.COLORS[p.index], 0.75)
		_ability_text(box["turbo"], "turbo", Pad.seat_key(p.index, JOY_BUTTON_A, ["Leertaste", "Leertaste", "Enter"]) + ": Turbo", p.turbo_wait)
		_ability_text(box["pulse"], "pulse", Pad.seat_key(p.index, JOY_BUTTON_B, ["E", "E", "Strg rechts"]) + ": Puls", p.pulse_wait)


func _controls() -> String:
	if Pad.shared_keyboard():
		return "Spieler 1: WASD   Spieler 2: Pfeiltasten   Controller: Knopf drücken zum Einsteigen"
	var parts := PackedStringArray()
	for i in 2:
		parts.append("Spieler %d: %s" % [i + 1, "Controller" if Pad.seats[i] >= 0 else "Tastatur und Maus"])
	return "   ".join(parts)


func _current_tip() -> String:
	if Game.tutorial_step == 0:
		return "Lauft über den Schrott, ihr hebt ihn von selbst auf.\n" + _controls()
	if Game.tutorial_step == 5 and main.players[1].lifted:
		return "Bring das Wrack zur Presse, sie zerlegt es komplett."
	return super()


func _on_device() -> void:
	super()
	if _swap:
		_swap.text = "Geräte tauschen"
		_swap.disabled = Pad.shared_keyboard()
