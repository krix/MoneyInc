class_name Mobile
## Alles, was nur für die Handy- und Browserversion gilt. Auf dem PC ist `on` falsch und nichts davon läuft.
## Zum Ausprobieren am PC: godot --path . --rendering-method gl_compatibility -- --mobile

static var web := OS.has_feature("web")
static var on := web or OS.get_cmdline_user_args().has("--mobile")
const SHORT_SIDE := 560 ## kurze Bildschirmseite eines Handys in Oberflächen-Einheiten


## Stand der Browserversion als Datum mit Uhrzeit, steht auf der Startseite und im Pausenmenü
static func version_label(parent: Control) -> void:
	var l := Label.new()
	l.text = "Version " + (str(JavaScriptBridge.eval("window.miVersion || ''")) if web else "am PC")
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	parent.add_child(l)
	var fit := func() -> void:
		l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_bottom = -insets(parent.get_viewport()).w - 6.0
		l.offset_top = l.offset_bottom - 22.0
	parent.resized.connect(fit)
	fit.call()


static func setup(window: Window) -> void:
	_fit(window)
	if not window.size_changed.is_connected(_fit):
		window.size_changed.connect(_fit.bind(window))
	high = OS.get_cmdline_user_args().has("--hoch")
	if web:
		high = str(JavaScriptBridge.eval("localStorage.getItem('moneyinc:grafik') || ''")) == "hoch"
		if step == 0: # beim letzten Mal war es zu viel: eine Stufe besser als zuletzt anfangen
			step = clampi(int(str(JavaScriptBridge.eval("localStorage.getItem('moneyinc:stufe') || '0'"))) - 1, 0, STEPS.size() - 1)
			quality = STEPS[step][0]
			shadows = STEPS[step][1]
	apply(window)


## Auf Tablets und Rechnern ist mehr Platz, da darf die Oberfläche im Verhältnis kleiner sein.
static func _fit(window: Window) -> void:
	var side := float(mini(window.size.x, window.size.y))
	if web:
		side /= maxf(0.5, float(JavaScriptBridge.eval("window.devicePixelRatio || 1")))
		side = clampf(side * 0.75, SHORT_SIDE, 900.0)
	else:
		side = SHORT_SIDE
	var units := Vector2i(int(side), int(side))
	if window.content_scale_size != units:
		window.content_scale_size = units


# ---------------------------------------------------------------- Grafikstufe
## Hoch ist für starke Rechner: volle Auflösung, Shader mit Relief, weiche Schatten, Leuchten. Umschalten geht im laufenden Spiel.
static var high := false
static var env: Environment
static var ground: ShaderMaterial


static func set_high(window: Window, value: bool) -> void:
	high = value
	set_step(0) # Automatisch fängt wieder oben an
	if web:
		JavaScriptBridge.eval("localStorage.setItem('moneyinc:grafik', '%s')" % ("hoch" if high else "auto"))
	apply(window)


static func quality_name() -> String:
	return "Grafik: Hoch" if high else "Grafik: Automatisch"


