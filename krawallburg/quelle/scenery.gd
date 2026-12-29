# Umgebung: Licht, Himmel, Wasser mit Spiegelung, Gelände, Vegetation, Burg, Publikum.
class_name Scenery
extends Node3D

var env: Environment
var sun: DirectionalLight3D
var water_mat: ShaderMaterial
var mirror_vp: SubViewport
var mirror_cam: Camera3D
var grass_nodes: Array = []
var high := true

func _init() -> void:
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-31, 48, 0)
	sun.light_color = Color(1.0, 0.76, 0.5)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 55.0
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
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.93, 0.6, 0.45)
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.15
	env.fog_height = -0.3
	env.fog_height_density = 0.12
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.18
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

func build(length: float) -> void:
	_water()
	_terrain(length)
	_vegetation(length)
	_castle(Vector3(0, 0, -length - 34.0))
	_crowd(length)

func set_quality(h: bool) -> void:
	high = h
	sun.shadow_enabled = h
	env.glow_enabled = h
	for g in grass_nodes:
		g.visible = h
	if water_mat:
		water_mat.set_shader_parameter("use_reflection", 1.0 if h else 0.0)
		mirror_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if h else SubViewport.UPDATE_DISABLED

func _water() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	water_mat = Art.shader(Art.WATER)
	water_mat.set_shader_parameter("noise_tex", Art.noise_texture())
	var w := MeshInstance3D.new()
	w.mesh = pm
	w.material_override = water_mat
	w.position = Vector3(0, Course.WATER_Y, -50)
	w.layers = 2
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(w)
	mirror_vp = SubViewport.new()
	mirror_vp.size = Vector2i(384, 384)
	add_child(mirror_vp)
	mirror_cam = Camera3D.new()
	mirror_cam.cull_mask = 1
	mirror_cam.far = 180.0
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
	var side := smoothstep(14.0, 26.0, absf(x))
	var back := smoothstep(length + 12.0, length + 24.0, -z)
	var front := smoothstep(16.0, 28.0, z)
	var k := maxf(side, maxf(back, front))
	var hill := 0.3 + maxf(0.0, n.get_noise_2d(x, z) + 0.25) * 9.0 + maxf(0.0, absf(x) - 34.0) * 0.22
	return lerpf(-4.5, hill, k)

func _terrain(length: float) -> void:
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.035
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 3.0
	var nx := 50
	var nz := int((length + 130.0) / step)
	for iz in nz + 1:
		for ix in nx + 1:
			var x := -75.0 + ix * step
			var z := 45.0 - iz * step
			st.add_vertex(Vector3(x, _height(x, z, length, n), z))
	for iz in nz:
		for ix in nx:
			var a := iz * (nx + 1) + ix
			var b := a + nx + 1
			for i in [a, b + 1, a + 1, a, b, b + 1]:
				st.add_index(i)
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := Art.shader(Art.TERRAIN)
	mat.set_shader_parameter("noise_tex", Art.noise_texture())
	m.material_override = mat
	add_child(m)

func _cards(size: float, height: float, count: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in count:
		var b := Basis(Vector3.UP, PI * k / count)
		var q := [[Vector3(-size, 0, 0), Vector2(0, 1)], [Vector3(-size, height, 0), Vector2(0, 0)],
			[Vector3(size, height, 0), Vector2(1, 0)], [Vector3(size, 0, 0), Vector2(1, 1)]]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_uv(q[i][1])
			st.set_color(Color.WHITE)
			st.set_normal(Vector3.UP)
			st.add_vertex(b * q[i][0])
	return st.commit()

func _multi(mesh: Mesh, mat: Material, xforms: Array, colors: Array, range_end := 0.0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.visibility_range_end = range_end
	add_child(mi)
	return mi

func _vegetation(length: float) -> void:
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.035
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var trunks := []
	var tc := []
	var crowns := []
	var cc := []
	for i in 260:
		var x := rng.randf_range(19, 60) * (1.0 if i % 2 == 0 else -1.0)
		var z := rng.randf_range(-length - 60, 35)
		var y := _height(x, z, length, n)
		if y < -0.5 or (absf(x) < 24 and z < -length - 16):
			continue
		var s := rng.randf_range(0.8, 1.5)
		trunks.append(Transform3D(Basis().scaled(Vector3(s, s, s)), Vector3(x, y + 1.0 * s, z)))
		tc.append(Color.WHITE)
		crowns.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(x, y + 1.2 * s, z)))
		cc.append(Color(1, 1, 1).lerp(Color(1.5, 0.9, 0.5), rng.randf() * 0.7))
	var tm := CylinderMesh.new()
	tm.top_radius = 0.14
	tm.bottom_radius = 0.26
	tm.height = 2.2
	tm.radial_segments = 7
	tm.rings = 1
	_multi(tm, Art.wood(), trunks, tc)
	var leaf := Art.shader(Art.FOLIAGE)
	leaf.set_shader_parameter("tex", Art.leaf_texture("leaves", false))
	_multi(_cards(1.9, 3.8, 3), leaf, crowns, cc)
	var grass := Art.shader(Art.FOLIAGE)
	grass.set_shader_parameter("tex", Art.leaf_texture("grass", true))
	var gm := _cards(0.55, 0.85, 2)
	# Gras in Abschnitten, damit weit entfernte Stücke ausgeblendet werden (LOD).
	var z0 := 30.0
	while z0 > -length - 40.0:
		var xf := []
		var col := []
		for i in 260:
			var x := rng.randf_range(15, 34) * (1.0 if i % 2 == 0 else -1.0)
			var z := z0 - rng.randf() * 30.0
			var y := _height(x, z, length, n)
			if y < -0.9:
				continue
			xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.4)), Vector3(x, y - 0.05, z)))
			col.append(Color(1, 1, 1).lerp(Color(1.4, 1.1, 0.6), rng.randf()))
		if not xf.is_empty():
			grass_nodes.append(_multi(gm, grass, xf, col, 65.0))
		z0 -= 30.0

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
	var xf := []
	var col := []
	for s in [-1.0, 1.0]:
		var z := -4.0
		while z > -length:
			for row in 3:
				_box(Vector3(s * (10.6 + row * 1.1), -2.2 + row * 0.7, z - 5.0), Vector3(1.1, 2.6, 10.0), Art.wood())
				for i in 9:
					xf.append(Transform3D(Basis(), Vector3(s * (10.6 + row * 1.1), -0.35 + row * 0.7, z - 0.6 - i * 1.1 + rng.randf_range(-0.2, 0.2))))
					col.append(Color.from_hsv(rng.randf(), 0.65, 0.9))
			z -= 16.0
	var cap := CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 1.1
	cap.radial_segments = 8
	cap.rings = 3
	var m := Art.shader("""
shader_type spatial;
void vertex() { VERTEX.y += max(0.0, sin(TIME * 5.0 + float(INSTANCE_ID) * 2.3)) * 0.22; }
void fragment() { ALBEDO = pow(COLOR.rgb, vec3(2.2)); ROUGHNESS = 0.8; }
""")
	_multi(cap, m, xf, col, 75.0)
