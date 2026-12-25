class_name SplitView
extends CanvasLayer
## Koop-Kamera: Nah beieinander teilen sich beide Spieler ein Bild. Entfernen sie sich, teilt eine Linie
## quer zwischen ihnen das Bild, und jeder hat seine eigene Kamera. Der Übergang ist fließend, weil beide
## Kameras im Moment der Trennung auf denselben Punkt schauen.

const WIDE := 0.50  ## erlaubter Abstand im gemeinsamen Bild, als Anteil von Breite und Höhe
const HIGH := 0.46
const BACK := 1.12  ## etwas weiter weg als allein

var cam: Camera3D   ## Spieler 1 oder beide
var cam2: Camera3D
var apart := 0.0    ## 0 = gemeinsames Bild, 1 = voll geteilt
var _view: SubViewport
var _rect: TextureRect
var _mat: ShaderMaterial


func setup(first: Camera3D) -> void:
	layer = 0 # unter der Anzeige
	cam = first
	_view = SubViewport.new()
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	cam2 = Camera3D.new()
	cam2.fov = cam.fov
	cam2.far = cam.far
	cam2.h_offset = cam.h_offset
	cam2.basis = cam.basis
	_view.add_child(cam2)
	cam2.make_current()
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/split.gdshader")
	_rect = TextureRect.new()
	_rect.texture = _view.get_texture()
	_rect.material = _mat
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.visible = false
	add_child(_rect)
	get_window().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var w := get_window()
	_view.size = Vector2i(maxi(w.size.x, 2), maxi(w.size.y, 2))
	_view.msaa_3d = w.msaa_3d


func tick(main: Node, zoom: float, jitter: Vector3, delta: float) -> void:
	zoom *= BACK
	var a: Player = main.players[0]
	var b: Player = main.players[1]
	var offset: Vector3 = main.CAM_OFFSET
	var between := b.focus - a.focus
	between.y = 0.0
	# Abstand der beiden, so wie er auf dem Bildschirm aussieht (in Metern am Blickpunkt)
	var size := Vector2(_view.size)
	var height: float = 2.0 * offset.length() * zoom * tan(deg_to_rad(main._fov) * 0.5)
	var width := height * size.x / size.y
	var seen := Vector2(between.dot(cam.basis.x), between.dot(cam.basis.y))
	var far := Vector2(seen.x / (width * WIDE), seen.y / (height * HIGH)).length()
	var look_a := a.focus + between * 0.5
	var look_b := look_a
	if far > 1.0:
		look_a = a.focus + between * (0.5 / far)
		look_b = b.focus - between * (0.5 / far)
	apart = clampf((far - 1.0) * 2.5, 0.0, 1.0)
	_rect.visible = far > 1.0
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if far > 1.0 else SubViewport.UPDATE_DISABLED
	var view_both := maxf(a.rocket_view, b.rocket_view)
	_aim(cam, main, look_a, lerpf(view_both, a.rocket_view, apart), zoom, jitter, a.dash > 0.0, delta)
	_aim(cam2, main, look_b, lerpf(view_both, b.rocket_view, apart), zoom, jitter, b.dash > 0.0, delta)
	if far > 1.0:
		_mat.set_shader_parameter("size", size)
		_mat.set_shader_parameter("center", Vector2(0.5 - cam.h_offset / width, 0.5))
		_mat.set_shader_parameter("normal", Vector2(seen.x, -seen.y).normalized())
		_mat.set_shader_parameter("line", size.y / 900.0 * 3.0 * apart)


func _aim(c: Camera3D, main: Node, focus: Vector3, view: float, zoom: float, jitter: Vector3, dash: bool, delta: float) -> void:
	c.position = main._look(focus, view) + main.CAM_OFFSET * (zoom + 0.35 * view) + jitter
	# Der Turbo weitet das Bild nur bei getrennten Ansichten, sonst ruckelt es für den anderen mit
	c.fov = lerpf(c.fov, main._fov * (1.0 + (0.1 * apart if dash else 0.0)), 1.0 - exp(-8.0 * delta))


## Kamera und Mausposition aus Sicht des Spielers, für das Fahren mit der Maus.
func camera_of(index: int) -> Camera3D:
	return cam if index == 0 else cam2


func to_view(index: int, mouse: Vector2) -> Vector2:
	return mouse if index == 0 else mouse * Vector2(_view.size) / _rect.get_viewport_rect().size
