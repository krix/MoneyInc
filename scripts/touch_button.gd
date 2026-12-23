class_name TouchButton
extends Control
## Runder Knopf für den Daumen (Turbo, Magnetpuls). Reagiert auf jeden Finger, auch während der andere lenkt.

signal pressed

var text := ""
var ready_part := 1.0   ## 0 bis 1, wie weit die Abklingzeit vorbei ist
var color := Color(0.25, 0.65, 0.95)
var _down := 0.0
var _drawn := Vector2(-1, -1)


func _process(delta: float) -> void:
	_down = move_toward(_down, 0.0, delta * 5.0)
	var now := Vector2(_down, ready_part)
	if now != _drawn:
		_drawn = now
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var t := event as InputEventScreenTouch
	var m := event as InputEventMouseButton
	if t and t.pressed or m and m.pressed and m.device != InputEvent.DEVICE_ID_EMULATION:
		_down = 1.0
		pressed.emit()
		accept_event()


func _draw() -> void:
	var r := size.x * 0.5
	var c := size * 0.5
	var full := ready_part >= 1.0
	draw_circle(c, r, Color(0.06, 0.07, 0.11, 0.75), true, -1.0, true)
	draw_circle(c, r * (0.86 - 0.08 * _down), Color(color, 0.85 if full else 0.25), true, -1.0, true)
	draw_arc(c, r * 0.94, -PI / 2, -PI / 2 + TAU * ready_part, 40, Color.WHITE if full else color, 4.0, true)
	var font := get_theme_default_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string_outline(font, c + Vector2(-w / 2, 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(0, 0, 0, 0.6))
	draw_string(font, c + Vector2(-w / 2, 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 1.0 if full else 0.6))
