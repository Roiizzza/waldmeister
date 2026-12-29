# Umgebung: Licht, Himmel, Wasser mit Spiegelung, Gelände, Vegetation, Burg, Publikum.
class_name Scenery
extends Node3D

var env: Environment
var sun: DirectionalLight3D
var water_mat: ShaderMaterial
var mirror_vp: SubViewport
var mirror_cam: Camera3D
var detail_nodes: Array = []
var balloons: Array = []
var high := true

func _init() -> void:
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-31, 48, 0)
	sun.light_color = Color(1.0, 0.76, 0.5)
	sun.light_energy = 1.02
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, -130, 0)
	fill.light_color = Color(0.45, 0.55, 1.0)
	fill.light_energy = 0.28
	add_child(fill)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.27, 0.55)
	sky_mat.sky_horizon_color = Color(1.0, 0.62, 0.38)
	sky_mat.ground_horizon_color = Color(0.85, 0.5, 0.38)
	sky_mat.ground_bottom_color = Color(0.2, 0.15, 0.2)
	sky_mat.sun_angle_max = 25.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.52, 0.78)
	env.ambient_light_energy = 0.66
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.93, 0.6, 0.45)
	env.fog_density = 0.0032
	env.fog_sky_affect = 0.15
	env.fog_height = -1.0
	env.fog_height_density = 0.12
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.22
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

func build(length: float) -> void:
	_water(length)
	_terrain(length)
	_nature(length)
	_castle(Vector3(0, 0, -length - 46.0))
	_crowd(length)
	Art.merge_static(self, 60.0)

func set_quality(h: bool) -> void:
	high = h
	sun.shadow_enabled = h
	env.glow_enabled = h
	for g in detail_nodes:
		g.visible = h
	if water_mat:
		water_mat.set_shader_parameter("use_reflection", 1.0 if h else 0.0)
		mirror_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if h else SubViewport.UPDATE_DISABLED

func _water(length: float) -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(500, length + 400.0)
	water_mat = Art.shader(Art.WATER)
	water_mat.set_shader_parameter("noise_tex", Art.noise_texture())
	var w := MeshInstance3D.new()
	w.set_meta("dyn", true)
	w.mesh = pm
	w.material_override = water_mat
	w.position = Vector3(0, Course.WATER_Y, -length * 0.5)
	w.layers = 2
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(w)
	mirror_vp = SubViewport.new()
	mirror_vp.size = Vector2i(384, 384)
	add_child(mirror_vp)
	mirror_cam = Camera3D.new()
	mirror_cam.cull_mask = 1
	mirror_cam.far = 90.0
	mirror_vp.add_child(mirror_cam)
	water_mat.set_shader_parameter("reflection_tex", mirror_vp.get_texture())

# Planare Spiegelung: zweite Kamera, an der Wasserfläche gespiegelt.
func update_mirror(cam: Camera3D) -> void:
	if not high or mirror_cam == null:
		return
	var vs := cam.get_viewport().get_visible_rect().size
	var want := Vector2i(int(420.0 * minf(1.0, vs.x / vs.y)), int(420.0 * minf(1.0, vs.y / vs.x)))
	if mirror_vp.size != want:
		mirror_vp.size = want
	var p := cam.global_position
	p.y = 2.0 * Course.WATER_Y - p.y
	var f := -cam.global_basis.z
	f.y = -f.y
	var u := cam.global_basis.y
	u.y = -u.y
	mirror_cam.fov = cam.fov
	mirror_cam.keep_aspect = cam.keep_aspect
	mirror_cam.global_position = p
	mirror_cam.look_at(p + f, -u)
	mirror_cam.current = true

func _height(x: float, z: float, length: float, n: FastNoiseLite) -> float:
	var side := smoothstep(20.0, 36.0, absf(x))
	var back := smoothstep(length + 24.0, length + 38.0, -z)
	var front := smoothstep(20.0, 34.0, z)
	var k := maxf(side, maxf(back, front))
	var hill := 0.2 + maxf(0.0, n.get_noise_2d(x, z) + 0.2) * 12.0 + maxf(0.0, absf(x) - 50.0) * 0.25
	return lerpf(-5.0, hill, k)

# Facettiertes Gelände (jedes Dreieck mit eigener Normale).
func _terrain(length: float) -> void:
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.028
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var step := 6.0
	var z := 60.0
	while z > -length - 110.0:
		var x := -96.0
		while x < 96.0:
			var p := [Vector3(x, 0, z), Vector3(x + step, 0, z), Vector3(x + step, 0, z - step), Vector3(x, 0, z - step)]
			for i in 4:
				p[i].y = _height(p[i].x, p[i].z, length, n)
			if maxf(maxf(p[0].y, p[1].y), maxf(p[2].y, p[3].y)) > -3.0:
				for i in [0, 3, 2, 0, 2, 1]:
					st.add_vertex(p[i])
			x += step
		z -= step
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := Art.shader(Art.TERRAIN)
	mat.set_shader_parameter("noise_tex", Art.noise_texture())
	m.material_override = mat
	add_child(m)