static func apply(window: Window) -> void:
	window.msaa_3d = Viewport.MSAA_4X if high else Viewport.MSAA_2X
	if web: # den Takt gibt der Browser vor, siehe web/shell.html; mehr als 60 Bilder kosten sonst nur Akku
		JavaScriptBridge.eval("if (window.miTakt) window.miTakt.voll = %s" % ("true" if high else "false"))
	else:
		Engine.max_fps = 0 if high else 60
	sharpness(window)
	RenderingServer.directional_shadow_atlas_set_size(4096 if high else 2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if high else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	if _lite:
		_dress_lite()
	if ground:
		ground.shader = load("res://shaders/ground.gdshader" if high else "res://shaders/ground_lite.gdshader")
	if env:
		env.glow_enabled = high
		# Licht wie am PC: wärmer und kräftiger. Automatisch bleibt heller, das liest sich auf kleinen Bildschirmen besser.
		env.ambient_light_energy = 0.7 if high else 0.95
		env.adjustment_saturation = 1.05 if high else 1.12
		(env.sky.sky_material as ProceduralSkyMaterial).sky_top_color = Color(0.40, 0.42, 0.50) if high else Color(0.30, 0.45, 0.68)
	var tree := window.get_tree()
	for sun: DirectionalLight3D in tree.get_nodes_in_group("mi_sonne"):
		sun.shadow_enabled = shadows
		sun.light_energy = 0.8 if high else 1.05 if shadows else SUN_PLAIN
		sun.light_color = Color(1.0, 0.82, 0.63) if high else Color(1.0, 0.85, 0.66)
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if high else DirectionalLight3D.SHADOW_ORTHOGONAL
	for g: GeometryInstance3D in tree.get_nodes_in_group("mi_klein"): # Schatten von Kleinteilen
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if high else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _dress_lite() -> void:
	_lite.shader = load("res://shaders/worn_merged_hoch.gdshader" if high else "res://shaders/worn_merged.gdshader")
	_lite.set_shader_parameter("mask_tex", Shapes.texture("wear_mask"))
	_lite.set_shader_parameter("normal_tex", Shapes.texture("wear_normal"))


## Handys haben sehr viele Bildpunkte. Die 3D-Ansicht rechnet höchstens etwa 1,5 Millionen davon.
static var quality := 1.0
const SUN_PLAIN := 2.1 ## Sonne ohne Schatten, wirkt gleich hell wie 1,05 mit Schatten
static var shadows := true ## fällt auf schwachen Handys weg
const STEPS := [[1.0, true], [0.85, true], [0.72, true], [0.72, false], [0.6, false], [0.5, false]] ## Schärfe, Schatten
static var step := 0


static func set_step(i: int) -> void:
	step = i
	quality = STEPS[i][0]
	shadows = STEPS[i][1]
	if web:
		JavaScriptBridge.eval("localStorage.setItem('moneyinc:stufe', '%d')" % i)


static func sharpness(window: Window) -> void:
	window.scaling_3d_scale = 1.0 if high else clampf(sqrt(1.5e6 / maxf(1.0, float(window.size.x) * window.size.y)), 0.4, 1.0) * quality


static func portrait(size: Vector2) -> bool:
	return size.y > size.x


## Ränder für Kamera-Aussparung und Wischleiste: links, oben, rechts, unten in Oberflächen-Einheiten.
static func insets(view: Viewport) -> Vector4:
	if not web:
		return Vector4.ZERO
	var s := str(JavaScriptBridge.eval("window.miInsets ? window.miInsets() : '0,0,0,0,1'"))
	var p := s.split_floats(",")
	var f := view.get_visible_rect().size.x / maxf(1.0, p[4])
	return Vector4(p[0], p[1], p[2], p[3]) * f


## Szenenwechsel mit Ladebildschirm. Der liegt als Webseite über dem Spiel und bewegt sich auch, während es rechnet.
static func change_scene(tree: SceneTree, path: String) -> void:
	if web:
		JavaScriptBridge.eval("window.miLoading(true)")
		tree.paused = true # bis dahin darf nichts mehr verdient werden
		await tree.create_timer(0.35).timeout
		tree.paused = false
	tree.change_scene_to_file(path)


static func loaded() -> void:
	if web:
		JavaScriptBridge.eval("window.miLoading(false)")


static func can_install() -> bool:
	return web and str(JavaScriptBridge.eval("window.miCanInstall() ? 'ja' : 'nein'")) == "ja"


# ---------------------------------------------------------------- Spielstände
## Der Browser schreibt Dateien verzögert. Eine Kopie im localStorage überlebt auch sofortiges Schließen.
static func mirror(path: String, text: String) -> void:
	if web:
		JavaScriptBridge.get_interface("localStorage").setItem("moneyinc:" + path, text)


static func forget(path: String) -> void:
	if web:
		JavaScriptBridge.get_interface("localStorage").removeItem("moneyinc:" + path)


## Nimmt die Kopie, wenn sie neuer ist als die Datei.
static func recover(path: String) -> void:
	if not web:
		return
	var copy: Variant = JavaScriptBridge.get_interface("localStorage").getItem("moneyinc:" + path)
	if copy == null:
		return
	var a: Variant = JSON.parse_string(str(copy))
	var b: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if a is Dictionary and (not b is Dictionary or float(a.get("saved_at", 0)) > float(b.get("saved_at", 0))):
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f:
			f.store_string(str(copy))


# ---------------------------------------------------------------- Modelle
static var _lite: ShaderMaterial
const LOD_ERROR := 0.035 ## Meter

## Fasst alle Flächen eines Modells zu einer zusammen; Farbe und Verschleiß wandern in die Eckpunkte.
## Spart auf dem Handy die meisten Zeichenaufrufe.
static func merge(mesh: ArrayMesh) -> void:
	if mesh == null or mesh.has_meta("merged"):
		return
	mesh.set_meta("merged", true)
	var keep: Array = []
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var c0 := PackedByteArray()
	var u1 := PackedVector2Array() # Metall, Rauheit
	var u2 := PackedVector2Array() # Verschleiß, Leuchten
	var index := PackedInt32Array()
	for i in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(i)
		arr[Mesh.ARRAY_INDEX] = _simpler(mesh, i, arr)
		var m := mesh.surface_get_material(i)
		var packed: Array = [] if m == null or m.resource_name == "Paint" else _pack(m)
		if packed.is_empty():
			keep.append([arr, m])
			continue
		var start := verts.size()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		verts.append_array(v)
		norms.append_array(arr[Mesh.ARRAY_NORMAL])
		if arr[Mesh.ARRAY_COLOR] != null:
			cols.append_array(arr[Mesh.ARRAY_COLOR])
		else:
			var white := PackedColorArray()
			white.resize(v.size())
			white.fill(Color(1, packed[3], 0, 1))
			cols.append_array(white)
		c0.append_array(_fill(packed[0], v.size()))
		u1.append_array(_pairs(packed[1], v.size()))
		u2.append_array(_pairs(packed[2], v.size()))
		if arr[Mesh.ARRAY_INDEX] != null:
			for k: int in arr[Mesh.ARRAY_INDEX]:
				index.append(start + k)
		else:
			for k in v.size():
				index.append(start + k)
	if verts.is_empty():
		return
	mesh.shadow_mesh = null
	mesh.clear_surfaces()
	_add_merged(mesh, verts, norms, cols, c0, u1, u2, index)
	for k: Array in keep:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, k[0])
		mesh.surface_set_material(mesh.get_surface_count() - 1, k[1])



