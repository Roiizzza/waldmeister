class_name Jaeger
extends Node3D
## Verfolger der Jagd: Lawine, Lavawelle oder Drache. Blick und Bewegung nach -z.

var art := ""; var drache: Node3D; var walze: MeshInstance3D; var staub: CPUParticles3D; var feuer: CPUParticles3D
var _wal_mat: ShaderMaterial; var _fluegel := []; var _spitzen := []; var _kiefer: Node3D; var _hals: Node3D; var _schwanz := []; var _t := 0.0; var speien := 0.0

func baue(objekt: ShaderMaterial, karte: Texture2D, puff: Texture2D) -> void:
	# Rollende Wand
	var profil := [Vector2(-3, -8), Vector2(-8, 0), Vector2(-11, 9), Vector2(-9, 18), Vector2(-4, 25), Vector2(4, 29), Vector2(14, 28), Vector2(34, 22)]
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array(); var nx := 44; var ny := 28
	for i in nx + 1:
		for j in ny + 1:
			var u := i / float(nx); var t := j / float(ny) * (profil.size() - 1); var k := mini(int(t), profil.size() - 2); var p: Vector2 = profil[k].lerp(profil[k + 1], t - k)
			var x := (u - 0.5) * 2.0; v.append(Vector3(x * 62.0, p.y, p.x + 9.0 * x * x)); uv.append(Vector2(u, j / float(ny)))
			if i < nx and j < ny: var q := i * (ny + 1) + j; ix.append_array([q, q + 1, q + ny + 1, q + 1, q + ny + 2, q + ny + 1])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = ix; var st := SurfaceTool.new(); st.create_from_arrays(a); st.generate_normals()
	_wal_mat = ShaderMaterial.new(); _wal_mat.shader = load("res://shaders/walze.gdshader"); _wal_mat.set_shader_parameter("karte", karte)
	walze = Formen.instanz(self, st.commit(), _wal_mat); walze.extra_cull_margin = 14.0; walze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	staub = CPUParticles3D.new(); staub.amount = 44; staub.lifetime = 1.5; staub.preprocess = 1.5; staub.local_coords = true; staub.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; staub.emission_box_extents = Vector3(34, 12, 3); staub.position = Vector3(0, 12, -9); staub.direction = Vector3(0, 0.6, -1); staub.spread = 40.0; staub.initial_velocity_min = 4.0; staub.initial_velocity_max = 13.0; staub.gravity = Vector3(0, -3, 0); staub.scale_amount_min = 0.5; staub.scale_amount_max = 1.5; staub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	staub.mesh = _puff(puff, 9.0); add_child(staub); _baue_drache(objekt, puff)

func _puff(t: Texture2D, gr: float) -> QuadMesh:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_texture = t; m.vertex_color_use_as_albedo = true
	var q := QuadMesh.new(); q.size = Vector2.ONE * gr; q.material = m; return q

