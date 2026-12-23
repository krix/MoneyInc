class_name Yard
extends Node3D
## Kulisse: Boden, Licht, Zäune und Deko aller drei Gebiete.

var _crane: Node3D
var _tire_mesh: TorusMesh
var _time := 0.0


func _ready() -> void:
	_environment()
	_ground()
	_fence()
	_decor()
	if Mobile.on:
		Mobile.batch_static(self, _crane)
		Mobile.apply(get_window())


func _process(delta: float) -> void:
	_time += delta
	_crane.rotation.y = PI + sin(_time * 0.12) * 0.4


func _environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.30, 0.45, 0.68)
	sky_mat.sky_horizon_color = Color(0.95, 0.72, 0.52)
	sky_mat.ground_horizon_color = Color(0.75, 0.55, 0.42)
	sky_mat.ground_bottom_color = Color(0.25, 0.2, 0.2)
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.ssao_enabled = not Mobile.on
	env.ssao_intensity = 2.2
	env.glow_enabled = not Mobile.on
	env.glow_intensity = 0.55
	env.glow_hdr_threshold = 1.4
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -20, 0)
	sun.light_color = Color(1.0, 0.85, 0.66)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.directional_shadow_max_distance = 85.0
	if Mobile.on:
		Mobile.env = env
		sun.add_to_group("mi_sonne") # Rest stellt Mobile.apply ein
		sun.directional_shadow_max_distance = 60.0
	add_child(sun)


func _ground() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ground.gdshader")
	if Mobile.on:
		Mobile.ground = m
	for t: Array in [["dirt", "dirt_albedo"], ["dirt_n", "dirt_normal"], ["conc", "concrete_albedo"], ["conc_n", "concrete_normal"], ["mask_tex", "wear_mask"]]:
		m.set_shader_parameter(t[0], Shapes.texture(t[1]))
	var plane := PlaneMesh.new()
	plane.size = Vector2(330, 160)
	Shapes.add(self, plane, m)
	# Steine und Grasbüschel
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var stone := SphereMesh.new()
	stone.radius = 0.5
	stone.height = 0.7
	stone.radial_segments = 7
	stone.rings = 3
	_scatter(rng, stone, Shapes.worn(Color(0.34, 0.30, 0.26), 0.0, 0.95, 0.2, false), 900, 0.08, 0.32)
	var blade := PrismMesh.new()
	blade.size = Vector3(0.07, 0.5, 0.02)
	var tuft := SurfaceTool.new()
	tuft.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var a := i * 2.4
		var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.25 + 0.05 * i)
		tuft.append_from(blade, 0, Transform3D(b.scaled(Vector3.ONE * (0.7 + 0.08 * (i % 4))), Vector3(cos(a) * 0.09, 0.18, sin(a) * 0.09)))
	_scatter(rng, tuft.commit(), Shapes.mat(Color(0.30, 0.36, 0.13), 0, 0.95), 700, 0.6, 1.3, true)