## Farbe und Werte eines Materials gepackt für die Eckpunkte; leer, wenn es sich nicht zusammenfassen lässt.
static func _pack(m: Material) -> Array:
	var c := Color.WHITE
	var p := [0.0, 0.7, 0.0, 0.0]
	var edges := 0.0
	if m is ShaderMaterial and m.get_shader_parameter("base_color") != null:
		c = m.get_shader_parameter("base_color")
		edges = m.get_shader_parameter("edges")
		p = [m.get_shader_parameter("metallic"), m.get_shader_parameter("roughness"), m.get_shader_parameter("wear"), 0.0]
	elif m is StandardMaterial3D and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and m.albedo_texture == null:
		c = m.emission if m.emission_enabled else m.albedo_color
		p = [m.metallic, m.roughness, 0.0, minf(1.0, m.emission_energy_multiplier / 4.0) if m.emission_enabled else 0.0]
	else:
		return []
	return [PackedByteArray([c.r8, c.g8, c.b8, 255]).decode_s32(0), Vector2(p[0], p[1]), Vector2(p[2], p[3]), edges]


## Kulisse: Kleinteile verschmelzen je Abschnitt zu einem Netz, größere gleiche Modelle werden gesammelt gezeichnet.
static func batch_static(root: Node3D, moving: Node3D) -> void:
	var bakes := {}
	var groups := {}
	var packs := {}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if moving and (moving == mi or moving.is_ancestor_of(mi)) or not mi.visible or mi.mesh == null or mi.mesh is PlaneMesh:
			continue
		var paint: Material = null
		for i in mi.get_surface_override_material_count():
			if mi.get_surface_override_material(i):
				paint = mi.get_surface_override_material(i)
		var chunk := floori(mi.global_position.x / 24.0)
		var arrays := []
		var verts := 0
		for i in mi.mesh.get_surface_count():
			var arr := _arrays(mi.mesh, i)
			var m := mi.material_override if mi.material_override else mi.get_active_material(i)
			if m == _lite:
				arrays.append([arr, []])
			else:
				var packed := _pack(m)
				if packed.is_empty():
					verts = 1 << 20
					break
				arrays.append([arr, packed])
			verts += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if verts <= 420:
			if not bakes.has([chunk, false]):
				bakes[[chunk, false]] = []
			bakes[[chunk, false]].append([mi, arrays])
			continue
		packs[mi] = [arrays, verts]
		var key := [mi.mesh, mi.material_override, paint, chunk]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(mi)
	# Wenige gleiche Modelle lohnen keinen eigenen Aufruf, sie kommen mit in das Netz des Abschnitts
	for key: Array in groups:
		var list: Array = groups[key]
		if packs[list[0]][1] * list.size() > 9000:
			continue
		for mi: MeshInstance3D in list:
			var k := [key[3], mi.global_position.z >= -15.5]
			if not bakes.has(k):
				bakes[k] = []
			bakes[k].append([mi, packs[mi][0]])
		groups[key] = []
	for key: Array in bakes:
		_bake(root, bakes[key], key[1])
	for key: Array in groups:
		var list: Array = groups[key]
		if list.size() < 2:
			continue
		var mesh: Mesh = key[0]
		if key[2]:
			mesh = mesh.duplicate()
			for i in mesh.get_surface_count():
				if (list[0] as MeshInstance3D).get_surface_override_material(i):
					mesh.surface_set_material(i, key[2])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, root.global_transform.affine_inverse() * (list[i] as Node3D).global_transform)
			_hide(list[i])
		var out := MultiMeshInstance3D.new()
		out.multimesh = mm
		out.material_override = key[1]
		if (list[0] as Node3D).global_position.z < -15.5: # hinter dem Zaun fällt kein Schatten auf den Hof
			out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(out)


