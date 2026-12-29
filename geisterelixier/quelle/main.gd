extends Node3D
const COL := [Color("ff5a2b"), Color("2fb2ff"), Color("6fe03a"), Color("a45cff"), Color("ffc72e"), Color("ff7ac6")]
const DEEP := [Color("a3161d"), Color("1450c8"), Color("16803a"), Color("4a1fb8"), Color("d06a08"), Color("b3267f")]
const PX := [-3.4, -1.7, 0.0, 1.7, 3.4]
const PZ := -1.35
const LC := Vector3(0, 0.42, -4.45)
const HS := 2.4
const RR := 1.6
const TOPS := {4: 0.44, 6: 0.52, 8: 0.5}

var lv := 1; var L := {}; var grid := []; var bots := []; var ring := []; var queue := []; var off := 0.0; var qa := 0.0
var peds := []; var shots := []; var crystals := {}; var hist := []; var gone := 0; var over := true; var stuck := 0.0; var mode := false; var idle := 0.0
var per := 0.0; var sp := 0.0; var combo := 0; var combo_t := 0.0; var best_combo := 0; var paused := false
var cam := Camera3D.new(); var env := Environment.new(); var sun := DirectionalLight3D.new(); var lamp := OmniLight3D.new(); var cat: Familiar
var cam_base := Transform3D(); var cam_fov := 34.0; var shake := 0.0; var punch := 0.0; var blur := 0.0
var post: ColorRect; var post_m: ShaderMaterial; var hi := true; var auto_q := true; var ft := 0.0; var fc := 0
var meshes := {}; var mm := []; var blob: MultiMeshInstance3D; var brew: ShaderMaterial; var count: Label3D; var level_root := Node3D.new(); var qpath := Curve3D.new(); var qlen := 0.0
var arrow_mesh: ArrayMesh; var crystal_mesh: ArrayMesh; var stone_mesh: ArrayMesh; var stone_m: StandardMaterial3D; var wood_m: StandardMaterial3D; var brass_m: StandardMaterial3D; var crystal_m: StandardMaterial3D; var arrow_m: StandardMaterial3D; var part_mesh: Mesh; var hint_ring: MeshInstance3D
var bmm := {}; var amm: MultiMesh; var bufs := []; var fbas: PackedFloat32Array; var warm := 0; var sdt := 0.016; var res := 1280.0; var intro := 0.0; var slow := 0; var sh_ok := not (OS.has_feature("web_ios") or OS.has_feature("web_android"))
var font: Font = load("res://font.ttf"); var cb; var time := 0.0

func say(d: Dictionary) -> void:
	if OS.has_feature("web"): JavaScriptBridge.get_interface("window").elxEvent(JSON.stringify(d))
func snd(k: String, v := 0) -> void: say({t = "snd", k = k, v = v})

func _ready() -> void:
	per = 4 * HS + TAU * RR; sp = per / Logic.RING
	materials(); build_meshes(); lights(); workshop(); add_child(level_root); overlay()
	get_viewport().size_changed.connect(fit); fit()
	if OS.has_feature("web"):
		cb = JavaScriptBridge.create_callback(func(a): command(str(a[0]))); JavaScriptBridge.get_interface("window").elxCmd = cb
	else: start(int(OS.get_environment("LV")) if OS.has_environment("LV") else 1)

func command(s: String) -> void:
	var p := s.split(":")
	match p[0]:
		"start": start(int(p[1]))
		"undo": undo()
		"wand": mode = p[1] == "1"; hud()
		"extra": extra()
		"pause": paused = p[1] == "1"
		"quality": auto_q = p.size() < 3; quality(p[1] == "1")

# ---------- Materialien ----------
func pbr(nm: String, tint: Color, nrm := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_texture = load("res://tex/%s_a.png" % nm); m.albedo_color = tint; m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
	m.normal_enabled = true; m.normal_texture = load("res://tex/%s_n.png" % nm); m.normal_scale = nrm; m.roughness = 0.72
	return m
func shm(f: String, p := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shd/%s.gdshader" % f)
	for k in p: m.set_shader_parameter(k, p[k])
	return m
func materials() -> void:
	stone_m = pbr("stone", Color(1, 1, 1), 0.9); wood_m = pbr("wood", Color(0.74, 0.66, 0.5), 0.6)
	brass_m = StandardMaterial3D.new(); brass_m.vertex_color_use_as_albedo = true; brass_m.vertex_color_is_srgb = true; brass_m.albedo_color = Color(0.72, 0.68, 0.7); brass_m.metallic = 0.6; brass_m.roughness = 0.4; brass_m.roughness_texture = null; brass_m.rim_enabled = true; brass_m.rim = 0.5
	crystal_m = StandardMaterial3D.new(); crystal_m.albedo_color = Color("2fa8d8"); crystal_m.roughness = 0.08; crystal_m.emission_enabled = true; crystal_m.emission = Color("0d4f9a"); crystal_m.emission_energy_multiplier = 0.5; crystal_m.rim_enabled = true; crystal_m.rim = 0.6
	arrow_m = StandardMaterial3D.new(); arrow_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; arrow_m.vertex_color_use_as_albedo = true

# ---------- Formen ----------
## Alle Flaschen einer Form in einem Zeichenaufruf. Zusatzdaten: Element, Füllung, Zustand (1 Nebel, 2 Eis), Glühen.
func bottle_mm(cap: int, n: int, par: Node) -> MultiMesh:
	var x := MultiMesh.new(); x.transform_format = MultiMesh.TRANSFORM_3D; x.use_colors = true; x.use_custom_data = true; x.mesh = meshes[cap]; x.instance_count = n
	for i in n: x.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)); x.set_instance_color(i, Color.WHITE)
	var I := MultiMeshInstance3D.new(); I.multimesh = x; I.material_override = shm("bottle", {top = TOPS[cap] + 0.02, base = PackedColorArray(COL), deep = PackedColorArray(DEEP)}); I.custom_aabb = AABB(Vector3(-12, -2, -9), Vector3(24, 14, 24)); I.cast_shadow = 1 if n == 64 else 0; par.add_child(I); return x
