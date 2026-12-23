class_name Shapes
## Lädt die Blender-Modelle aus models/ und baut einfache Hilfsformen.

const ITEM_MODELS := {
	"can": ["can_a", "can_b", "can_c"],
	"gear": ["gear_a", "gear_b", "gear_c"],
	"coil": ["coil_a", "coil_b"],
	"battery": ["battery"], "motor": ["motor"], "chip": ["chip"], "titan": ["titan"],
	"rocket": ["rocket"], "star": ["star"], "plasma": ["plasma"], "anti": ["anti"],
}
## Wie stark ein Material verschlissen ist. Was hier fehlt, bleibt sauber.
const WEAR := {
	"Yellow": 0.38, "Blue": 0.42, "Warn": 0.45, "Dark": 0.3, "Red": 0.35, "Green": 0.32, "Cream": 0.28,
	"Steel": 0.35, "Tin": 0.35, "Iron": 0.4, "Rust": 0.8, "Copper": 0.2, "LabelRed": 0.4, "LabelTeal": 0.4,
	"Paint": 0.5, "White": 0.36, "Titan": 0.2, "Orange": 0.38, "BattGreen": 0.28, "Board": 0.1, "Rock": 0.1, "Rubber": 0.1,
	"Hull": 0.12, "HullOrange": 0.14, "HullTitan": 0.08, "LabWhite": 0.06,
}

static var _mats := {}
static var _meshes := {}
static var _textures := {}
static var _worn := {}


static func mat(color: Color, metallic := 0.0, rough := 0.7, glow := 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [color.to_html(), metallic, rough, glow]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.metallic = metallic
		m.roughness = rough
		if color.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = glow
		_mats[key] = m
	return _mats[key]


static func add(parent: Node3D, mesh: Mesh, material: Material, pos := Vector3.ZERO, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func cyl(r: float, h: float, top := -1.0, seg := 16) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.bottom_radius = r
	m.top_radius = r if top < 0.0 else top
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return m


static func torus(inner: float, outer: float) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 20
	m.ring_segments = 8
	return m


## Instanz eines Modells; paint färbt einteilige Modelle komplett um.
static func model(parent: Node3D, id: String, pos := Vector3.ZERO, rot_deg := Vector3.ZERO, size := Vector3.ONE, paint := Color.TRANSPARENT) -> Node3D:
	var n: Node3D = (load("res://models/%s.glb" % id) as PackedScene).instantiate()
	n.position = pos
	n.rotation_degrees = rot_deg
	n.scale = size
	parent.add_child(n)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		_weather(mi.mesh)
		if paint.a > 0.0:
			for i in mi.mesh.get_surface_count():
				if mi.mesh.surface_get_material(i) and mi.mesh.surface_get_material(i).resource_name == "Paint":
					mi.set_surface_override_material(i, _painted(paint))
	return n


static func item_mesh(kind: String, cube := false) -> Mesh:
	var id: String = "cube_" + kind if cube else ITEM_MODELS[kind].pick_random()
	if not _meshes.has(id):
		var n: Node = (load("res://models/%s.glb" % id) as PackedScene).instantiate()
		var mi: MeshInstance3D = n if n is MeshInstance3D else n.find_children("*", "MeshInstance3D", true, false)[0]
		_meshes[id] = mi.mesh
		_weather(mi.mesh)
		n.free()
	return _meshes[id]


static func gold_material() -> StandardMaterial3D:
	return mat(Color(1.0, 0.72, 0.12), 0.8, 0.22, 0.55)


## Textur mit Mipmaps, damit sie in der Ferne nicht flimmert.
static func texture(id: String) -> Texture2D:
	if not _textures.has(id):
		var path := "res://%s/%s.png" % ["textures_handy" if Mobile.on else "textures", id]
		var img := (load(path) as Texture2D).get_image()
		if img == null: # ohne Grafikausgabe (Tests)
			return load(path)
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		_textures[id] = ImageTexture.create_from_image(img)
	return _textures[id]


## baked = das Modell bringt Eckfarben aus Blender mit; Grundkörper haben keine.
static func worn(c: Color, metallic: float, rough: float, wear: float, baked := true) -> ShaderMaterial:
	var key := "%s|%s|%s|%s|%s" % [c.to_html(), metallic, rough, wear, baked]
	if not _worn.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/worn.gdshader")
		m.set_shader_parameter("base_color", c)
		m.set_shader_parameter("metallic", metallic)
		m.set_shader_parameter("roughness", rough)
		m.set_shader_parameter("wear", wear)
		m.set_shader_parameter("edges", 1.0 if baked else 0.0)
		m.set_shader_parameter("mask_tex", texture("wear_mask"))
		m.set_shader_parameter("normal_tex", texture("wear_normal"))
		_worn[key] = m
	return _worn[key]


static func _painted(c: Color) -> ShaderMaterial:
	return worn(c, 0.15, 0.55, WEAR["Paint"])


## Tauscht die einfachen Blender-Materialien gegen die verschlissenen aus.
static func _weather(mesh: Mesh) -> void:
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i) as StandardMaterial3D
		if m == null:
			continue
		m.vertex_color_use_as_albedo = false
		if m.resource_name == "Wood":
			m.albedo_texture = texture("wood_albedo")
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(0.5, 1.4, 1.4)
		elif WEAR.has(m.resource_name):
			var w := worn(m.albedo_color, m.metallic, m.roughness, WEAR[m.resource_name]).duplicate() as ShaderMaterial if m.resource_name == "Paint" else worn(m.albedo_color, m.metallic, m.roughness, WEAR[m.resource_name])
			w.resource_name = m.resource_name
			mesh.surface_set_material(i, w)
	if Mobile.on:
		Mobile.merge(mesh as ArrayMesh)


static func label(parent: Node3D, text: String, pos: Vector3, size := 64, color := Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = int(size * 0.3)
	l.outline_modulate = Color(0.08, 0.08, 0.12, 0.9)
	l.modulate = color
	l.pixel_size = 0.01
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos
	parent.add_child(l)
	return l