## Gröbste beim Import berechnete Detailstufe, deren Abweichung man auf dem kleinen Bildschirm nicht sieht.
static func _simpler(mesh: Mesh, surface: int, arr: Array) -> Variant:
	var best: Variant = arr[Mesh.ARRAY_INDEX]
	if best == null:
		return null
	var wide := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 65535
	for lod: Dictionary in RenderingServer.mesh_get_surface(mesh.get_rid(), surface).get("lods", []):
		var data: PackedByteArray = lod["index_data"]
		var index := PackedInt32Array()
		if wide:
			index = data.to_int32_array()
		else:
			index.resize(data.size() / 2)
			for k in index.size():
				index[k] = data.decode_u16(k * 2)
		if lod["edge_length"] <= LOD_ERROR and index.size() < best.size():
			best = index
	return best


## Netzdaten aus der Grafikkarte zurückzulesen ist im Browser sehr langsam, deshalb je Fläche nur einmal.
static var _read := {}


static func _arrays(mesh: Mesh, surface: int) -> Array:
	if mesh is PrimitiveMesh:
		var k := [mesh.get_rid()]
		if not _read.has(k):
			_read[k] = (mesh as PrimitiveMesh).get_mesh_arrays()
		return _read[k]
	var key := [mesh.get_rid(), surface]
	if not _read.has(key):
		_read[key] = mesh.surface_get_arrays(surface)
	return _read[key]


static func _hide(mi: MeshInstance3D) -> void:
	mi.visible = false
	mi.queue_free()


static func _bake(root: Node3D, list: Array, casts: bool) -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var c0 := PackedByteArray()
	var u1 := PackedVector2Array() # Metall, Rauheit
	var u2 := PackedVector2Array() # Verschleiß, Leuchten
	var index := PackedInt32Array()
	for entry: Array in list:
		var mi: MeshInstance3D = entry[0]
		var at := root.global_transform.affine_inverse() * mi.global_transform
		var turn := Transform3D(at.basis.inverse().transposed(), Vector3.ZERO)
		for part: Array in entry[1]:
			var arr: Array = part[0]
			var n: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var start := verts.size()
			verts.append_array(at * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			norms.append_array(turn * (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			var c := PackedColorArray()
			if arr[Mesh.ARRAY_COLOR] != null:
				c = arr[Mesh.ARRAY_COLOR]
			else:
				c.resize(n)
				c.fill(Color(1, 0.0 if part[1].is_empty() else part[1][3], 0, 1))
			cols.append_array(c)
			if part[1].is_empty():
				c0.append_array(arr[Mesh.ARRAY_CUSTOM0])
				u1.append_array(arr[Mesh.ARRAY_TEX_UV])
				u2.append_array(arr[Mesh.ARRAY_TEX_UV2])
			else:
				c0.append_array(_fill(part[1][0], n))
				u1.append_array(_pairs(part[1][1], n))
				u2.append_array(_pairs(part[1][2], n))
			if arr[Mesh.ARRAY_INDEX] != null:
				for k: int in arr[Mesh.ARRAY_INDEX]:
					index.append(start + k)
			else:
				for k in n:
					index.append(start + k)
		_hide(mi)
	for i in norms.size():
		norms[i] = norms[i].normalized()
	var mesh := ArrayMesh.new()
	_add_merged(mesh, verts, norms, cols, c0, u1, u2, index)
	var out := MeshInstance3D.new()
	out.mesh = mesh
	if not casts:
		out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.add_to_group("mi_klein")
	root.add_child(out)


static func _fill(value: int, count: int) -> PackedByteArray:
	var a := PackedInt32Array()
	a.resize(count)
	a.fill(value)
	return a.to_byte_array()


static func _pairs(value: Vector2, count: int) -> PackedVector2Array:
	var a := PackedVector2Array()
	a.resize(count)
	a.fill(value)
	return a


static func _add_merged(mesh: ArrayMesh, verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, c0: PackedByteArray, u1: PackedVector2Array, u2: PackedVector2Array, index: PackedInt32Array) -> void:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_CUSTOM0] = c0
	out[Mesh.ARRAY_TEX_UV] = u1
	out[Mesh.ARRAY_TEX_UV2] = u2
	out[Mesh.ARRAY_INDEX] = index
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	if _lite == null:
		_lite = ShaderMaterial.new()
		_dress_lite()
	mesh.surface_set_material(0, _lite)
	_read[[mesh.get_rid(), 0]] = out