func build_meshes() -> void:
	var G := Color(0, 0, 1); var K := Color(0.62, 0.4, 0.22); var K2 := Color(0.4, 0.24, 0.13); var M := Color(1, 0.72, 0.32)
	var neck := func(y: float, r: float) -> Array: return [[r, y, G], [r, y + 0.07, G], [r + 0.035, y + 0.075, M], [r + 0.035, y + 0.115, M], [r, y + 0.12, M], [r - 0.015, y + 0.12, K2], [r + 0.005, y + 0.2, K], [r - 0.02, y + 0.225, K], [0.0, y + 0.23, K]]
	for cap in [4, 6, 8]:
		var g := Geo.new(); var pr := []
		match cap:
			4: pr = [[0.0, 0.0, G], [0.18, 0.0, G], [0.27, 0.05, G], [0.325, 0.16, G], [0.32, 0.27, G], [0.25, 0.38, G], [0.14, 0.44, G]] + neck.call(0.46, 0.115)
			6: pr = [[0.0, 0.0, G], [0.3, 0.0, G], [0.355, 0.04, G], [0.35, 0.12, G], [0.25, 0.34, G], [0.15, 0.48, G]] + neck.call(0.52, 0.115)
			8: pr = [[0.0, 0.0, G], [0.32, 0.0, G], [0.385, 0.05, G], [0.39, 0.16, G], [0.4, 0.3, G], [0.37, 0.4, G], [0.24, 0.47, G]] + neck.call(0.5, 0.17)
		g.lathe(Vector3.ZERO, pr, 6 if cap == 6 else 20); meshes[cap] = g.mesh()
	# Pfeil, leicht gewölbt, mit dunklem Rand
	var a := Geo.new(); var pts := [Vector2(0, 0.2), Vector2(0.18, 0.02), Vector2(0.075, 0.02), Vector2(0.075, -0.17), Vector2(-0.075, -0.17), Vector2(-0.075, 0.02), Vector2(-0.18, 0.02)]
	for lay in [[1.0, 0.012, Color.WHITE], [1.32, 0.0, Color(0.1, 0.05, 0.18)]]:
		for i in [[0, 1, 6], [2, 3, 4], [2, 4, 5]]:
			var P := []
			for k in i:
				var q: Vector2 = pts[k]; if lay[0] > 1.0: q += Vector2(signf(q.x) * 0.045, signf(q.y - 0.01) * 0.04 if k != 1 and k != 6 and k != 2 and k != 5 else -0.03) + (Vector2(0, 0.03) if k == 0 else Vector2(signf(q.x) * 0.03, 0) if k == 1 or k == 6 else Vector2.ZERO)
				P.append(Vector3(q.x, q.y, lay[1]))
			a.tri(P, [Vector3.BACK, Vector3.BACK, Vector3.BACK], [lay[2], lay[2], lay[2]])
	arrow_mesh = a.mesh()
	# Geister: sechs Silhouetten, damit man sie nicht nur an der Farbe erkennt
	var S := Color(0.2, 0, 0); var E := Color(0.2, 0.9, 0)
	var peak := func(t: float, at: float, w: float) -> float: return exp(-pow(wrapf(t - at, -PI, PI) / w, 2))
	var F := [
		func(t): return 0.36 + 0.27 * peak.call(t, PI / 2, 0.3) + 0.12 * peak.call(t, PI / 2 + 0.85, 0.22) + 0.1 * peak.call(t, PI / 2 - 0.8, 0.2),
		func(t): return 0.41 + 0.0 * t,
		func(t): return 0.36,
		func(t): return 0.37 + 0.2 * peak.call(t, PI / 2 + 0.7, 0.2) + 0.2 * peak.call(t, PI / 2 - 0.7, 0.2) + (0.05 * cos(t * 9) if sin(t) < -0.3 else 0.0),
		func(t): return 0.35 + 0.17 * pow(0.5 + 0.5 * cos(5 * (t - PI / 2)), 1.6),
		func(t): return 0.47 * (0.62 + 0.38 * absf(cos(t))) + 0.1 * peak.call(t, -PI / 2, 0.35) - 0.12 * peak.call(t, PI / 2, 0.3)]
	for i in 6:
		var g := Geo.new(); g.puff(Vector3.ZERO, F[i], 0.27, S, 22, E)
		if i == 1: g.ball(Vector3(0.3, 0.42, 0), Vector3(0.09, 0.09, 0.09), E, 8); g.ball(Vector3(0.13, 0.55, 0), Vector3(0.05, 0.05, 0.05), E, 6)
		if i == 2:
			for s in [-1, 1]: g.puff(Vector3(s * 0.2, 0.47, 0), func(t): return 0.1 + 0.2 * peak.call(t, PI / 2 - s * 0.85, 0.5), 0.07, E, 14)
		for s in [-1, 1]:
			g.ball(Vector3(s * 0.13, 0.0, 0.255), Vector3(0.058, 0.085, 0.03), Color(0, 0, 0), 8); g.ball(Vector3(s * 0.13 + 0.02, 0.035, 0.285), Vector3(0.022, 0.026, 0.01), Color(1, 1, 1), 6)
		var I := MultiMeshInstance3D.new(); var x := MultiMesh.new(); x.transform_format = MultiMesh.TRANSFORM_3D; x.mesh = g.mesh(); x.instance_count = 90; x.visible_instance_count = 0; I.multimesh = x
		I.material_override = shm("spirit", {base = COL[i], deep = DEEP[i], sway = [0.09, 0.03, 0.05, 0.05, 0.02, 0.03][i]}); I.cast_shadow = 0; I.custom_aabb = AABB(Vector3(-9, -2, -9), Vector3(18, 14, 24)); add_child(I); mm.append(x)
	var g := Geo.new()
	for q in [[Vector3(0, 0, 0), 0.17, 0.72, 0.0, 0.0], [Vector3(0.2, 0, 0.05), 0.11, 0.48, -0.4, 0.1], [Vector3(-0.19, 0, 0.08), 0.12, 0.42, 0.45, 0.15], [Vector3(0.03, 0, 0.2), 0.09, 0.34, 0.0, 0.5], [Vector3(-0.05, 0, -0.18), 0.1, 0.5, 0.1, -0.4]]:
		var bs := Basis.from_euler(Vector3(q[4], q[1] * 20, q[3]))
		for j in 6:
			var P := []
			for k in [j, j + 1]: var t: float = TAU * k / 6; P.append(Vector3(cos(t) * q[1], 0, sin(t) * q[1]))
			var U: Vector3 = Vector3.UP * float(q[2]) * 0.72; var t2 := TAU * (j + 0.5) / 6; var nn: Vector3 = bs * Vector3(cos(t2), 0.1, sin(t2)); var W := [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]
			g.quad([q[0] + bs * P[0], q[0] + bs * P[1], q[0] + bs * (P[1] * 1.12 + U), q[0] + bs * (P[0] * 1.12 + U)], [nn, nn, nn, nn], W)
			var n2: Vector3 = bs * Vector3(cos(t2), 0.8, sin(t2)).normalized(); g.tri([q[0] + bs * (P[0] * 1.12 + U), q[0] + bs * (P[1] * 1.12 + U), q[0] + bs * Vector3(0, q[2], 0)], [n2, n2, n2], W.slice(0, 3))
	crystal_mesh = g.mesh()
	g = Geo.new(); g.box(Vector3(0, 0.2, 0), Vector3(0.92, 0.4, 0.92), Color(0.62, 0.56, 0.72), 0.07); g.box(Vector3(0, 0.47, 0), Vector3(0.66, 0.16, 0.66), Color(0.7, 0.63, 0.8), 0.05); stone_mesh = g.bake_uv(0.33).mesh()
	for cap in [4, 6, 8]: bmm[cap] = bottle_mm(cap, 64, self)
	amm = MultiMesh.new(); amm.transform_format = MultiMesh.TRANSFORM_3D; amm.use_colors = true; amm.mesh = arrow_mesh; amm.instance_count = 64
	var AI := MultiMeshInstance3D.new(); AI.multimesh = amm; AI.material_override = arrow_m; AI.cast_shadow = 0; AI.custom_aabb = AABB(Vector3(-9, -2, -9), Vector3(18, 14, 24)); add_child(AI)
	for e in 6: var bf := PackedFloat32Array(); bf.resize(90 * 12); bufs.append(bf)
	var qm := QuadMesh.new(); qm.size = Vector2.ONE * 0.13; part_mesh = qm

# ---------- Licht ----------
func lights() -> void:
	var sky := Sky.new(); var sm := ProceduralSkyMaterial.new(); sm.sky_top_color = Color("5a4a9a"); sm.sky_horizon_color = Color("ffb070"); sm.ground_horizon_color = Color("8a4f6a"); sm.ground_bottom_color = Color("20122e"); sky.sky_material = sm; sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky; env.background_mode = Environment.BG_COLOR; env.background_color = Color("1a1026"); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("a9b4e6"); env.ambient_light_energy = 0.62; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_exposure = 1.0; env.tonemap_white = 5.0
	env.glow_enabled = true; env.glow_intensity = 0.55; env.glow_bloom = 0.04; env.glow_hdr_threshold = 0.95; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true; env.fog_light_color = Color("5a3f70"); env.fog_density = 0.003; env.fog_height = 0.0; env.fog_height_density = 0.05
	env.adjustment_enabled = true; env.adjustment_saturation = 1.22; env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun.rotation = Vector3(-0.95, PI + 0.55, 0); sun.light_color = Color("ffc890"); sun.light_energy = 1.35; sun.shadow_enabled = true; sun.shadow_blur = 1.6; sun.shadow_opacity = 0.8; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; sun.directional_shadow_max_distance = 40; sun.shadow_bias = 0.04; add_child(sun)
	var f := DirectionalLight3D.new(); f.rotation = Vector3(-0.9, -0.5, 0); f.light_color = Color("a9a0ff"); f.light_energy = 0.55; add_child(f)
	lamp.position = Vector3(-4.4, 3.0, -6.4); lamp.light_color = Color("ff9a45"); lamp.light_energy = 3.0; lamp.omni_range = 9; add_child(lamp)
	var o := OmniLight3D.new(); o.position = LC + Vector3(1.7, 1.8, 0.4); o.light_color = Color("b06aff"); o.light_energy = 2.2; o.omni_range = 5; add_child(o)