func _baue_drache(objekt: ShaderMaterial, puff: Texture2D) -> void:
	drache = Node3D.new(); add_child(drache)
	var haut: ShaderMaterial = objekt.duplicate(); haut.set_shader_parameter("vertexfarbe", 1.0); haut.set_shader_parameter("abrieb", 0.25); haut.set_shader_parameter("rau", 0.45); haut.set_shader_parameter("relief", 0.9); haut.set_shader_parameter("leuchten", 0.16)
	var dunkel := Color(0.36, 0.13, 0.13); var bauch := Color(0.80, 0.36, 0.14); var horn := Color(0.80, 0.72, 0.58); var id := Transform3D.IDENTITY
	var t := [[Formen.ring([Vector3(0, 0, -3.6), Vector3(0, 0.1, -2.4), Vector3(0, 0, -0.4), Vector3(0, -0.1, 1.8), Vector3(0, 0, 3.8)], [0.75, 1.25, 1.55, 1.15, 0.65], 16), id, dunkel], [Formen.ring([Vector3(0, -0.35, -3.2), Vector3(0, -0.45, -2.2), Vector3(0, -0.55, -0.4), Vector3(0, -0.5, 1.6), Vector3(0, -0.25, 3.4)], [0.55, 1.0, 1.25, 0.9, 0.45], 14), id, bauch]]
	for i in 9: var z := -3.0 + i * 0.85; t.append([Formen.ring([Vector3(0, 1.1 - 0.05 * absf(i - 3.0), z), Vector3(0, 2.0 - 0.10 * absf(i - 3.0), z + 0.45)], [0.24, 0.02], 5), id, horn])
	for x in [-1.0, 1.0]:   # Beine angelegt
		t.append([Formen.ring([Vector3(x * 0.9, -0.6, 1.4), Vector3(x * 1.3, -1.3, 2.2), Vector3(x * 1.0, -1.5, 3.4)], [0.55, 0.38, 0.18], 9), id, dunkel])
		for k in 3: t.append([Formen.ring([Vector3(x * 1.0 + (k - 1) * 0.16, -1.5, 3.35), Vector3(x * 1.0 + (k - 1) * 0.26, -1.75, 3.85)], [0.09, 0.01], 5), id, horn])
	Formen.instanz(drache, Formen.mische(t), haut)
	# Hals und Kopf
	_hals = Node3D.new(); _hals.position = Vector3(0, 0.2, -3.2); drache.add_child(_hals)
	var h := [[Formen.ring([Vector3(0, -0.1, 0.4), Vector3(0, 0.5, -1.2), Vector3(0, 1.2, -2.8), Vector3(0, 1.45, -4.2)], [0.95, 0.72, 0.56, 0.52], 14), id, dunkel], [Formen.ring([Vector3(0, 1.5, -3.9), Vector3(0, 1.6, -4.7), Vector3(0, 1.5, -5.7), Vector3(0, 1.42, -6.7), Vector3(0, 1.38, -7.1)], [0.58, 0.78, 0.56, 0.38, 0.16], 14), Transform3D(Basis.from_scale(Vector3(1, 0.8, 1)), Vector3(0, 0.32, 0)), dunkel]]
	for i in 5: h.append([Formen.ring([Vector3(0, 0.55 + i * 0.24, -0.6 - i * 0.75), Vector3(0, 1.25 + i * 0.26, -0.3 - i * 0.75)], [0.17, 0.02], 5), id, horn])
	for x in [-1.0, 1.0]:
		h.append([Formen.ring([Vector3(x * 0.42, 1.95, -4.5), Vector3(x * 0.75, 2.5, -3.9), Vector3(x * 0.85, 2.7, -2.9), Vector3(x * 0.70, 3.05, -2.1)], [0.22, 0.17, 0.10, 0.01], 8), id, horn]); h.append([Formen.ring([Vector3(x * 0.55, 1.5, -4.5), Vector3(x * 1.05, 1.45, -3.9)], [0.16, 0.01], 6), id, horn])
		for i in 5: h.append([Formen.ring([Vector3(x * (0.42 - i * 0.05), 1.32, -5.4 - i * 0.36), Vector3(x * (0.42 - i * 0.05), 1.02, -5.45 - i * 0.36)], [0.075, 0.005], 5), id, Color(0.95, 0.92, 0.82)])
		var au: ShaderMaterial = objekt.duplicate(); au.set_shader_parameter("farbe", Color(1.0, 0.55, 0.05)); au.set_shader_parameter("leuchten", 4.0); var ku := SphereMesh.new(); ku.radius = 0.17; ku.height = 0.34; ku.radial_segments = 12; ku.rings = 6; Formen.instanz(_hals, ku, au, Vector3(x * 0.52, 1.82, -5.15))
	Formen.instanz(_hals, Formen.mische(h), haut)
	_kiefer = Node3D.new(); _kiefer.position = Vector3(0, 1.25, -4.5); _hals.add_child(_kiefer); var u := [[Formen.ring([Vector3(0, 0, 0.1), Vector3(0, -0.05, -0.9), Vector3(0, 0, -1.9), Vector3(0, 0.05, -2.3)], [0.42, 0.42, 0.27, 0.06], 12), Transform3D(Basis.from_scale(Vector3(1, 0.55, 1)), Vector3.ZERO), bauch]]
	for x in [-1.0, 1.0]: for i in 4: u.append([Formen.ring([Vector3(x * (0.33 - i * 0.05), 0.1, -0.9 - i * 0.36), Vector3(x * (0.33 - i * 0.05), 0.38, -0.92 - i * 0.36)], [0.065, 0.005], 5), id, Color(0.95, 0.92, 0.82)])
	Formen.instanz(_kiefer, Formen.mische(u), haut)
	feuer = CPUParticles3D.new(); feuer.position = Vector3(0, 0.15, -2.4); feuer.amount = 46; feuer.lifetime = 0.8; feuer.emitting = false; feuer.local_coords = true; feuer.direction = Vector3(0, -0.05, -1); feuer.spread = 9.0; feuer.initial_velocity_min = 16.0; feuer.initial_velocity_max = 26.0; feuer.gravity = Vector3(0, 3, 0); feuer.color = Color(2.6, 0.95, 0.15, 0.9); feuer.scale_amount_min = 0.5; feuer.scale_amount_max = 1.6; feuer.mesh = _puff(puff, 2.0); feuer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _kiefer.add_child(feuer)
	# Schwanz in Gliedern
	var vor: Node3D = drache; var ort := Vector3(0, 0, 3.7)
	for i in 5:
		var g := Node3D.new(); g.position = ort; vor.add_child(g); var r0 := 0.62 - i * 0.11; var sw := [[Formen.ring([Vector3(0, 0, -0.1), Vector3(0, 0, 1.6)], [r0, r0 - 0.11], 10), id, dunkel], [Formen.ring([Vector3(0, r0 * 0.8, 0.7), Vector3(0, r0 * 0.8 + 0.45, 1.1)], [0.13, 0.01], 5), id, horn]]
		if i == 4: sw.append([Formen.ring([Vector3(0, 0, 1.4), Vector3(0, 0, 2.0), Vector3(0, 0, 3.0)], [0.12, 0.62, 0.02], 4), Transform3D(Basis.from_scale(Vector3(1, 0.15, 1)), Vector3.ZERO), bauch])
		Formen.instanz(g, Formen.mische(sw), haut); _schwanz.append(g); vor = g; ort = Vector3(0, 0, 1.5)
	# Flügel: Oberarm mit Haut, daran die Spitze
	var hm: ShaderMaterial = objekt.duplicate(); hm.set_shader_parameter("farbe", Color(0.55, 0.13, 0.07)); hm.set_shader_parameter("abrieb", 0.1); hm.set_shader_parameter("rau", 0.7); hm.set_shader_parameter("relief", 0.5); hm.set_shader_parameter("leuchten", 0.30)
	for x in [-1.0, 1.0]:
		var w := Node3D.new(); w.position = Vector3(x * 1.0, 0.7, -1.6); drache.add_child(w); _fluegel.append(w); var sp := Node3D.new(); sp.position = Vector3(x * 5.2, 0, -0.9); w.add_child(sp); _spitzen.append(sp)
		Formen.instanz(w, Formen.mische([[Formen.ring([Vector3(0, 0, 0), Vector3(x * 2.6, 0.25, -1.0), Vector3(x * 5.2, 0, -0.9)], [0.42, 0.28, 0.24], 9), id, dunkel]]), haut); Formen.instanz(w, _haut([Vector3(0, 0, 0.1), Vector3(x * 2.6, 0.2, -0.9), Vector3(x * 5.2, 0, -0.8), Vector3(x * 5.0, -0.1, 3.0), Vector3(x * 2.7, -0.15, 2.4), Vector3(x * 0.2, -0.1, 3.2)], x), hm)
		var f := [[Formen.ring([Vector3(0, 0, 0), Vector3(x * 3.2, 0, 0.3), Vector3(x * 6.8, 0, 2.4)], [0.24, 0.15, 0.03], 8), id, dunkel], [Formen.ring([Vector3(0, 0, 0), Vector3(x * 3.0, 0, 2.2), Vector3(x * 4.2, 0, 4.6)], [0.16, 0.10, 0.02], 6), id, dunkel], [Formen.ring([Vector3(0, 0, 0), Vector3(x * 0.6, 0, 2.4), Vector3(x * 0.4, 0, 4.7)], [0.16, 0.10, 0.02], 6), id, dunkel], [Formen.ring([Vector3(0, 0.1, 0), Vector3(x * 0.2, 0.3, -0.9)], [0.13, 0.01], 6), id, horn]]
		Formen.instanz(sp, Formen.mische(f), haut); Formen.instanz(sp, _haut([Vector3.ZERO, Vector3(x * 3.2, 0, 0.35), Vector3(x * 6.8, 0, 2.4), Vector3(x * 5.0, -0.08, 3.0), Vector3(x * 4.2, 0, 4.6), Vector3(x * 2.2, -0.08, 3.5), Vector3(x * 0.4, 0, 4.7), Vector3(-x * 0.2, -0.08, 3.8)], x), hm)