## edges_only: nur an Zäunen und außerhalb, damit die Fahrfläche lesbar bleibt.
func _scatter(rng: RandomNumberGenerator, mesh: Mesh, material: Material, count: int, smin: float, smax: float, edges_only := false) -> void:
	var spots: Array[Transform3D] = []
	while spots.size() < count:
		var p := Vector3(rng.randf_range(-19, 92), 0, rng.randf_range(-32, 26))
		var inside := absf(p.z) < 13.6
		if edges_only and inside and absf(p.x - 20.6) > 1.0 and absf(p.x - 53.6) > 1.0:
			continue
		if absf(p.x) < 12 and absf(p.z + 5) < 4.6 or absf(p.x - 70) < 15 and absf(p.z + 7) < 6.5:
			continue
		var s := rng.randf_range(smin, smax)
		spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.7, 1.1), s)), p))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, spots[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = material
	if Mobile.on:
		mi.add_to_group("mi_klein")
	add_child(mi)


func _fence() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var rusty: Array[Color] = [Color(0.42, 0.20, 0.12), Color(0.36, 0.38, 0.38), Color(0.22, 0.32, 0.33), Color(0.50, 0.30, 0.15)]
	var harbor: Array[Color] = [Color(0.20, 0.28, 0.36), Color(0.45, 0.47, 0.48), Color(0.24, 0.34, 0.42)]
	# Rückseite hoch, Seiten zur Kamera und Zwischenzäune niedrig, damit nichts verdeckt wird
	_fence_x(rng, -20.6, 53.6, -15.0, 2.4, rusty)
	_fence_x(rng, -20.6, 53.6, 15.0, 0.7, rusty)
	_fence_x(rng, -53.6, -20.6, -15.0, 2.4, harbor)
	_fence_x(rng, -53.6, -20.6, 15.0, 0.7, harbor)
	_fence_z(rng, 20.6, 0.9, rusty, true)
	_fence_z(rng, -20.6, 0.9, rusty, true)
	# Raumhafen und Geheimlabor haben eigene Wände
	_wall_x("portwall", 53.8, -15.0, 1.25)
	_wall_x("portwall", 53.8, 15.0, 0.6)
	_wall_z("portwall", 86.0, 0.6, false)
	_wall_z("portwall", 53.6, 0.9, true)
	_wall_x("labwall", -85.8, -15.0, 1.7)
	_wall_x("labwall", -85.8, 15.0, 0.6)
	_wall_z("labwall", -86.0, 1.7, false)
	_wall_z("labwall", -53.6, 0.9, true)


## 32 m Wand aus 2 m breiten Teilen.
func _wall_x(id: String, from: float, z: float, h: float) -> void:
	for i in 16:
		Shapes.model(self, id, Vector3(from + 1.0 + i * 2.0, 0, z), Vector3.ZERO, Vector3(1, h, 1))


func _wall_z(id: String, x: float, h: float, gate: bool) -> void:
	for i in 15:
		var z := -14.0 + i * 2.0
		if not gate or absf(z) > 3.5:
			Shapes.model(self, id, Vector3(x, 0, z), Vector3(0, 90, 0), Vector3(1, h, 1))


func _fence_x(rng: RandomNumberGenerator, from: float, to: float, z: float, h: float, colors: Array[Color]) -> void:
	var x := from + 0.5
	while x < to:
		_panel(rng, Vector3(x, 0, z), 0.0, h, colors)
		x += 1.0


func _fence_z(rng: RandomNumberGenerator, x: float, h: float, colors: Array[Color], gate: bool) -> void:
	var z := -14.5
	while z < 15:
		if not gate or absf(z) > 2.9:
			_panel(rng, Vector3(x, 0, z), 90.0, h, colors)
		z += 1.0


func _panel(rng: RandomNumberGenerator, pos: Vector3, yaw: float, h: float, colors: Array[Color]) -> void:
	Shapes.model(self, "fence", pos, Vector3(0, yaw, rng.randf_range(-2, 2)), Vector3(1.02, h * rng.randf_range(0.88, 1.1), 1), colors[rng.randi() % colors.size()])


func _decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var scrap_colors: Array[Color] = [Color(0.35, 0.17, 0.09), Color(0.42, 0.40, 0.38), Color(0.16, 0.26, 0.32), Color(0.48, 0.30, 0.14), Color(0.28, 0.29, 0.31), Color(0.45, 0.12, 0.08)]
	var paints: Array[Color] = [Color(0.50, 0.10, 0.06), Color(0.10, 0.27, 0.40), Color(0.60, 0.48, 0.25), Color(0.20, 0.30, 0.15), Color(0.55, 0.55, 0.52)]
	var rubber := Shapes.worn(Color(0.05, 0.05, 0.055), 0.0, 0.9, 0.1, false)
	# Schrottberge hinter dem Zaun
	for i in 14:
		if i == 5:
			continue # Platz für den Kran
		var s := Vector3(-17.5 + i * 5.2, 0, -20 - (i % 2) * 2.5)
		var top := rng.randf_range(2.8, 5.2)
		Shapes.add(self, Shapes.cyl(3.7, top * 0.85, 0.7, 9), Shapes.worn(Color(0.17, 0.12, 0.09), 0.1, 0.95, 0.9, false), s + Vector3(0, top * 0.42, 0), Vector3(0, rng.randf() * 90, 0))
		for k in 46:
			var a := rng.randf() * TAU
			var t := sqrt(rng.randf())
			var pos := s + Vector3(cos(a) * t * 3.5, (1.0 - t) * top + 0.1, sin(a) * t * 3.5)
			var rot := Vector3(rng.randf_range(-45, 45), rng.randf() * 360, rng.randf_range(-45, 45))
			if k % 6 == 0:
				Shapes.add(self, _tire(), rubber, pos, rot)
			elif k % 6 == 1:
				var id: String = ["gear_a", "gear_c", "coil_b", "gear_b"][rng.randi() % 4]
				Shapes.model(self, id, pos, rot, Vector3.ONE * rng.randf_range(1.6, 3.0))
			else:
				var size := Vector3(rng.randf_range(.3, 1.5), rng.randf_range(.05, .4), rng.randf_range(.3, 1.1)).snapped(Vector3(0.1, 0.05, 0.1))
				Shapes.add(self, Shapes.box(size.max(Vector3(0.1, 0.05, 0.1))), Shapes.worn(scrap_colors[rng.randi() % 6], 0.3, 0.6, 0.85, false), pos, rot)
		for k in 3 if i < 8 else 5: # Autowracks auf und an den Bergen
			var a := rng.randf() * TAU
			var up := top * 0.8 if k == 0 else rng.randf_range(0.2, 1.6)
			var out := 0.3 if k == 0 else 2.7
			Shapes.model(self, "car", s + Vector3(cos(a) * out, up, sin(a) * out), Vector3(rng.randf_range(-18, 18), rng.randf() * 360, rng.randf_range(-18, 18)), Vector3.ONE * 0.95, paints[rng.randi() % 5])
	_crane = Shapes.model(self, "crane", Vector3(8.5, 0, -22), Vector3(0, 180, 0))
	for x: float in [-17.6, -18.5, -10.2, -11.0, 23.0, 23.9, 38.5, 50.5]:
		Shapes.model(self, "barrel", Vector3(x, 0, -14.4 + rng.randf_range(0, 0.4)), Vector3(0, rng.randf() * 360, 0), Vector3.ONE, Color(0.10, 0.28, 0.40) if rng.randf() < 0.5 else Color(0.52, 0.18, 0.06))
	for corner: Vector3 in [Vector3(-19.6, 0, -14.0), Vector3(19.6, 0, -14.0), Vector3(-19.6, 0, 14.0), Vector3(52.6, 0, -14.0), Vector3(22, 0, 14.0)]:
		for i in 4:
			Shapes.add(self, _tire(), rubber, corner + Vector3(rng.randf_range(-.08, .08), 0.17 + i * 0.33, rng.randf_range(-.08, .08)))
	# Industriehafen: Containerstapel, Silos, Schornstein mit Rauch
	var cc: Array[Color] = [Color(0.55, 0.16, 0.09), Color(0.08, 0.30, 0.40), Color(0.62, 0.38, 0.07), Color(0.20, 0.34, 0.18), Color(0.45, 0.47, 0.48)]
	for i in 6:
		for h in 1 + rng.randi() % 3:
			Shapes.model(self, "container", Vector3(-50.0 + i * 5.0, h * 2.13, -17.6 + rng.randf_range(-.2, .2)), Vector3(0, rng.randf_range(-3, 3), 0), Vector3.ONE, cc[rng.randi() % 5])
	for i in 4:
		Shapes.model(self, "tank", Vector3(-48.0 + i * 7.5, 0, -24.0 - (i % 2) * 2.0), Vector3.ZERO, Vector3.ONE * (1.0 + 0.15 * (i % 2)), Color(0.55, 0.56, 0.54) if i % 2 else Color(0.48, 0.30, 0.18))
	_spaceport()
	_lab()
	Shapes.add(self, Shapes.cyl(1.1, 11.0, 0.8, 24), Shapes.worn(Color(0.45, 0.22, 0.15), 0.0, 0.9, 0.6, false), Vector3(-37, 5.5, -29))
	_smoke(Vector3(-37, 11.2, -29))
	# Laternen
	for x: float in [-46.0, -34.0, -14.0, 0.0, 14.0, 28.0, 42.0, 60.0, 72.0]:
		var base := Vector3(x, 0, -14.6)
		Shapes.add(self, Shapes.cyl(0.08, 5.0), Shapes.worn(Color(0.15, 0.16, 0.18), 0.5, 0.5, 0.4, false), base + Vector3(0, 2.5, 0))
		Shapes.add(self, Shapes.box(Vector3(0.5, 0.16, 0.7)), Shapes.mat(Color(1, 0.82, 0.5), 0, 0.4, 4.0), base + Vector3(0, 5.0, 0.3))
		var l := OmniLight3D.new()
		l.position = base + Vector3(0, 4.6, 0.9)
		l.light_color = Color(1, 0.75, 0.45)
		l.light_energy = 2.2
		l.omni_range = 9.0
		add_child(l)


func _spaceport() -> void:
	Shapes.model(self, "tower", Vector3(58.5, 0, -19.5), Vector3(0, 12, 0))
	Shapes.model(self, "hangar", Vector3(67.0, 0, -19.6))
	Shapes.model(self, "shuttle", Vector3(77.5, 0, -20.0), Vector3(0, 8, 0))
	Shapes.model(self, "dish", Vector3(85.5, 0, -19.0), Vector3(0, 25, 0), Vector3.ONE * 1.1)
	for i in 3:
		Shapes.model(self, "tank", Vector3(60.0 + i * 6.5, 0, -28.0), Vector3.ZERO, Vector3.ONE * 1.1, Color(0.70, 0.71, 0.72))
	_sign("RAUMHAFEN", Vector3(67.0, 4.75, -16.3), 150, Color(0.75, 0.9, 1.0))


func _lab() -> void:
	Shapes.model(self, "labhall", Vector3(-73.5, 0, -20.2))
	Shapes.model(self, "portal", Vector3(-61.5, 0, -19.6), Vector3(0, 20, 0), Vector3.ONE * 1.15)
	for s: Array in [[Vector3(-83.6, 0, -17.4), 15], [Vector3(-56.4, 0, -17.2), 20], [Vector3(-88.4, 0, -10.5), 50], [Vector3(-88.4, 0, -7.4), 50], [Vector3(-88.4, 0, 9.0), 50]]:
		Shapes.model(self, "specimen", s[0], Vector3(0, s[1], 0))
	# Links hinter der Wand wird ein UFO zerlegt
	Shapes.model(self, "ufo", Vector3(-92.0, 0.5, 1.0), Vector3(6, 20, -5), Vector3.ONE * 1.5)
	Shapes.model(self, "robotarm", Vector3(-88.6, 0, -2.9), Vector3(0, -40, 0), Vector3.ONE * 1.2)
	Shapes.model(self, "robotarm", Vector3(-88.6, 0, 5.2), Vector3(0, -140, 0), Vector3.ONE * 1.2)
	for i in 3:
		Shapes.model(self, "server", Vector3(-68.0 + i * 1.05, 0, -14.6))
		Shapes.model(self, "server", Vector3(-85.55, 0, 2.0 + i * 1.05), Vector3(0, 90, 0))
	for x: float in [-83.0, -80.2, -60.5, -57.7]:
		Shapes.model(self, "console", Vector3(x, 0, -14.55))
	for z: float in [-9.0, 9.5]:
		Shapes.model(self, "console", Vector3(-85.5, 0, z), Vector3(0, 90, 0))
	_sign("SEKTOR 51", Vector3(-73.5, 4.15, -17.45), 120, Color(1.0, 0.35, 0.3))
	for l: Array in [[Vector3(-83.0, 3.0, -14.5), Color(0.15, 1.0, 0.35)], [Vector3(-73.5, 3.2, -14.5), Color(0.2, 0.9, 1.0)], [Vector3(-61.5, 3.4, -15.0), Color(1.0, 0.2, 0.75)], [Vector3(-85.0, 3.0, 2.0), Color(0.2, 0.9, 1.0)]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = 2.6
		o.omni_range = 9.0
		add_child(o)


## Leuchtschrift, die fest an einer Wand hängt.
func _sign(text: String, pos: Vector3, size: int, color: Color) -> void:
	var l := Shapes.label(self, text, pos, size, color)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.no_depth_test = false


func _tire() -> TorusMesh:
	if _tire_mesh == null:
		_tire_mesh = Shapes.torus(0.28, 0.62)
		if Mobile.on:
			_tire_mesh = _tire_mesh.duplicate()
			_tire_mesh.rings = 16
			_tire_mesh.ring_segments = 8
	return _tire_mesh


func _smoke(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 26
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.direction = Vector3(0.5, 1, 0.2)
	p.spread = 8.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 1.6
	p.gravity = Vector3(0.12, 0.05, 0)
	p.scale_amount_min = 1.4
	p.scale_amount_max = 2.6
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.3))
	grow.add_point(Vector2(1, 1))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.55, 0.52, 0.5, 0.5))
	fade.set_color(1, Color(0.7, 0.68, 0.66, 0.0))
	p.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color.WHITE)
	g.gradient.set_color(1, Color(1, 1, 1, 0))
	var m := StandardMaterial3D.new()
	m.albedo_texture = g
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.roughness = 1.0
	q.material = m
	p.mesh = q
	p.position = pos
	add_child(p)