func put(g: Geo, m: Material, par: Node = self, shadow := true) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = g.mesh(); i.material_override = m; i.cast_shadow = 1 if shadow else 0; par.add_child(i); return i

# ---------- Werkstatt ----------
func workshop() -> void:
	var st := Geo.new(); var wd := Geo.new(); var br := Geo.new(); var pl := Geo.new(); var r := RandomNumberGenerator.new(); r.seed = 8
	# Bodenplatten des Spielfelds
	for y in 8: for x in 8:
		st.box(Vector3(x - 3.5, -0.12, y + 0.5), Vector3(0.97, 0.24, 0.97), Color.from_hsv(0.5 + (x + y) * 0.019, 0.5, (0.66 if (x + y) % 2 else 0.54) + r.randf() * 0.04), 0.035, 0.6)
	st.box(Vector3(0, -0.3, 4), Vector3(8.2, 0.2, 8.2), Color(0.12, 0.09, 0.17), 0.02)
	for s in [-1, 1]: wd.box(Vector3(s * 4.27, 0.02, 4), Vector3(0.42, 0.5, 9.0), Color(0.72, 0.46, 0.34), 0.09); wd.box(Vector3(0, 0.02, 4 + s * 4.27), Vector3(8.2, 0.5, 0.42), Color(0.72, 0.46, 0.34), 0.09)
	for sx in [-1, 1]: for sz in [-1, 1]: br.box(Vector3(sx * 4.27, 0.06, 4 + sz * 4.27), Vector3(0.62, 0.56, 0.62), Color(1, 0.72, 0.36), 0.1); br.ball(Vector3(sx * 4.27, 0.36, 4 + sz * 4.27), Vector3(0.14, 0.09, 0.14), Color(1, 0.8, 0.45), 10)
	# Werkbank aus Bohlen
	for i in 18: var k := r.randf_range(0.62, 0.86); wd.box(Vector3(r.randf_range(-0.4, 0.4), -0.42, -7.6 + i * 1.12), Vector3(34, 0.34, 1.08), Color(k, k * 0.76, k * 0.72), 0.05, 0.5)
	# Rückwand
	for row in 9: for i in 22:
		var x := (i - 10.5) * 1.62 + (0.8 if row % 2 else 0.0); var y := -0.1 + row * 0.86
		if absf(x) < 2.6 and y > 0.9 and y < 5.6: continue
		st.box(Vector3(x, y + 0.43, -8.6 + r.randf_range(-0.06, 0.06)), Vector3(1.58, 0.83, 0.7), Color.from_hsv(r.randf_range(0.53, 0.74), 0.5, r.randf_range(0.5, 0.68)), 0.08, 0.75)
	# Fenster mit Steinbogen
	var win := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(4.6, 4.9); win.mesh = q; win.position = Vector3(0, 3.3, -8.75); win.material_override = shm("window"); win.cast_shadow = 0; add_child(win)
	for i in 13:
		var t := PI * i / 12; var p := Vector3(cos(t) * 2.5, 3.5 + sin(t) * 2.3, -8.3); st.box(p, Vector3(0.62, 0.62, 0.8), Color(0.95, 0.72, 0.62), 0.08, 0.85)
	for s in [-1, 1]: for i in 5: st.box(Vector3(s * 2.55, 0.9 + i * 0.6, -8.3), Vector3(0.62, 0.56, 0.8), Color(0.95, 0.72, 0.62), 0.08, 0.85)
	st.box(Vector3(0, 0.72, -8.1), Vector3(5.9, 0.3, 1.2), Color(0.98, 0.76, 0.64), 0.08); br.box(Vector3(0, 3.2, -8.55), Vector3(0.12, 5, 0.14), Color(0.35, 0.25, 0.2), 0.03); br.box(Vector3(0, 3.5, -8.55), Vector3(4.8, 0.12, 0.14), Color(0.35, 0.25, 0.2), 0.03)
	# Regale voller Flaschen
	var deco := [[], [], [], [], [], []]
	for s in [-1, 1]: for lvl in 3:
		var y := 1.35 + lvl * 1.35; wd.box(Vector3(s * 6.3, y, -7.9), Vector3(6.2, 0.16, 0.95), Color(0.66, 0.42, 0.3), 0.04, 0.8)
		for i in 9:
			var x: float = s * (3.7 + i * 0.66 + r.randf() * 0.12)
			if r.randf() < 0.28: var hh := r.randf_range(0.5, 0.75); pl.box(Vector3(x, y + 0.08 + hh / 2, -7.95), Vector3(0.2, hh, 0.5), Color.from_hsv(r.randf(), 0.8, 0.95), 0.03, 0.8); pl.box(Vector3(x + 0.23, y + 0.06 + hh / 2, -7.95), Vector3(0.18, hh * 0.9, 0.48), Color.from_hsv(r.randf(), 0.8, 0.9), 0.03, 0.8)
			else: deco[r.randi() % 6].append([Vector3(x, y + 0.08, -7.85), r.randf_range(0.9, 1.25), [4, 6, 8][r.randi() % 3]])
	for cap in [4, 6, 8]:
		var l := []
		for e in 6: for d in deco[e]: if d[2] == cap: l.append([d[0], d[1], e])
		var x := bottle_mm(cap, l.size(), self)
		for i in l.size(): x.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * l[i][1]), l[i][0])); x.set_instance_custom_data(i, Color(l[i][2], 0.9, 0, 0))
	# Rinne für die Geister
	var path := PackedVector3Array()
	for i in 96: path.append(at(per * i / 96) - Vector3(0, 0.24, 0))
	var bc := Color(0.95, 0.64, 0.32); var dk := Color(0.08, 0.36, 0.5)
	br.sweep(path, [[0.36, -0.2, bc * 0.5], [0.4, 0.1, bc], [0.37, 0.17, bc], [0.3, 0.17, bc], [0.27, 0.08, dk], [0.2, 0.0, dk], [-0.2, 0.0, dk], [-0.27, 0.08, dk], [-0.3, 0.17, bc], [-0.37, 0.17, bc], [-0.4, 0.1, bc], [-0.36, -0.2, bc * 0.5]].map(func(a): return a), true)
	for i in 10: var p := at(per * (i + 0.5) / 10); br.lathe(Vector3(p.x, -0.28, p.z), [[0.24, 0, bc * 0.6], [0.2, 0.08, bc], [0.09, 0.16, bc * 0.8], [0.12, 0.5, bc]], 10)
	# Kessel mit Sud
	var kp := LC + Vector3(2.05, -0.35, 0.0); var ir := Color(0.3, 0.25, 0.42); br.lathe(kp, [[0.0, -0.28, ir * 0.4], [0.55, -0.25, ir * 0.4], [0.86, 0.0, ir * 0.7], [0.98, 0.32, ir], [0.88, 0.62, ir], [0.8, 0.7, ir], [0.94, 0.76, bc], [0.98, 0.84, bc], [0.9, 0.88, bc], [0.78, 0.84, bc], [0.74, 0.6, ir * 0.4]], 28)
	for s in [-1, 1]: br.tube(Geo.catmull([kp + Vector3(s * 0.9, 0.5, 0.1), kp + Vector3(s * 1.12, 0.42, 0.2), kp + Vector3(s * 1.1, 0.18, 0.25), kp + Vector3(s * 0.93, 0.2, 0.2)], 5), 0.055, bc, 8)
	var cg := Geo.new(); cg.lathe(Vector3.ZERO, [[0.0, 0.0, Color.WHITE], [0.4, 0, Color.WHITE], [0.8, 0.0, Color.WHITE]], 28); brew = shm("brew"); var ci := put(cg, brew, self, false); ci.position = kp + Vector3(0, 0.72, 0)
	count = Label3D.new(); count.font = font; count.font_size = 72; count.pixel_size = 0.0085; count.outline_size = 26; count.outline_modulate = Color(0.12, 0.05, 0.22); count.position = kp + Vector3(0, 1.02, 0.35); count.rotation.x = -0.95; count.no_depth_test = true; count.render_priority = 5; add_child(count)
	bubbles(kp + Vector3(0, 0.75, 0), 0.6, Color("c58bff"), 12, 0.7)
	# Glasrohr mit Vorschau, Catmull-Rom
	var a0 := kp + Vector3(-0.55, 0.95, 0); var pts := [a0, LC + Vector3(0.75, 0.55, -0.35), LC + Vector3(-0.35, 0.2, 0.15), LC + Vector3(-1.5, 0.15, 0.3), LC + Vector3(-2.6, 0.12, -0.2), LC + Vector3(-HS - RR + 0.38, 0.1, 0)]
	var cp := Geo.catmull(pts, 10); var rev := cp.duplicate(); rev.reverse()
	for p in rev: qpath.add_point(p)
	qlen = qpath.get_baked_length()
	var tg := Geo.new(); tg.tube(cp, 0.29, Color.WHITE, 12); put(tg, shm("tube", {tint = Color(0.75, 0.85, 1)}), self, false)
	for i in [0, 19, 36]:
		var p := cp[i]; var dr := (cp[mini(i + 1, cp.size() - 1)] - cp[maxi(i - 1, 0)]).normalized(); var bs := Basis(Quaternion(Vector3.UP, dr)); br.lathe(p, [[0.29, -0.06, bc], [0.36, -0.05, bc], [0.36, 0.05, bc], [0.29, 0.06, bc]], 14, bs)
	for s in [-1, 1]:
		var k2 := Vector3(s * 7.6, 0.05, -0.6); br.lathe(k2, [[0.0, -0.3, ir * 0.4], [0.9, -0.26, ir * 0.4], [1.4, 0.2, ir * 0.7], [1.55, 0.75, ir], [1.4, 1.25, ir], [1.25, 1.4, ir], [1.5, 1.5, bc], [1.55, 1.62, bc], [1.4, 1.7, bc], [1.22, 1.6, bc], [1.15, 1.2, ir * 0.4]], 28)
		var bi := put(cg, shm("brew", {tint = COL[2] if s < 0 else COL[0]}), self, false); bi.position = k2 + Vector3(0, 1.42, 0); bi.scale = Vector3.ONE * 1.55; bubbles(k2 + Vector3(0, 1.45, 0), 0.9, COL[2] if s < 0 else COL[0], 10, 0.8)
	# Sockel
	for i in 5:
		var p := Vector3(PX[i], -0.25, PZ); var en := Color.from_hsv([0.0, 0.1, 0.42, 0.56, 0.83][i], 0.75, 0.95); br.lathe(p, [[0.74, 0, en * 0.5], [0.72, 0.1, en], [0.58, 0.17, en], [0.56, 0.24, bc], [0.62, 0.3, bc], [0.6, 0.34, bc], [0.46, 0.34, dk], [0.0, 0.33, dk]], 24)
		var lb := Label3D.new(); lb.font = font; lb.font_size = 64; lb.pixel_size = 0.0068; lb.outline_size = 24; lb.outline_modulate = Color(0.12, 0.05, 0.2); lb.position = p + Vector3(0, 0.42, 0.68); lb.rotation.x = -1.0; lb.no_depth_test = true; lb.render_priority = 4; add_child(lb)
		var gl := Geo.new(); gl.lathe(Vector3.ZERO, [[0.43, 0, Color.WHITE], [0.5, 0.012, Color.WHITE], [0.56, 0, Color.WHITE]], 28); var gm := StandardMaterial3D.new(); gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gm.albedo_color = Color(0.4, 0.3, 0.6); var gi := put(gl, gm, self, false); gi.position = p + Vector3(0, 0.35, 0)
		peds.append({i = i, pos = p + Vector3(0, 0.34, 0), open = i < 4, b = null, label = lb, ring = gm})
	# Kerzen, Bücher, Mörser
	for p in [Vector3(-4.75, -0.25, -6.5), Vector3(-5.2, -0.25, -6.0), Vector3(5.0, -0.25, -6.6), Vector3(5.3, -0.25, -2.6), Vector3(-5.4, -0.25, -2.9)]:
		var h := r.randf_range(0.5, 1.0); var cc := Color.from_hsv(fposmod(p.x * 0.37 + p.z * 0.21, 1.0), 0.55, 1.0); pl.lathe(p, [[0.17, 0, cc * 0.8], [0.16, h, cc], [0.0, h - 0.03, cc]], 12); br.lathe(p, [[0.34, 0, bc], [0.36, 0.06, bc], [0.2, 0.07, bc]], 14); flame(p + Vector3(0, h + 0.14, 0))
	for i in 3: pl.box(Vector3(3.9, -0.13 + i * 0.24, -7.05), Vector3(1.3 - i * 0.15, 0.22, 0.85), [Color(0.7, 0.3, 0.35), Color(0.3, 0.5, 0.65), Color(0.5, 0.65, 0.35)][i], 0.05, 0.7, 0.1 * i)
	cat = Familiar.new(); cat.position = Vector3(-2.9, -0.25, -6.95); cat.scale = Vector3.ONE * 1.25; add_child(cat)
	# Lichterkette und Wimpel
	var cord := Geo.catmull([Vector3(-9, 4.6, -7.6), Vector3(-6, 3.75, -7.35), Vector3(-3.1, 4.5, -7.6), Vector3(0, 3.55, -7.3), Vector3(3.1, 4.5, -7.6), Vector3(6, 3.75, -7.35), Vector3(9, 4.6, -7.6)], 10); pl.tube(cord, 0.025, Color(0.25, 0.15, 0.3), 5); var bl := Geo.new()
	for i in range(1, cord.size() - 1, 2):
		var p := cord[i]; var c: Color = COL[(i / 2) % 6]
		if i % 4 == 1: bl.ball(p - Vector3(0, 0.13, 0), Vector3(0.11, 0.14, 0.11), c * 1.25, 8)
		else: var w := [Vector3.BACK, Vector3.BACK, Vector3.BACK]; pl.tri([p + Vector3(-0.21, 0, 0.02), p + Vector3(0.21, 0, 0.02), p + Vector3(0, -0.5, 0.05)], w, [c, c, c])
	var blm := StandardMaterial3D.new(); blm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; blm.vertex_color_use_as_albedo = true; put(bl, blm, self, false)
	# Efeu: Blattkarten mit Alpha-Scissor, per MultiMesh
	var tr := []
	for v in 9:
		var x0 := [-5.4, -3.9, -3.25, 3.25, 3.7, 4.8, 6.4, -7.0, 0.6][v] as float; var top := 6.6 if v < 8 else 5.9; var ln := r.randf_range(1.6, 3.8) if v < 8 else 0.8
		for i in int(ln * 7): var s := r.randf_range(0.3, 0.5); tr.append(Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.9, 0), r.randf_range(-0.7, 0.7), PI + r.randf_range(-0.9, 0.9))).scaled(Vector3.ONE * s), Vector3(x0 + sin(i * 0.4 + v) * 0.18 + r.randf_range(-0.15, 0.15), top - i / 7.0, -7.85 + r.randf() * 0.25)))
	var IV := MultiMeshInstance3D.new(); var ix := MultiMesh.new(); ix.transform_format = MultiMesh.TRANSFORM_3D; var lq := QuadMesh.new(); ix.use_colors = true; ix.mesh = lq; ix.instance_count = tr.size()
	for i in tr.size(): ix.set_instance_transform(i, tr[i]); ix.set_instance_color(i, [Color(3, 0.5, 1.8), Color(3, 1.1, 0.4)][i % 2] if i % 6 < 1 else Color(0.8, 1.15, 0.7))
	var lm := StandardMaterial3D.new(); lm.albedo_texture = load("res://tex/leaf.png"); lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; lm.cull_mode = BaseMaterial3D.CULL_DISABLED; lm.backlight_enabled = true; lm.backlight = Color(0.4, 0.5, 0.2); lm.roughness = 0.7; lm.vertex_color_use_as_albedo = true; IV.material_override = lm; IV.multimesh = ix; IV.cast_shadow = 0; add_child(IV)
	put(st.bake_uv(0.33), stone_m, self, false); put(wd.bake_uv(0.3), wood_m, self, false); put(br, brass_m); var pm2 := StandardMaterial3D.new(); pm2.vertex_color_use_as_albedo = true; pm2.vertex_color_is_srgb = true; pm2.albedo_color = Color(0.8, 0.76, 0.8); pm2.roughness = 0.8; put(pl, pm2)
	# Lichtstrahlen und Staub
	for i in 3:
		var g := Geo.new(); var x := -1.5 + i * 1.5; var e := Vector3(x - 1.5 - i * 0.2, 0.0, -1.0 + i * 0.8); g.quad([Vector3(x - 0.6, 5.2, -8.2), Vector3(x + 0.6, 5.2, -8.2), e + Vector3(1.5, 0, 0), e - Vector3(1.5, 0, 0)], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]); put(g, shm("ray", {power = 0.3}), self, false)
	var du := burst(Vector3(0, 2, -2), Color(1, 0.85, 0.6), 26, 0.12, false); du.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; du.emission_box_extents = Vector3(5, 2, 5); du.lifetime = 7; du.preprocess = 7; du.gravity = Vector3(0, 0.03, 0); du.scale_amount_min = 0.2; du.scale_amount_max = 0.45; du.emitting = true
	# Kontaktschatten
	blob = MultiMeshInstance3D.new(); var bx := MultiMesh.new(); bx.transform_format = MultiMesh.TRANSFORM_3D; var pq := PlaneMesh.new(); pq.size = Vector2(1.15, 1.15); bx.mesh = pq; bx.instance_count = 70; blob.multimesh = bx
	var gt := GradientTexture2D.new(); var gr := Gradient.new(); gr.colors = PackedColorArray([Color(0.03, 0, 0.08, 0.75), Color(0.03, 0, 0.08, 0)]); gr.offsets = PackedFloat32Array([0.35, 1.0]); gt.gradient = gr; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1, 0.5)
	var bm := StandardMaterial3D.new(); bm.albedo_texture = gt; bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; blob.material_override = bm; blob.cast_shadow = 0; blob.custom_aabb = AABB(Vector3(-6, -1, -4), Vector3(12, 3, 14)); add_child(blob)
	var hg := Geo.new(); hg.lathe(Vector3.ZERO, [[0.46, 0.02, Color.WHITE], [0.5, 0.05, Color.WHITE], [0.54, 0.02, Color.WHITE]], 28); var hm := StandardMaterial3D.new(); hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; hm.albedo_color = Color(1, 0.95, 0.5); hint_ring = put(hg, hm, self, false); hint_ring.visible = false