func _vertex_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _multi(mesh: Mesh, mat: Material, xforms: Array, colors: Array, range_end := 0.0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	var center := Vector3.ZERO
	for t in xforms:
		center += t.origin
	center /= maxf(1.0, xforms.size())
	for i in xforms.size():
		var t: Transform3D = xforms[i]
		t.origin -= center
		mm.set_instance_transform(i, t)
		mm.set_instance_color(i, colors[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.position = center
	mi.visibility_range_end = range_end
	add_child(mi)
	return mi

func _nature(length: float) -> void:
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.028
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var tree := LowPoly.new()
	tree.lathe(Vector3.ZERO, [[0.0, 0.3], [1.4, 0.2]], 5, Color(0.45, 0.28, 0.15), 0)
	for k in 3:
		tree.lathe(Vector3(0, 1.1 + k * 1.0, 0), [[0.0, 1.8 - k * 0.4], [1.6, 0.001]], 7, Color(0.24, 0.55, 0.22).lightened(k * 0.1), 0)
	var round_tree := LowPoly.new()
	round_tree.lathe(Vector3.ZERO, [[0.0, 0.32], [1.8, 0.2]], 5, Color(0.45, 0.28, 0.15), 0)
	round_tree.ball(Vector3(0, 2.9, 0), 1.7, Color(0.55, 0.68, 0.18), 0)
	round_tree.ball(Vector3(1.0, 2.3, 0.3), 0.9, Color(0.66, 0.7, 0.2), 0)
	var mat := _vertex_mat()
	var meshes := [tree.mesh(false), round_tree.mesh(false)]
	var z0 := 45.0
	while z0 > -length - 90.0:
		for kind in 2:
			var xf := []
			var col := []
			for i in 26:
				var x := rng.randf_range(28, 70) * (1.0 if i % 2 == 0 else -1.0)
				var z := z0 - rng.randf() * 50.0
				var y := _height(x, z, length, n)
				if y < -0.6 or (absf(x) < 32 and z < -length - 20):
					continue
				xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.7)), Vector3(x, y - 0.2, z)))
				col.append(Color(1, 1, 1).lerp(Color(1.4, 0.95, 0.6), rng.randf() * 0.6))
			if not xf.is_empty():
				_multi(meshes[kind], mat, xf, col, 170.0)
		z0 -= 50.0
	var cloud := LowPoly.new()
	for p in [[Vector3.ZERO, 3.0], [Vector3(3.2, -0.5, 0), 2.2], [Vector3(-3.0, -0.6, 0.4), 2.0], [Vector3(1.2, 1.2, 0), 2.0]]:
		cloud.ball(p[0], p[1], Color(1.0, 0.9, 0.84), 0, Vector3(1, 0.7, 1))
	var cm := StandardMaterial3D.new()
	cm.vertex_color_use_as_albedo = true
	cm.vertex_color_is_srgb = true
	cm.emission_enabled = true
	cm.emission = Color(0.45, 0.3, 0.35)
	cm.disable_fog = true
	var cloud_mesh := cloud.mesh(false)
	var z := 20.0
	var i := 0
	while z > -length - 80.0:
		var c := MeshInstance3D.new()
		c.mesh = cloud_mesh
		c.material_override = cm
		c.position = Vector3((38.0 + rng.randf() * 30.0) * (1.0 if i % 2 == 0 else -1.0), rng.randf_range(14, 30), z)
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(c)
		z -= 22.0
		i += 1
	# Heißluftballons
	z = -20.0
	i = 0
	while z > -length:
		var bl := LowPoly.new()
		var bc: Color = Ruebling.COLORS[(i * 3) % 8]
		bl.lathe(Vector3.ZERO, [[-3.2, 0.8], [-1.0, 2.8], [1.0, 3.1], [2.6, 2.1], [3.2, 0.001]], 10, bc, 0, Vector3.ONE, Color(1, 0.95, 0.85))
		bl.lathe(Vector3(0, -5.0, 0), [[-0.6, 0.6], [0.3, 0.75]], 6, Color(0.5, 0.32, 0.16), 0)
		var b := MeshInstance3D.new()
		b.set_meta("dyn", true)
		b.mesh = bl.mesh(false)
		b.material_override = mat
		b.position = Vector3(22.0 * (1.0 if i % 2 == 0 else -1.0), 11.0, z)
		add_child(b)
		balloons.append(b)
		z -= 55.0
		i += 1

