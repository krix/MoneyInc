class_name Station
extends Node3D
## Gemeinsame Basis für Presse und Verkaufspunkt: Bodenfläche, die beim Drauffahren leuchtet.

var radius := 3.0
var active := false
var paying := false       ## Spieler hat auf der Fläche angehalten
var locked := false       ## nach einem Kauf: erst verlassen und wiederkommen
var _stay := 0.0
var _last: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _inside: Array[bool] = [false, false] ## je Spieler
var zone_offset := Vector3.ZERO
var _zone_mat: StandardMaterial3D
var _color := Color.WHITE


func make_zone(color: Color, r: float, offset := Vector3.ZERO) -> void:
	radius = r
	_color = color
	zone_offset = offset
	_zone_mat = StandardMaterial3D.new()
	_zone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_zone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_zone_mat.albedo_color = Color(color, 0.18)
	var disc := Shapes.add(self, Shapes.cyl(r, 0.02, r, 48), _zone_mat, offset + Vector3(0, 0.03, 0))
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring := Shapes.torus(r - 0.09, r)
	ring.rings = 64
	Shapes.add(self, ring, Shapes.mat(color, 0, 0.5, 0.8), offset + Vector3(0, 0.03, 0))


func zone_center() -> Vector3:
	return position + zone_offset


## Steht dieser Spieler auf der Fläche?
func holds(index: int) -> bool:
	return _inside[index]


func update_zone(spots: Array[Vector3], delta: float) -> void:
	active = false
	var still := false
	for i in spots.size():
		var d := spots[i] - zone_center()
		d.y = 0
		_inside[i] = d.length() < radius
		active = active or _inside[i]
		still = still or _inside[i] and spots[i].distance_to(_last[i]) < 1.5 * delta
		_last[i] = spots[i]
	# Nur wer anhält, zahlt: im Vorbeifahren soll kein Geld verschwinden
	_stay = _stay + delta if active and (still or paying) else 0.0
	if not active:
		locked = false
	paying = _stay > 0.25 and not locked
	var a := move_toward(_zone_mat.albedo_color.a, 0.4 if active else 0.18, delta * 2.0)
	_zone_mat.albedo_color = Color(_color, a)