func pm(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true; m.albedo_color = c
	var gt := GradientTexture2D.new(); var gr := Gradient.new(); gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)]); gt.gradient = gr; gt.width = 32; gt.height = 32; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1, 0.5); m.albedo_texture = gt; return m
func burst(p: Vector3, c: Color, n: int, v: float, once := true) -> CPUParticles3D:
	var q := CPUParticles3D.new(); q.mesh = part_mesh.duplicate(); q.material_override = pm(c); q.amount = n if hi else maxi(2, n / 2); q.one_shot = once; q.explosiveness = 0.95 if once else 0.0; q.lifetime = 0.8; q.direction = Vector3.UP; q.spread = 180; q.initial_velocity_min = v * 0.4; q.initial_velocity_max = v; q.gravity = Vector3(0, -3, 0); q.scale_amount_min = 0.6; q.scale_amount_max = 1.7; q.cast_shadow = 0
	var cv := Curve.new(); cv.add_point(Vector2(0, 1)); cv.add_point(Vector2(1, 0)); q.scale_amount_curve = cv; q.position = p; add_child(q)
	if once: q.emitting = true; get_tree().create_timer(1.6).timeout.connect(q.queue_free)
	return q
func bubbles(p: Vector3, r: float, c: Color, n: int, v: float) -> void:
	var q := burst(p, c, n, v, false); q.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; q.emission_sphere_radius = r; q.gravity = Vector3(0, 0.4, 0); q.spread = 20; q.lifetime = 1.4; q.emitting = true