func animate(t: float) -> void:
	for i in balloons.size():
		balloons[i].position.y = 11.0 + sin(t * 0.7 + i) * 1.2

func _part(m: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi

func _box(pos: Vector3, size: Vector3, mat: Material) -> void:
	var m := BoxMesh.new()
	m.size = size
	_part(m, pos, mat)

func _castle(o: Vector3) -> void:
	var st := Art.pbr("castle", Color(0.6, 0.48, 0.44), Color(0.95, 0.82, 0.68), 0.03, 0.9, 6.0, 0.18)
	var window := Art.flat(Color(1.0, 0.68, 0.25), 0.4, 2.2)
	_box(o + Vector3(0, 3, 0), Vector3(30, 14, 8), st)
	_box(o + Vector3(0, 9, -4), Vector3(14, 14, 8), st)
	for i in 15:
		_box(o + Vector3(-14 + i * 2.0, 10.6, 3.6), Vector3(1.1, 1.2, 0.8), st)
	_box(o + Vector3(0, 2.6, 4.1), Vector3(5, 7, 0.3), Art.wood())
	for i in [-10.0, -6.0, 6.0, 10.0]:
		_box(o + Vector3(i, 5.5, 4.1), Vector3(1.1, 2.0, 0.2), window)
	for i in [-3.5, 0.0, 3.5]:
		_box(o + Vector3(i, 13.0, 0.1), Vector3(1.0, 1.9, 0.2), window)
	for t in [[-16.0, 3.0, 17.0, 3.0], [16.0, 3.0, 17.0, 3.0], [-8.0, -5.0, 24.0, 2.4], [8.0, -5.0, 24.0, 2.4], [0.0, -7.0, 30.0, 2.8]]:
		var h: float = t[2]
		var r: float = t[3]
		var c := CylinderMesh.new()
		c.top_radius = r
		c.bottom_radius = r * 1.1
		c.height = h
		c.radial_segments = 18
		c.rings = 1
		var p := o + Vector3(t[0], h * 0.5 - 4.0, t[1])
		_part(c, p, st)
		var roof := CylinderMesh.new()
		roof.top_radius = 0.0
		roof.bottom_radius = r * 1.4
		roof.height = r * 2.6
		roof.radial_segments = 18
		roof.rings = 1
		_part(roof, p + Vector3(0, h * 0.5 + r * 1.3, 0), Art.roof())
		_box(p + Vector3(0.8, h * 0.5 + r * 2.6 + 0.6, 0), Vector3(1.6, 0.8, 0.06), Art.flat(Color(1.0, 0.78, 0.15), 0.5, 0.5))
		_box(p + Vector3(0, h * 0.25, r * 1.05), Vector3(0.7, 1.3, 0.2), window)

func _crowd(length: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var fan := LowPoly.new()
	fan.lathe(Vector3.ZERO, [[0.0, 0.05], [0.2, 0.24], [0.5, 0.46], [0.78, 0.5], [1.0, 0.34], [1.1, 0.001]], 6, Color.WHITE, 0)
	for s in [-1.0, 1.0]:
		fan.ball(Vector3(0.16 * s, 0.66, -0.44), 0.11, Color(0.1, 0.06, 0.15), 0, Vector3.ONE, 5)
		fan.leaf(Vector3(0, 1.06, 0), Vector3(0.28 * s, 1.5, 0), 0.12, Color(0.3, 0.7, 0.16), 0)
	var mesh := fan.mesh(false)
	var m := Art.shader("""
shader_type spatial;
render_mode cull_disabled;
void vertex() { VERTEX.y += max(0.0, sin(TIME * 6.0 + float(INSTANCE_ID) * 2.3)) * 0.3; }
void fragment() { ALBEDO = pow(COLOR.rgb, vec3(2.2)); ROUGHNESS = 0.8; }
""")
	var z := -6.0
	var k := 0
	while z > -length:
		var side := 1.0 if k % 2 == 0 else -1.0
		var xf := []
		var col := []
		for row in 3:
			_box(Vector3(side * (15.0 + row * 1.4), -3.2 + row * 0.8, z), Vector3(1.4, 2.8, 12.0), Art.wood())
			for i in 8:
				var t := Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(side * (15.0 + row * 1.4), -1.8 + row * 0.8, z + 5.2 - i * 1.45))
				xf.append(t)
				col.append(Ruebling.COLORS[rng.randi() % 8])
		_multi(mesh, m, xf, col, 90.0)
		z -= 24.0
		k += 1