func _haut(p: Array, x: float) -> ArrayMesh:   # Fächer, von beiden Seiten sichtbar
	var v := PackedVector3Array(); var n := PackedVector3Array(); var ix := PackedInt32Array()
	for se in 2:
		for q in p: v.append(q + Vector3(0, 0.015 if se == 0 else -0.015, 0)); n.append(Vector3.UP if se == 0 else Vector3.DOWN)
	for i in range(1, p.size() - 1):
		for se in 2: var o := se * p.size(); ix.append_array([o, o + i, o + i + 1] if (se == 0) == (x > 0) else [o, o + i + 1, o + i])
	return Formen.netz(v, n, ix)

func setze_art(a: String) -> void:
	art = a; walze.visible = a != "drache"; staub.visible = walze.visible; staub.emitting = walze.visible; drache.visible = a == "drache"; _wal_mat.set_shader_parameter("lava", 1.0 if a == "lava" else 0.0)
	staub.color = Color(1.0, 1.0, 1.0, 0.75) if a == "lawine" else Color(1.5, 0.45, 0.10, 0.6)

func bewege(dt: float) -> void:
	_t += dt; speien = maxf(0.0, speien - dt)
	if art != "drache": return
	var f := sin(_t * 5.2)
	for i in 2: var x := -1.0 if i == 0 else 1.0; _fluegel[i].rotation = Vector3(0.12 * cos(_t * 5.2), 0, x * (0.12 + 0.55 * f)); _spitzen[i].rotation = Vector3(0, 0, x * (-0.10 + 0.50 * sin(_t * 5.2 - 0.9)))
	drache.position.y = -0.5 * sin(_t * 5.2 - 0.5); drache.rotation = Vector3(0.04 * sin(_t * 1.3), 0.06 * sin(_t * 0.9), 0.12 * sin(_t * 0.8))
	_hals.rotation = Vector3(0.10 * sin(_t * 1.9) - 0.06, 0.16 * sin(_t * 1.1), 0); _kiefer.rotation.x = lerpf(_kiefer.rotation.x, -0.55 if speien > 0 else -0.12 - 0.06 * sin(_t * 2.3), 1.0 - exp(-dt * 10.0)); feuer.emitting = speien > 0.15
	for i in _schwanz.size(): _schwanz[i].rotation = Vector3(0.10 * sin(_t * 2.6 - i * 0.7), 0.16 * sin(_t * 1.7 - i * 0.8), 0)