func flame(p: Vector3) -> void:
	var g := Geo.new(); g.lathe(Vector3.ZERO, [[0.0, -0.1, Color(1, 0.5, 0.1)], [0.075, -0.03, Color(1, 0.7, 0.2)], [0.05, 0.08, Color(1, 0.9, 0.5)], [0.0, 0.24, Color(1, 0.75, 0.3)]], 8); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.vertex_color_use_as_albedo = true; m.albedo_color = Color(1.6, 1.5, 1.2); var i := put(g, m, self, false); i.position = p; i.set_meta("f", p.x); i.add_to_group("fl")

## Laufbahn: Start links, vorne entlang nach rechts, hinten zurück.
func at(s: float) -> Vector3:
	s = fposmod(s, per); var q := RR * PI / 2; var b := 2 * HS
	if s < q: var t := PI - s / RR; return LC + Vector3(-HS + cos(t) * RR, 0, sin(t) * RR)
	s -= q
	if s < b: return LC + Vector3(-HS + s, 0, RR)
	s -= b
	if s < 2 * q: var t := PI / 2 - s / RR; return LC + Vector3(HS + cos(t) * RR, 0, sin(t) * RR)
	s -= 2 * q
	if s < b: return LC + Vector3(HS - s, 0, -RR)
	s -= b; var t := -PI / 2 - s / RR; return LC + Vector3(-HS + cos(t) * RR, 0, sin(t) * RR)

func overlay() -> void:
	var cl := CanvasLayer.new(); add_child(cl); post = ColorRect.new(); post.set_anchors_preset(Control.PRESET_FULL_RECT); post_m = shm("post"); post.material = post_m; post.mouse_filter = Control.MOUSE_FILTER_IGNORE; post.visible = false; cl.add_child(post)
	var v := ColorRect.new(); v.set_anchors_preset(Control.PRESET_FULL_RECT); v.material = shm("vig"); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; cl.add_child(v); add_child(cam); cam.current = true

## Kamera so legen, dass Spielfeld und Rinne zwischen Kopf- und Fußleiste passen.
func fit() -> void:
	var s := get_viewport().get_visible_rect().size; if s.x < 2: return
	var css := s.y / DisplayServer.screen_get_scale() if OS.has_feature("web") else s.y
	var top := 66.0 / css; var bot := 88.0 / css; var pitch := deg_to_rad(57); var asp := s.x / s.y
	cam_fov = 34.0; var tv := tan(deg_to_rad(cam_fov / 2)); var bs := Basis(Vector3.RIGHT, -pitch); var pts := [Vector3(-4.55, 0.2, 8.5), Vector3(4.55, 0.2, 8.5), Vector3(-4.6, 0.6, -6.1), Vector3(4.6, 0.6, -6.1), Vector3(0, 0.2, 8.55), Vector3(0, 1.0, -6.6)]
	var d := 12.0; var o := Vector3.ZERO
	while d < 80:
		o = bs * Vector3(0, 0, d) + Vector3(0, 0, 1.0); var lo := 1e9; var up := -1e9; var wd := 0.0
		for p in pts: var q: Vector3 = bs.inverse() * (p - o); var y := q.y / -q.z / tv; lo = minf(lo, y); up = maxf(up, y); wd = maxf(wd, absf(q.x / -q.z / tv / asp))
		if up - lo < 2 - 2 * (top + bot) and wd < 0.985:
			cam.v_offset = 0; cam.set_meta("sh", lo - (-1.0 + 2.0 * bot + 0.02)); break
		d += 0.15
	cam.fov = cam_fov; cam.near = 1.0; cam.far = 90; var k: float = cam.get_meta("sh", 0.0); o += bs * Vector3(0, k * tv * d, 0); cam_base = Transform3D(bs, o); cam.transform = cam_base; quality(hi)

func quality(h: bool) -> void:
	hi = h; var v := get_viewport(); sun.shadow_enabled = h and (sh_ok or not auto_q); env.glow_enabled = h; v.msaa_3d = Viewport.MSAA_2X if h else Viewport.MSAA_DISABLED
	res = minf(res, 1000.0) if not h else 1280.0 if not auto_q else res; scale_res(); say({t = "quality", v = h}); ft = 0; fc = 0

func scale_res() -> void:
	var px := get_viewport().get_visible_rect().size; get_viewport().scaling_3d_scale = clampf(res / maxf(px.x, px.y), 0.3, 1.0)

# ---------- Level ----------
func start(n: int) -> void:
	lv = n; L = Logic.build(n); for c in level_root.get_children(): c.queue_free()
	grid = []; grid.resize(64); grid.fill(0); bots = []; crystals = {}; shots = []; hist = []; gone = 0; over = false; stuck = 0; mode = false; off = 0; qa = 0; combo = 0; best_combo = 0; idle = 0; paused = false
	for i in 5: peds[i].open = i < 4; peds[i].b = null
	queue = L.queue.duplicate(); ring = []; ring.resize(Logic.RING); ring.fill(-1)
	for i in mini(L.max, queue.size()): ring[int(i * float(Logic.RING) / L.max)] = queue.pop_front()
	for p in L.stones:
		grid[p.y * 8 + p.x] = 1; var m := MeshInstance3D.new(); m.mesh = stone_mesh; m.material_override = stone_m; m.position = cell(p); level_root.add_child(m)
	for p in L.crystals: grid[p.y * 8 + p.x] = 2; add_crystal(p)
	var none := Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO); var nk := {4: 0, 6: 0, 8: 0}; intro = 1.4
	for i in 64: amm.set_instance_transform(i, none); for c in bmm: bmm[c].set_instance_transform(i, none)
	for i in L.order.size():
		var o = L.order[i]; var b: Dictionary = o.duplicate(); b.i = i; b.st = "board"; b.got = 0; b.lit = 0; b.fill = 1.0; b.t = 0.0; b.wob = 0.0; b.sq = 0.0; b.hot = 0.0; b.path = null; grid[b.p.y * 8 + b.p.x] = 10 + i
		var nd := Node3D.new(); nd.position = cell(b.p); level_root.add_child(nd); b.node = nd; var mi := Node3D.new(); nd.add_child(mi); b.mesh = mi; b.k = nk[b.cap]; nk[b.cap] += 1; b.dirty = true
		b.at = Transform3D(Basis(Vector3.RIGHT, -0.75) * Basis(Vector3.BACK, -PI / 2 * b.d), Vector3(0, 0.42 if b.cap > 4 else 0.37, 0.36 if b.cap != 6 else 0.33))
		var lb := Label3D.new(); lb.font = font; lb.font_size = 60; lb.pixel_size = 0.0062; lb.outline_size = 22; lb.outline_modulate = Color(0.05, 0.2, 0.4); lb.rotation.x = -0.9; lb.position = Vector3(0.26, 0.6, 0.2); lb.no_depth_test = true; lb.visible = false; nd.add_child(lb); b.label = lb
		mi.scale = Vector3.ONE * 0.01; create_tween().tween_property(mi, "scale", Vector3.ONE, 0.45).set_delay(0.012 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); bots.append(b); paint(b)
	for c in bmm: bmm[c].visible_instance_count = nk[c]
	amm.visible_instance_count = bots.size()
	reveal(true); hud()
	var tip := ""
	match n:
		1: tip = "Tippe eine Flasche an, deren Pfeil freie Bahn hat. Auf dem Sockel sammelt sie Geister ihrer Farbe."
		2: tip = "Neu: Kristalle. Sie zerspringen, wenn direkt daneben eine Flasche losfährt."
		3: tip = "Neu: Eisflaschen. Die Zahl zeigt, wie viele Flaschen vorher losfahren müssen."
		5: tip = "Neu: Nebelflaschen. Ihr Element siehst du erst, wenn ihr Weg frei ist."
	if Logic.master(n): tip = "Meisterprüfung! Besonders knifflig, dafür gibt es doppeltes Gold."
	if tip: say({t = "tip", v = tip})
func cell(p: Vector2i) -> Vector3: return Vector3(p.x - 3.5, 0, p.y + 0.5)
func add_crystal(p: Vector2i) -> void:
	var m := MeshInstance3D.new(); m.mesh = crystal_mesh; m.material_override = crystal_m; m.position = cell(p); m.rotation.y = p.x * 1.3 + p.y; level_root.add_child(m); crystals[p] = m
func paint(b: Dictionary) -> void:
	var fr: int = maxi(0, b.ice - gone) if b.st == "board" or b.st == "bump" else 0
	bmm[b.cap].set_instance_custom_data(b.k, Color(b.el, b.fill * 0.92, 2 if fr else 1 if b.mist else 0, b.hot))
	b.label.visible = fr > 0
	if fr: b.label.text = str(fr)
	amm.set_instance_color(b.i, Color(0.72, 0.8, 1) if b.mist or fr else Color.WHITE); b.dirty = true
func reveal(quiet := false) -> void:
	for b in bots:
		if b.st != "board" and b.st != "bump": continue
		if b.mist and Logic.scan(grid, b.p, b.d).hit < 0:
			b.mist = false; if not quiet: burst(cell(b.p) + Vector3(0, 0.5, 0), COL[b.el], 14, 2.0)
		if b.ice > 0 and b.ice == gone and not quiet: burst(cell(b.p) + Vector3(0, 0.4, 0), Color("bff0ff"), 16, 2.4); snd("ice"); b.wob = 0.4
		paint(b)
func hud() -> void:
	var left := bots.filter(func(b): return b.st == "board" or b.st == "bump").size()
	say({t = "hud", master = Logic.master(lv), lv = lv, left = left, total = bots.size(), mode = mode, undo = hist.size() > 0, extra = not peds[4].open, over = over})

func free_ped():
	for p in peds: if p.open and p.b == null: return p
	return null
func snapshot() -> void:
	hist.append({bots = bots.map(func(b): return [b.st if b.st == "board" or b.st == "bump" else "gone" if b.st == "gone" or b.st == "up" else "park", b.got, b.mist, b.get("pi", 0)]), ring = ring.duplicate(), queue = queue.duplicate(), grid = grid.duplicate(), gone = gone, open = peds[4].open, off = off}); if hist.size() > 12: hist.pop_front()
func undo() -> void:
	if hist.is_empty(): return
	var h = hist.pop_back(); ring = h.ring; queue = h.queue; grid = h.grid; gone = h.gone; shots = []; off = h.off; over = false; stuck = 0; mode = false; combo = 0
	for i in 5: peds[i].b = null
	for i in bots.size():
		var b = bots[i]; var s = h.bots[i]; b.st = "board" if s[0] == "bump" else s[0]; b.got = s[1]; b.lit = s[1]; b.mist = s[2]; b.hot = 0; b.node.visible = b.st != "gone"; b.t = 0; b.mesh.scale = Vector3.ONE; b.mesh.rotation = Vector3.ZERO; b.mesh.position = Vector3.ZERO; b.node.rotation = Vector3.ZERO; intro = 0.6
		if b.st == "board": create_tween().tween_property(b.node, "position", cell(b.p), 0.3).set_trans(Tween.TRANS_QUAD); b.fill = 1.0
		if b.st == "park": b.ped = peds[s[3]]; b.ped.b = b; b.node.position = b.ped.pos; b.fill = float(b.lit) / b.cap; b.st = "full" if b.lit >= b.cap else "park"; b.since = i if not b.has("since") else b.since
		b.node.scale = Vector3.ONE * (1.0 if b.st == "board" else 1.3); paint(b)
	for y in 8: for x in 8:
		var p := Vector2i(x, y); if grid[y * 8 + x] == 2 and not crystals.has(p): add_crystal(p)
	blur = 1.0; post_m.set_shader_parameter("tint", Color(0.7, 0.85, 1.3)); snd("undo"); hud()
func extra() -> void:
	if peds[4].open: return
	peds[4].open = true; over = false; stuck = 0; burst(peds[4].pos + Vector3(0, 0.3, 0), Color("ffd070"), 24, 3.0); snd("open"); hud()

func tap(b: Dictionary) -> void:
	idle = 0; cat.look = b.node.global_position
	if not mode and b.ice > gone: b.wob = 0.35; snd("no"); say({t = "say", v = "Noch gefroren: erst %d weitere Flaschen losschicken." % (b.ice - gone)}); return
	var s := Logic.scan(grid, b.p, b.d); var ped = free_ped()
	if not mode and s.hit >= 0:
		b.st = "bump"; b.t = 0.0; b.go = s.dist + 0.22; b.hit = s.hit; snd("slide"); return
	if ped == null: b.wob = 0.35; snd("no"); say({t = "say", v = "Alle Sockel sind besetzt."}); return
	snapshot(); ped.b = b; b.ped = ped; b.pi = ped.i; b.mist = false; b.since = Time.get_ticks_msec(); grid[b.p.y * 8 + b.p.x] = 0; gone += 1
	for c in Logic.clear_near(grid, b.p):
		if crystals.has(c): crystals[c].queue_free(); crystals.erase(c); burst(cell(c) + Vector3(0, 0.35, 0), Color("7fe9ff"), 26, 3.6); snd("crystal"); shake = maxf(shake, 0.5)
	var v: Vector2i = Logic.DIR[b.d]; var d3 := Vector3(v.x, 0, v.y); var a: Vector3 = b.node.position; var o: Vector3 = a + d3 * float(s.dist if not mode else 0); var e: Vector3 = ped.pos; var pts := []
	if mode: mode = false; say({t = "used", v = "wand"}); burst(a + Vector3(0, 0.5, 0), Color("ffe27a"), 26, 3.0); pts = [a, a + Vector3(0, 1.6, 0), a.lerp(e, 0.5) + Vector3(0, 2.6, 0), e + Vector3(0, 0.9, 0), e]; b.slide = 0.0
	else: pts = [o, o + d3 * 0.7 + Vector3(0, 0.6, 0), o.lerp(e, 0.55) + Vector3(0, 2.2, 0), e + Vector3(0, 0.9, 0.1), e]; b.slide = float(s.dist)
	b.from = a; b.dv = d3; b.path = Geo.catmull(pts, 14); b.st = "slide" if b.slide > 0 else "fly"; b.t = 0.0; b.fill = 1.0; snd("go", b.el); paint(b); reveal(); hud()

func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.pressed and ev.button_index == 1) or over or paused: return
	if not peds[4].open and cam.unproject_position(peds[4].pos).distance_to(ev.position) < px_cell() * 0.75: say({t = "wantextra"}); return
	var best = null; var bd := px_cell() * 0.72
	for b in bots:
		if b.st != "board": continue
		var d := cam.unproject_position(b.node.position + Vector3(0, 0.3, 0.05)).distance_to(ev.position); if d < bd: bd = d; best = b
	if best: tap(best)
func px_cell() -> float: return cam.unproject_position(Vector3(0.5, 0, 4)).distance_to(cam.unproject_position(Vector3(-0.5, 0, 4)))

# ---------- Ablauf ----------
func step(dt: float) -> void:
	idle += dt; combo_t -= dt; var before := off; off += dt * sp * 11.0; var filled := 0
	for r in ring: if r >= 0: filled += 1
	for i in Logic.RING:
		var p := fposmod(i * sp + before, per); var q := p + off - before
		if q >= per and ring[i] < 0 and queue.size() and filled < L.max: ring[i] = queue.pop_front(); filled += 1; qa = 1.0
		if ring[i] < 0: continue
		var w := at(q); if w.z < LC.z + 0.6: continue
		var bp = null
		for pd in peds:
			var b = pd.b
			if b != null and b.st == "park" and b.got < b.cap and b.el == ring[i] and (bp == null or b.since < bp.b.since): bp = pd
		if bp != null and absf(w.x - bp.pos.x) < 0.42: bp.b.got += 1; shots.append({a = w, b = bp.b, el = ring[i], t = 0.0, r = randf_range(-0.4, 0.4)}); ring[i] = -1; filled -= 1
	qa = maxf(0, qa - dt * 9)
	for s in shots:
		s.t += dt / 0.25
		if s.t >= 1: s.b.lit += 1; s.b.sq = 1.0; snd("pop", s.b.lit); if s.b.lit >= s.b.cap: s.b.st = "full"; s.b.t = 0.0
	shots = shots.filter(func(s): return s.t < 1)
	for b in bots: move(b, dt)
	if over or L.is_empty(): return
	if bots.all(func(b): return b.st == "gone"):
		over = true; blur = 0.8; post_m.set_shader_parameter("tint", Color(1.3, 1.1, 0.7)); cat.joy = 3.0; snd("win")
		for i in 6: get_tree().create_timer(i * 0.16).timeout.connect(func(): burst(Vector3(randf_range(-3, 3), 1.5, randf_range(-1, 6)), COL[i], 34, 5.0))
		say({t = "win", master = Logic.master(lv), lv = lv, n = bots.size(), combo = best_combo}); hud(); return
	var op := peds.filter(func(p): return p.open)
	if op.all(func(p): return p.b != null and p.b.st == "park" and p.b.got < p.b.cap and not ring.has(p.b.el)) and shots.is_empty() and (queue.is_empty() or filled >= L.max): stuck += dt
	else: stuck = 0
	if stuck > 0.6: over = true; shake = 1.0; snd("lose"); say({t = "stuck"}); hud()

func move(b: Dictionary, dt: float) -> void:
	if b.st == "gone": return
	var nd: Node3D = b.node; b.t += dt; b.wob = maxf(0, b.wob - dt); b.sq = maxf(0, b.sq - dt * 5)
	match b.st:
		"bump":
			var k: float = b.t / 0.24; var v: Vector2i = Logic.DIR[b.d]; var f := sin(minf(k, 1) * PI); nd.position = cell(b.p) + Vector3(v.x, 0, v.y) * f * minf(b.go, 2.2); b.mesh.rotation = Vector3(v.y, 0, -v.x) * f * 0.22
			if k >= 0.5 and b.hit >= 0:
				snd("clink"); shake = maxf(shake, 0.35); var h: int = grid[b.hit] - 10; if h >= 0: bots[h].wob = 0.4
				b.hit = -1
			if k >= 1: b.st = "board"; nd.position = cell(b.p); b.mesh.rotation = Vector3.ZERO
		"slide":
			var T: float = 0.12 + b.slide * 0.045; var k: float = minf(b.t / T, 1); nd.position = b.from + b.dv * b.slide * k * k; b.mesh.rotation = Vector3(b.dv.z, 0, -b.dv.x) * 0.25 * sin(k * PI); if k >= 1: b.st = "fly"; b.t = 0.0
		"fly":
			var k: float = minf(b.t / 0.44, 1); var e := k * k * (3 - 2 * k); var f: float = e * (b.path.size() - 1); var i := mini(int(f), b.path.size() - 2); nd.position = (b.path[i] as Vector3).lerp(b.path[i + 1], f - i); nd.scale = Vector3.ONE * lerpf(1.0, 1.3, e); b.mesh.rotation.y = e * TAU; b.fill = 1.0 - smoothstep(0.35, 0.95, k); paint(b)
			if k >= 1: b.st = "park"; b.sq = 1.4; b.mesh.rotation = Vector3.ZERO; b.fill = 0.0; snd("land"); burst(nd.position + Vector3(0, 0.05, 0), Color("ffcf8a"), 8, 1.5); paint(b)
		"park", "full":
			b.fill = lerpf(b.fill, float(b.lit) / b.cap, minf(1, dt * 12)); b.hot = 1.0 if b.st == "full" else 0.0; paint(b)
			if b.st == "full" and b.t > 0.2:
				combo = combo + 1 if combo_t > 0 else 1; combo_t = 3.2; best_combo = maxi(best_combo, combo); b.st = "up"; b.t = 0.0; b.ped.b = null; b.from = nd.position; punch = 1.0; burst(nd.position + Vector3(0, 0.5, 0), COL[b.el], 30, 3.6); snd("full", combo); cat.look = nd.position + Vector3(0, 3, 0)
				if combo > 1: say({t = "combo", v = combo}); 
				if combo > 2: cat.joy = 1.0
		"up":
			var k: float = b.t / 0.65; var e: Vector3 = Vector3(signf(b.from.x + 0.01) * 5.2, 3.4, -7.4); nd.position = b.from.bezier_interpolate(b.from + Vector3(0, 3.5, 1), e + Vector3(0, 3, 3), e, minf(k * k, 1)); nd.rotation.y = k * 9; nd.scale = Vector3.ONE * (1.3 + 0.3 * sin(minf(k, 1) * PI) - 0.4 * k); if k >= 1: b.st = "gone"; b.dirty = true; nd.visible = false; nd.rotation = Vector3.ZERO; burst(e, COL[b.el], 10, 1.6); hud()
	if b.st == "board" or b.st == "park": b.mesh.rotation.z = sin(b.wob * 45) * b.wob * 0.45
	if b.sq > 0: var q := sin(b.sq * PI) * 0.13; b.mesh.scale = Vector3(1 + q, 1 - q, 1 + q)

func _process(dt: float) -> void:
	sdt = lerpf(sdt, minf(dt, 0.05), 0.25); dt = sdt; time += dt; intro = maxf(0, intro - dt)
	if warm < 12:
		warm += 1; blur = 0.3
		if warm == 2: for i in 2: burst(Vector3(0, 1, i), COL[i], 6, 1.0)
		if warm == 12: blur = 0; say({t = "ready"})
	if L.is_empty(): return
	if not paused: step(dt)
	draw()
	# Kamera: sanftes Atmen, Rütteln, dynamisches Sichtfeld
	shake = maxf(0, shake - dt * 2.4); punch = maxf(0, punch - dt * 3); var j := shake * shake * 0.12; cam.transform = cam_base; cam.position += cam_base.basis * Vector3(sin(time * 0.4) * 0.07 + randf_range(-j, j), sin(time * 0.31) * 0.05 + randf_range(-j, j), 0); cam.fov = cam_fov - sin(punch * PI) * 0.5
	blur = maxf(0, blur - dt * 1.7); post.visible = blur > 0.01; post_m.set_shader_parameter("blur", blur); brew.set_shader_parameter("heat", punch)
	lamp.light_energy = 3.0 + sin(time * 11) * 0.25 + sin(time * 17.3) * 0.2
	for f in get_tree().get_nodes_in_group("fl"): var o: float = f.get_meta("f"); f.scale = Vector3(1, 1 + sin(time * 12 + o * 5) * 0.16, 1); f.rotation.z = sin(time * 5 + o * 3) * 0.12
	# Bildrate halten: erst Auflösung in kleinen Schritten senken, dann auf „Schnell“
	ft += get_process_delta_time(); fc += 1
	if ft > 1.6:
		slow = slow + 1 if fc / ft < 50 else 0; ft = 0; fc = 0
		if auto_q and slow >= 2 and time > 4:
			slow = 0
			if sun.shadow_enabled: sh_ok = false; sun.shadow_enabled = false
			elif res > 900: res *= 0.86; scale_res()
			elif hi: quality(false)

const FC := 0.7518
const FS := 0.6594
func ghost(n: Array, e: int, p: Vector3, s: float) -> void:
	if n[e] >= 90: return
	var o: int = n[e] * 12; var f: PackedFloat32Array = bufs[e]; n[e] += 1
	f[o] = s; f[o + 3] = p.x; f[o + 5] = FC * s; f[o + 6] = FS * s; f[o + 7] = p.y; f[o + 9] = -FS * s; f[o + 10] = FC * s; f[o + 11] = p.z; bufs[e] = f
func draw() -> void:
	var n := [0, 0, 0, 0, 0, 0]
	for i in ring.size(): if ring[i] >= 0: ghost(n, ring[i], at(i * sp + off) + Vector3(0, 0.12 + absf(sin(time * 6 + i)) * 0.05, 0), 0.52)
	var vis := int(qlen / sp)
	for j in mini(vis, queue.size()):
		var d := (j + qa) * sp + 0.05; if d < qlen: ghost(n, queue[j], qpath.sample_baked(d), 0.42 * minf(1, (qlen - d) * 3))
	for s in shots:
		var e: Vector3 = s.b.node.position + Vector3(0, 0.8, 0); var k: float = s.t; ghost(n, s.el, (s.a as Vector3).bezier_interpolate(s.a + Vector3(s.r, 1.1, 0.2), e + Vector3(0, 0.8, 0), e, k), 0.54 * (1 - k * 0.55))
	for e in 6: mm[e].buffer = bufs[e]; mm[e].visible_instance_count = n[e]
	var m := 0; var hint = null
	for b in bots:
		if b.dirty or intro > 0 or b.st != "board" or b.wob > 0 or b.sq > 0:
			if b.st == "gone" and not b.dirty: continue
			var tr: Transform3D = b.node.transform; var still: bool = b.st == "board" or b.st == "bump"
			bmm[b.cap].set_instance_transform(b.k, tr * b.mesh.transform if b.st != "gone" else Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)); amm.set_instance_transform(b.i, tr * b.at if still else Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)); b.dirty = false
		if b.st == "gone" or b.st == "up": continue
		var p: Vector3 = b.node.position; var g := 0.012 if b.st != "park" and b.st != "full" else p.y + 0.012; var s := clampf(1.0 - (p.y - g) * 0.3, 0.2, 1); blob.multimesh.set_instance_transform(m, Transform3D(Basis().scaled(Vector3.ONE * s * (0.85 + b.cap * 0.03)), Vector3(p.x, g, p.z + 0.04))); m += 1
		if lv < 2 and idle > 2.2 and b.st == "board" and ring.has(b.el) and hint == null and Logic.scan(grid, b.p, b.d).hit < 0: hint = b
	blob.multimesh.visible_instance_count = m; hint_ring.visible = hint != null and not over and free_ped() != null
	if hint_ring.visible: hint_ring.position = cell(hint.p); hint_ring.scale = Vector3.ONE * (1 + 0.08 * sin(time * 6))
	count.text = str(queue.size())
	for p in peds:
		var b = p.b; var on: bool = b != null and (b.st == "park" or b.st == "full"); p.label.text = "+" if not p.open else "%d/%d" % [b.lit, b.cap] if on else ""; p.label.modulate = Color.WHITE if p.open else Color(1, 0.85, 0.5); p.ring.albedo_color = COL[b.el] * 1.3 if b != null else Color(0.45, 0.35, 0.7) if p.open else Color(0.2, 0.15, 0.3)
