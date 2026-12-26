class_name Flieger
extends Node3D
## Wingsuit-Pilot, liegt bäuchlings in Flugrichtung -z. Dazu Rauchspuren und Notschirm.

var schub := 0.0
var _mat_basis: ShaderMaterial
var _koerper: Node3D
var _anzug: MeshInstance3D
var _flammen: Array[MeshInstance3D] = []
var _funken: CPUParticles3D
var _schirm: Node3D; var _schirm_mat: ShaderMaterial
var rauch := 0                ## 0 Rot (vom Licht getönt), 1 Eisblau, 2 Giftgrün, 3 Feuer, 4 Sternenstaub, 5 Regenbogen
var _staub: CPUParticles3D
var _spur: MeshInstance3D
var _spur_netz := ImmediateMesh.new()
var _punkte := []            # [links, rechts, Alter]
var spur_mat: StandardMaterial3D
var _t := 0.0
var _stoff: ShaderMaterial; var _akzent: ShaderMaterial
var _kopf: Node3D; var _licht: MeshInstance3D
var _glieder := []            # [Knoten, Ruhelage] für Hände und Füße
var _fuesse: Array[Node3D] = []
var _kurve := 0.0; var _zug := 0.0; var _tritt := 0.0

func _m(farbe: Color, abrieb := 0.08, rau := 0.5, metall := 0.0, relief := 0.12, muster := 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = _mat_basis.duplicate()
	m.set_shader_parameter("farbe", farbe); m.set_shader_parameter("abrieb", abrieb); m.set_shader_parameter("rau", rau)
	m.set_shader_parameter("metall", metall); m.set_shader_parameter("relief", relief); m.set_shader_parameter("muster", muster)
	return m

func _kapsel(p: Node, a: Vector3, b: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var c := CapsuleMesh.new(); c.radius = r; c.height = a.distance_to(b) + 2.0 * r; c.radial_segments = 14; c.rings = 5
	var i := Formen.instanz(p, c, mat); var y := (b - a).normalized(); var x := y.cross(Vector3(0.13, 1, 0.2)).normalized()
	i.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5); return i

const SPANNE := 1.04
func _vorn(x: float) -> float: return -0.60 + 0.46 * pow(x / SPANNE, 1.45)
func _hinten(x: float) -> float:   # Beinflügel mit Einschnitt, dann Bogen von der Wade zum Handgelenk
	if x < 0.40: return 0.90 + 0.15 * pow(x / 0.40, 1.6)
	var t := (x - 0.40) / (SPANNE - 0.40); return lerpf(1.05, 0.0, pow(t, 0.70)) - 0.10 * sin(PI * t)

func _beule(d: float, b: float) -> float: return exp(-d * d / (b * b))
## Höhe des Körpers über der Stofffläche: Rumpf, Arme und Beine
func _relief(ax: float, z: float) -> float:
	var schulter := smoothstep(-0.61, -0.47, z); var taille := lerpf(0.215, 0.150, smoothstep(-0.42, 0.02, z)); taille = lerpf(taille, 0.185, smoothstep(0.02, 0.22, z))
	var h := 0.150 * _beule(ax, taille) * schulter * (1.0 - smoothstep(0.20, 0.46, z))
	h += 0.030 * _beule(ax - 0.085, 0.085) * _beule(z - 0.20, 0.12)                       # Gesäß
	var t := clampf((z - 0.18) / 0.86, 0.0, 1.0); var mx := lerpf(0.105, 0.375, t); var br := lerpf(0.100, 0.060, t) * (1.0 + 0.16 * _beule(t - 0.62, 0.12))
	h = maxf(h, lerpf(0.128, 0.080, t) * (1.0 + 0.14 * _beule(t - 0.62, 0.14) - 0.08 * _beule(t - 0.47, 0.06)) * _beule(ax - mx, br) * smoothstep(0.10, 0.28, z))   # Bein mit Knie und Wade
	var d := z - _vorn(ax); var a := smoothstep(0.12, 0.26, ax); var dick := lerpf(0.095, 0.058, smoothstep(0.2, 0.95, ax)) * (1.0 + 0.12 * _beule(ax - 0.36, 0.09))
	return maxf(h, dick * _beule(d - 0.062, 0.058) * a)

## Tragfläche und Körper aus einem Guss: gewölbte Ober- und Unterseite
func _flaeche() -> ArrayMesh:
	var v := PackedVector3Array(); var ix := PackedInt32Array(); var f := PackedColorArray(); var uv := PackedVector2Array(); var u2 := PackedVector2Array(); var nx := 76; var nz := 38
	for seite in 2:
		for i in nx + 1:
			var x := lerpf(-SPANNE, SPANNE, i / float(nx)); var ax := absf(x)
			for j in nz + 1:
				var u := j / float(nz); var z := lerpf(_vorn(ax), _hinten(ax), u)
				var dick := 0.085 * pow(sin(PI * pow(u, 0.62)), 0.8) * (1.0 - 0.72 * pow(ax / SPANNE, 1.5)); dick *= 1.0 + 0.14 * cos(ax / 0.145 * TAU)
				var k := _relief(ax, z) * smoothstep(0.0, 0.05, u) * smoothstep(1.0, 0.97, u); var y := maxf(dick, k) + 0.35 * minf(dick, k)
				v.append(Vector3(x, (y if seite == 0 else -y * 0.62) + 0.05 * ax * ax, z)); f.append(Color(clampf(k / 0.085, 0.0, 1.0), 0, 0)); uv.append(Vector2(ax / SPANNE, u)); u2.append(Vector2(1.0 - seite, 0))
				if i < nx and j < nz:
					var q := seite * (nx + 1) * (nz + 1) + i * (nz + 1) + j
					if seite == 0: ix.append_array([q, q + nz + 1, q + 1, q + 1, q + nz + 1, q + nz + 2])
					else: ix.append_array([q, q + 1, q + nz + 1, q + 1, q + nz + 2, q + nz + 1])
	var n := PackedVector3Array(); n.resize(v.size())
	for k in range(0, ix.size(), 3):
		var c := (v[ix[k + 2]] - v[ix[k]]).cross(v[ix[k + 1]] - v[ix[k]])
		for o in 3: n[ix[k + o]] += c
	for k in n.size(): n[k] = n[k].normalized()
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_INDEX] = ix; a[Mesh.ARRAY_COLOR] = f; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = u2
	var g := ArrayMesh.new(); g.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return g

## Verbiegung wie im Shader anzug.gdshader, damit Hände und Füße am Stoff bleiben
func _biege(p: Vector3) -> Vector3:
	var ax := absf(p.x); var u := maxf(p.z - 0.2, 0.0); p.y += _kurve * p.x * ax * 0.16 + _zug * ax * ax * 0.10 - _zug * u * u * 0.16
	var s := maxf(-_zug, 0.0); p.z += s * ax * ax * 0.30; p.x *= 1.0 - s * 0.16 * ax; return p

## Ausschnitt einer Kugel, für Visier und Helmstreifen: w = Drehung um y (0 = nach vorn), h = Höhe über dem Äquator
func _schale(r: float, w0: float, w1: float, h0: float, h1: float, quer := false) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var ix := PackedInt32Array(); var a := 14; var b := 8
	for i in a + 1:
		for j in b + 1:
			var w := lerpf(w0, w1, i / float(a)); var h := lerpf(h0, h1, j / float(b)); var d := Vector3(sin(w) * cos(h), sin(h), -cos(w) * cos(h))
			if quer: d = Vector3(sin(h), sin(w) * cos(h), -cos(w) * cos(h))
			v.append(d * r); n.append(d)
			if i < a and j < b: var q := i * (b + 1) + j; ix.append_array([q, q + 1, q + b + 1, q + 1, q + b + 2, q + b + 1, q, q + b + 1, q + 1, q + 1, q + b + 1, q + b + 2])
	return Formen.netz(v, n, ix)

static func _tr(p := Vector3.ZERO, r := Vector3.ZERO, g := Vector3.ONE) -> Transform3D: return Transform3D(Basis.from_euler(r).scaled_local(g), p)
func _bunt(rau := 0.4, abrieb := 0.05) -> ShaderMaterial: var m := _m(Color.WHITE, abrieb, rau); m.set_shader_parameter("vertexfarbe", 1.0); return m
static func _stab(a: Vector3, b: Vector3, r0: float, r1: float, n := 12) -> ArrayMesh: return Formen.ring([a, a.lerp(b, 0.06), a.lerp(b, 0.5), a.lerp(b, 0.94), b], [r0 * 0.6, r0, (r0 + r1) * 0.52, r1, r1 * 0.6], n)

func baue(mat_basis: ShaderMaterial, welt: Node) -> void:
	_mat_basis = mat_basis; _koerper = Node3D.new(); add_child(_koerper)
	_stoff = ShaderMaterial.new(); _stoff.shader = load("res://shaders/anzug.gdshader"); _stoff.set_shader_parameter("fels", load("res://assets/fels.png"))
	_anzug = Formen.instanz(_koerper, _flaeche(), _stoff); _anzug.extra_cull_margin = 0.5
	_akzent = _m(Color(1.0, 0.35, 0.05), 0.02, 0.3); _akzent.set_shader_parameter("leuchten", 0.22)
	var schwarz := Color(0.05, 0.055, 0.065); var grau := Color(0.20, 0.21, 0.24); var alu := Color(0.72, 0.73, 0.75); var weiss := Color(0.94, 0.94, 0.90)
	# Fallschirmsack: Hauptfach, Reservefach, Klappen, Gurte, Griffe
	var t := [
		[Formen.kasten(Vector3(0.285, 0.13, 0.30), 0.05), _tr(Vector3(0, 0.215, -0.045), Vector3(0.10, 0, 0)), schwarz], [Formen.kasten(Vector3(0.265, 0.12, 0.23), 0.05), _tr(Vector3(0, 0.235, -0.295), Vector3(-0.05, 0, 0)), Color(0.09, 0.095, 0.11)],
		[Formen.kasten(Vector3(0.20, 0.022, 0.15), 0.010), _tr(Vector3(0, 0.285, -0.03), Vector3(0.10, 0, 0)), grau], [Formen.kasten(Vector3(0.13, 0.022, 0.05), 0.009), _tr(Vector3(0, 0.273, 0.075), Vector3(0.10, 0, 0)), grau],
		[Formen.kasten(Vector3(0.19, 0.020, 0.13), 0.009), _tr(Vector3(0, 0.300, -0.30), Vector3(-0.05, 0, 0)), grau], [Formen.kasten(Vector3(0.10, 0.012, 0.014), 0.004), _tr(Vector3(0, 0.314, -0.335), Vector3(-0.05, 0, 0)), weiss], [Formen.kasten(Vector3(0.07, 0.012, 0.014), 0.004), _tr(Vector3(-0.015, 0.312, -0.31), Vector3(-0.05, 0, 0)), weiss],
		[_stab(Vector3(0.10, 0.165, 0.15), Vector3(0.10, 0.165, 0.19), 0.022, 0.030, 10), _tr(), Color(0.95, 0.72, 0.05)]]
	for x in [-1.0, 1.0]:
		t.append([Formen.ring([Vector3(x * 0.115, 0.24, -0.36), Vector3(x * 0.155, 0.215, -0.47), Vector3(x * 0.165, 0.13, -0.555), Vector3(x * 0.155, 0.02, -0.53)], 0.021, 8), _tr(Vector3.ZERO, Vector3.ZERO, Vector3(1.15, 1, 1)), grau])   # Schultergurt
		t.append([Formen.ring([Vector3(x * 0.13, 0.17, 0.10), Vector3(x * 0.20, 0.12, 0.17), Vector3(x * 0.235, 0.02, 0.20)], 0.017, 8), _tr(), grau])      # Beckengurt
		t.append([Formen.kasten(Vector3(0.030, 0.022, 0.045), 0.006), _tr(Vector3(x * 0.170, 0.205, -0.49), Vector3(0.7, 0, 0)), alu])                                             # Schnalle
	Formen.instanz(_koerper, Formen.mische(t), _bunt(0.55))
	Formen.instanz(_koerper, Formen.mische([[Formen.kasten(Vector3(0.200, 0.014, 0.022), 0.005), _tr(Vector3(0, 0.300, 0.018), Vector3(0.10, 0, 0)), Color.WHITE], [Formen.kasten(Vector3(0.030, 0.050, 0.085), 0.010), _tr(Vector3(0.146, 0.215, -0.20)), Color.WHITE], [Formen.kasten(Vector3(0.030, 0.050, 0.085), 0.010), _tr(Vector3(-0.146, 0.215, -0.20)), Color.WHITE]]), _akzent)
	# Blinklicht auf dem Rucksack
	_licht = Formen.instanz(_koerper, Formen.kasten(Vector3(0.040, 0.018, 0.026), 0.007), _m(Color(1.0, 0.08, 0.05), 0.0, 0.2), Vector3(0, 0.302, 0.118))
	# Kopf: Vollvisierhelm mit Kamera
	_kopf = Node3D.new(); _kopf.position = Vector3(0, 0.115, -0.735); _koerper.add_child(_kopf)
	setze_helm(0)
	# Hände in Handschuhen, Füße in Stiefeln mit Rauchpatronen
	for x in [-1.0, 1.0]:
		var hd := []; hd.append([_stab(Vector3(-x * 0.055, 0, 0), Vector3(x * 0.020, 0, 0.004), 0.044, 0.040), _tr(), grau]); hd.append([Formen.kasten(Vector3(0.085, 0.036, 0.078), 0.016), _tr(Vector3(x * 0.055, 0, 0.006)), schwarz])
		for i in 4: hd.append([_stab(Vector3(x * 0.088, 0, -0.024 + i * 0.020), Vector3(x * (0.150 - 0.012 * absf(i - 1.4)), -0.012, -0.030 + i * 0.024), 0.0115, 0.0095, 8), _tr(), schwarz])
		hd.append([_stab(Vector3(x * 0.040, -0.004, -0.030), Vector3(x * 0.088, -0.014, -0.074), 0.013, 0.010, 8), _tr(), schwarz])
		var ha := Formen.instanz(_koerper, Formen.mische(hd), _bunt(0.6)); ha.position = Vector3(x * (SPANNE + 0.005), 0.085, _vorn(SPANNE) + 0.055); _glieder.append([ha, ha.position])
		var st := [[_stab(Vector3(0, 0, -0.10), Vector3(0, 0.004, 0.07), 0.066, 0.056), _tr(), schwarz], [Formen.ring([Vector3(0, 0, 0.02), Vector3(0, -0.004, 0.06), Vector3(0, -0.012, 0.14), Vector3(0, -0.020, 0.22), Vector3(0, -0.024, 0.262)], [0.045, 0.058, 0.054, 0.046, 0.018], 14), _tr(Vector3.ZERO, Vector3.ZERO, Vector3(0.95, 1, 1)), schwarz],
			[Formen.kasten(Vector3(0.078, 0.018, 0.200), 0.008), _tr(Vector3(0, -0.058, 0.125), Vector3(0.05, 0, 0)), grau], [Formen.kasten(Vector3(0.070, 0.030, 0.050), 0.010), _tr(Vector3(0, -0.072, 0.045)), grau], [_stab(Vector3(0, 0.002, -0.052), Vector3(0, 0.002, -0.022), 0.069, 0.069), _tr(), grau],
			[_stab(Vector3(x * 0.078, 0.0, -0.04), Vector3(x * 0.078, 0.0, 0.15), 0.030, 0.030), _tr(), alu], [_stab(Vector3(x * 0.078, 0.0, 0.14), Vector3(x * 0.078, 0.0, 0.18), 0.018, 0.027), _tr(), schwarz]]
		var fu := Node3D.new(); fu.position = Vector3(x * 0.385, 0.012, 1.085); fu.rotation.y = x * 0.26; _koerper.add_child(fu); Formen.instanz(fu, Formen.mische(st), _bunt(0.5)); _glieder.append([fu, fu.position]); _fuesse.append(fu)
		Formen.instanz(fu, Formen.mische([[_stab(Vector3(x * 0.078, 0, 0.03), Vector3(x * 0.078, 0, 0.075), 0.0318, 0.0318), _tr(), Color.WHITE], [Formen.kasten(Vector3(0.018, 0.012, 0.12), 0.004), _tr(Vector3(0, 0.050, 0.10), Vector3(0.10, 0, 0)), Color.WHITE]]), _akzent)
	# Rauchfackeln an den Füßen
	var glut := StandardMaterial3D.new(); glut.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; glut.albedo_color = Color(4.0, 1.5, 0.45)
	for x in [-1.0, 1.0]:
		var fl := Formen.instanz(_fuesse[0 if x < 0 else 1], Formen.ring([Vector3.ZERO, Vector3(0, 0, 0.12), Vector3(0, 0, 0.4), Vector3(0, 0, 1.0)], [0.03, 0.075, 0.055, 0.004], 12), glut, Vector3(x * 0.078, 0.0, 0.18)); fl.visible = false; fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _flammen.append(fl)
	_funken = CPUParticles3D.new(); _funken.amount = 40; _funken.lifetime = 0.5; _funken.emitting = false; _funken.gravity = Vector3(0, -3, 0); _funken.layers = 2
	var b := SphereMesh.new(); b.radius = 0.014; b.height = 0.028; b.radial_segments = 6; b.rings = 3; b.material = glut; _funken.mesh = b; _funken.position = Vector3(0, 0, 1.4); _funken.direction = Vector3(0, 0, 1); _funken.spread = 14; _funken.initial_velocity_min = 4; _funken.initial_velocity_max = 10
	_funken.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; _funken.emission_box_extents = Vector3(0.42, 0.03, 0.03); _koerper.add_child(_funken)
	# Rauchspur, liegt in der Welt
	spur_mat = StandardMaterial3D.new(); spur_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; spur_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; spur_mat.vertex_color_use_as_albedo = true; spur_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_spur = MeshInstance3D.new(); _spur.mesh = _spur_netz; _spur.material_override = spur_mat; _spur.layers = 2; _spur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _spur.extra_cull_margin = 100.0; welt.add_child(_spur)
	_staub = CPUParticles3D.new(); _staub.amount = 60; _staub.lifetime = 1.1; _staub.local_coords = false; _staub.emitting = false; _staub.layers = 2; _staub.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; _staub.emission_box_extents = Vector3(1.15, 0.05, 0.1); _staub.gravity = Vector3(0, -1.2, 0); _staub.spread = 180.0; _staub.initial_velocity_min = 0.2; _staub.initial_velocity_max = 1.4
	_staub.color = Color(1.7, 1.45, 0.8); _staub.scale_amount_min = 0.35; _staub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var sm := StandardMaterial3D.new(); sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; sm.billboard_keep_scale = true; sm.vertex_color_use_as_albedo = true
	var sq := Formen.ring([Vector3(0, 0, -0.01), Vector3(0, 0, 0.01)], 0.055, 4); _staub.mesh = sq; _staub.material_override = sm; add_child(_staub)
	_baue_schirm()

func _baue_schirm() -> void:
	_schirm = Node3D.new(); add_child(_schirm); _schirm.visible = false; _schirm_mat = ShaderMaterial.new(); _schirm_mat.shader = load("res://shaders/schirm.gdshader")
	# Neun Luftkammern im Bogen, ein Netz mit durchgehendem Muster
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array(); var nx := 72; var nz := 14
	for seite in 2:
		for i in nx + 1:
			for j in nz + 1:
				var u := i / float(nx); var t := j / float(nz); var w := (u - 0.5) * 9.0 * 0.17; var k := absf(sin(u * 9.0 * PI)); var dick := 0.42 * pow(sin(PI * pow(t, 0.55)), 0.7) * (0.72 + 0.28 * k) * (1.0 - 0.45 * pow(absf(u - 0.5) * 2.0, 3.0))
				var r := 4.0 + (dick if seite == 0 else -dick * 0.32); v.append(Vector3(sin(w) * r, cos(w) * r, lerpf(-1.1, 1.1, t) + 0.22 * pow(absf(u - 0.5) * 2.0, 2.0))); uv.append(Vector2(u, t))
				if i < nx and j < nz:
					var q := seite * (nx + 1) * (nz + 1) + i * (nz + 1) + j
					if seite == 0: ix.append_array([q, q + nz + 1, q + 1, q + 1, q + nz + 1, q + nz + 2])
					else: ix.append_array([q, q + 1, q + nz + 1, q + 1, q + nz + 2, q + nz + 1])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = ix; var st := SurfaceTool.new(); st.create_from_arrays(a); st.generate_normals()
	Formen.instanz(_schirm, st.commit(), _schirm_mat); var seile := []
	for i in 7:
		var w: float = (i - 3) * 0.235
		for z in [-0.8, 0.1, 0.9]: seile.append([Formen.ring([Vector3(signf(w) * 0.2, 0.4, -0.1), Vector3(sin(w) * 3.95, cos(w) * 3.95, z)], 0.011, 5), _tr(), Color(0.12, 0.12, 0.13)])
	Formen.instanz(_schirm, Formen.mische(seile), _bunt(0.8)); setze_schirm(0)

const SCHIRME := [[Color(0.95, 0.22, 0.03), Color(0.93, 0.93, 0.88)], [Color(0.05, 0.35, 0.85), Color(0.45, 0.80, 1.0)], [Color(1.0, 0.72, 0.03), Color(0.04, 0.04, 0.045)], [Color(0.035, 0.035, 0.045), Color(0.93, 0.92, 0.86)], [Color.WHITE, Color.WHITE], [Color(1.0, 0.80, 0.25), Color(0.98, 0.56, 0.08)]]
func setze_schirm(i: int) -> void:
	_schirm_mat.set_shader_parameter("design", i); _schirm_mat.set_shader_parameter("a", SCHIRME[i][0]); _schirm_mat.set_shader_parameter("b", SCHIRME[i][1])

## 0 Klassik, 1 Fliegerass, 2 Irokese, 3 Hai, 4 Wikinger, 5 Astronaut
func setze_helm(nr: int) -> void:
	for k in _kopf.get_children(): k.free()
	var schwarz := Color(0.05, 0.055, 0.065); var grau := Color(0.20, 0.21, 0.24); var alu := Color(0.72, 0.73, 0.75); var weiss := Color(0.94, 0.94, 0.90); var haut := Color(0.78, 0.55, 0.42); var gold := Color(0.95, 0.66, 0.16)
	if nr == 0:
		var kugel := SphereMesh.new(); kugel.radius = 0.135; kugel.height = 0.27; kugel.radial_segments = 28; kugel.rings = 16; var form := _tr(Vector3.ZERO, Vector3.ZERO, Vector3(0.93, 1.0, 1.14)); var h := [
			[kugel, form, weiss], [_schale(0.1385, -1.45, 1.45, -1.05, -0.34), form, schwarz], [Formen.kasten(Vector3(0.105, 0.050, 0.050), 0.020), _tr(Vector3(0, -0.075, -0.135)), grau],
			[_schale(0.1375, 2.35, 3.93, -0.55, -0.10), form, grau], [_stab(Vector3(0, -0.05, 0.05), Vector3(0, -0.055, 0.15), 0.075, 0.085), _tr(), schwarz],
			[Formen.kasten(Vector3(0.046, 0.040, 0.060), 0.010), _tr(Vector3(0, 0.152, -0.030)), schwarz], [_stab(Vector3(0, 0.153, -0.058), Vector3(0, 0.153, -0.074), 0.015, 0.015, 10), _tr(), alu], [Formen.kasten(Vector3(0.060, 0.014, 0.075), 0.005), _tr(Vector3(0, 0.133, -0.025)), grau]]
		for x in [-1.0, 1.0]: h.append([_stab(Vector3(x * 0.118, -0.005, -0.01), Vector3(x * 0.134, -0.005, -0.01), 0.030, 0.026, 12), _tr(), grau])
		Formen.instanz(_kopf, Formen.mische(h), _bunt(0.16, 0.03))
		Formen.instanz(_kopf, Formen.mische([[_schale(0.1392, 0.72, 3.45, 0.18, 0.42, true), form, Color.WHITE], [_schale(0.1392, 0.72, 3.45, -0.42, -0.18, true), form, Color.WHITE]]), _akzent)   # zwei Streifen über den Scheitel
		var glas := _m(Color(0.03, 0.05, 0.09), 0.0, 0.03, 0.85); glas.set_shader_parameter("relief", 0.0); Formen.instanz(_kopf, _schale(0.1405, -1.25, 1.25, -0.34, 0.46), glas).transform = form
		return
	var kugel := SphereMesh.new(); kugel.radius = 0.135; kugel.height = 0.27; kugel.radial_segments = 28; kugel.rings = 16; var form := _tr(Vector3.ZERO, Vector3.ZERO, Vector3(0.93, 1.0, 1.14))
	var glas := _m(Color(0.03, 0.05, 0.09), 0.0, 0.03, 0.85); glas.set_shader_parameter("relief", 0.0); var h := [[_stab(Vector3(0, -0.05, 0.05), Vector3(0, -0.055, 0.15), 0.075, 0.085), _tr(), schwarz]]; var rau := 0.35
	match nr:
		1:   # Lederkappe mit Fliegerbrille und Schal
			var leder := Color(0.36, 0.19, 0.09); rau = 0.7
			h.append([kugel, _tr(Vector3(0, -0.012, -0.012), Vector3.ZERO, Vector3(0.84, 0.92, 1.0)), haut]); h.append([_schale(0.1395, 0.95, 2.0 * PI - 0.95, -0.95, 1.55), form, leder]); h.append([_schale(0.1395, -0.96, 0.96, 0.42, 1.56), form, leder])
			for x in [-1.0, 1.0]:
				h.append([_stab(Vector3(x * 0.118, -0.03, 0.0), Vector3(x * 0.142, -0.03, 0.0), 0.046, 0.038), _tr(), Color(0.27, 0.13, 0.06)]); h.append([Formen.ring(_kreis(0.043), 0.010, 6, true), _tr(Vector3(x * 0.050, 0.040, -0.150), Vector3(0.15, x * -0.32, 0)), gold])
				var g := Formen.instanz(_kopf, _stab(Vector3(0, 0, -0.004), Vector3(0, 0, 0.004), 0.041, 0.041), glas); g.position = Vector3(x * 0.050, 0.040, -0.148); g.rotation = Vector3(0.15, x * -0.32, 0)
			h.append([_schale(0.1415, 0.50, 2.0 * PI - 0.50, 0.20, 0.36), form, Color(0.16, 0.08, 0.04)])
			h.append([Formen.ring([Vector3(0, -0.075, 0.09), Vector3(0, -0.075, 0.13)], 0.125, 16), _tr(Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.75, 1.0)), Color(0.80, 0.08, 0.05)])
			for i in 2: h.append([Formen.ring([Vector3(0.05 + i * 0.04, 0.0, 0.14), Vector3(0.10 + i * 0.05, 0.09, 0.26), Vector3(0.09 + i * 0.07, 0.17 - i * 0.03, 0.44), Vector3(0.13 + i * 0.08, 0.17 - i * 0.02, 0.60)], [0.030, 0.034, 0.030, 0.008], 8), _tr(), Color(0.80, 0.08, 0.05)])
		2:   # schwarzer Helm mit pinkem Irokesen
			h.append([kugel, form, Color(0.06, 0.06, 0.07)]); h.append([_schale(0.1385, -1.45, 1.45, -1.05, -0.34), form, grau])
			for i in 15:
				var w := lerpf(0.55, 3.35, i / 14.0); var d := Vector3(0, sin(w) * 0.135, -cos(w) * 0.153); var l := 0.10 + 0.09 * sin(PI * (i + 1) / 16.0)
				h.append([Formen.ring([d * 0.9, d * 1.02 + d.normalized() * l * 0.5 + Vector3(0, 0, 0.012), d + d.normalized() * l + Vector3(0, 0, 0.045)], [0.020, 0.016, 0.002], 6), _tr(), Color(1.0, 0.10, 0.55) if i % 2 else Color(1.0, 0.30, 0.70)])
			for x in [-1.0, 1.0]:
				for i in 4: var w := 0.9 + i * 0.62; h.append([_stab(Vector3(x * 0.100, sin(w) * 0.088, -cos(w) * 0.105), Vector3(x * 0.133, sin(w) * 0.115, -cos(w) * 0.135), 0.013, 0.002, 6), _tr(), alu])
			Formen.instanz(_kopf, _schale(0.1405, -1.25, 1.25, -0.34, 0.46), glas).transform = form
		3:   # Hai: Rückenflosse, Zähne, Augen
			var blau := Color(0.24, 0.38, 0.50)
			h.append([kugel, _tr(Vector3(0, 0.005, 0), Vector3.ZERO, Vector3(0.98, 1.0, 1.20)), blau]); h.append([_schale(0.1395, -1.7, 1.7, -1.2, -0.52), _tr(Vector3(0, 0.005, 0), Vector3.ZERO, Vector3(0.98, 1.0, 1.20)), weiss])
			h.append([Formen.ring([Vector3(0, 0.05, -0.12), Vector3(0, 0.055, -0.20), Vector3(0, 0.05, -0.245)], [0.095, 0.060, 0.012], 14), _tr(), blau])   # Schnauze
			h.append([Formen.ring([Vector3(0, 0.11, 0.02), Vector3(0, 0.20, 0.055), Vector3(0, 0.285, 0.115), Vector3(0, 0.30, 0.135)], [0.085, 0.062, 0.028, 0.006], 10), _tr(Vector3.ZERO, Vector3.ZERO, Vector3(0.26, 1, 1)), blau])
			for x in [-1.0, 1.0]:
				h.append([Formen.ring([Vector3(x * 0.11, 0.0, 0.02), Vector3(x * 0.19, -0.02, 0.07), Vector3(x * 0.235, -0.035, 0.12)], [0.05, 0.030, 0.005], 8), _tr(Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.35, 1)), blau]); h.append([kugel, _tr(Vector3(x * 0.088, 0.070, -0.112), Vector3.ZERO, Vector3.ONE * 0.19), weiss]); h.append([kugel, _tr(Vector3(x * 0.097, 0.072, -0.130), Vector3.ZERO, Vector3.ONE * 0.11), schwarz])
			for i in 9: var w := (i - 4) * 0.27; h.append([_stab(Vector3(sin(w) * 0.122, -0.030, -cos(w) * 0.150), Vector3(sin(w) * 0.126, -0.072, -cos(w) * 0.150), 0.015, 0.002, 5), _tr(), weiss])
			Formen.instanz(_kopf, _schale(0.1385, -0.95, 0.95, -0.52, -0.20), glas).transform = _tr(Vector3(0, 0.005, 0), Vector3.ZERO, Vector3(0.98, 1.0, 1.20))
		4:   # Wikinger: Eisenhelm mit Hörnern und Bart
			h.append([kugel, _tr(Vector3(0, -0.012, -0.012), Vector3.ZERO, Vector3(0.84, 0.92, 1.0)), haut]); h.append([_schale(0.140, 0.0, TAU, 0.16, 1.56), form, alu]); h.append([_schale(0.1435, 0.0, TAU, 0.10, 0.27), form, gold]); h.append([_schale(0.1435, 0.62, 2.55, -0.09, 0.09, true), form, gold])
			h.append([Formen.kasten(Vector3(0.026, 0.095, 0.022), 0.008), _tr(Vector3(0, 0.005, -0.150)), gold])
			for x in [-1.0, 1.0]:
				h.append([Formen.ring([Vector3(x * 0.115, 0.060, 0.01), Vector3(x * 0.185, 0.080, 0.01), Vector3(x * 0.235, 0.140, 0.0), Vector3(x * 0.240, 0.220, -0.02), Vector3(x * 0.215, 0.270, -0.035)], [0.042, 0.038, 0.030, 0.017, 0.003], 10), _tr(), Color(0.93, 0.88, 0.74)]); h.append([_stab(Vector3(x * 0.112, 0.058, 0.01), Vector3(x * 0.140, 0.066, 0.01), 0.047, 0.045), _tr(), gold])
				h.append([kugel, _tr(Vector3(x * 0.045, 0.022, -0.133), Vector3.ZERO, Vector3.ONE * 0.10), schwarz])
				h.append([Formen.ring([Vector3(x * 0.03, -0.055, -0.125), Vector3(x * 0.05, -0.11, -0.12), Vector3(x * 0.03, -0.18, -0.07)], [0.040, 0.034, 0.006], 8), _tr(), Color(0.80, 0.32, 0.08)])
			h.append([Formen.ring([Vector3(0, -0.055, -0.130), Vector3(0, -0.13, -0.135), Vector3(0, -0.22, -0.08)], [0.055, 0.044, 0.006], 10), _tr(), Color(0.86, 0.36, 0.10)])
		5:   # Astronaut: großer weißer Helm mit Goldvisier
			rau = 0.25; var gr := _tr(Vector3(0, 0.012, 0), Vector3.ZERO, Vector3(1.22, 1.24, 1.28)); h.append([kugel, gr, weiss]); h.append([_schale(0.1385, -1.25, 1.25, -0.52, 0.62), gr, grau]); h.append([Formen.ring([Vector3(0, -0.085, 0.10), Vector3(0, -0.08, 0.145)], 0.135, 20), _tr(Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.8, 1.0)), alu])
			for x in [-1.0, 1.0]: h.append([_stab(Vector3(x * 0.155, 0.01, 0.01), Vector3(x * 0.185, 0.01, 0.01), 0.048, 0.040), _tr(), grau]); h.append([Formen.kasten(Vector3(0.030, 0.034, 0.075), 0.008), _tr(Vector3(x * 0.172, 0.088, -0.045)), alu]); h.append([Formen.kasten(Vector3(0.024, 0.026, 0.006), 0.003), _tr(Vector3(x * 0.172, 0.088, -0.084)), Color(1.0, 0.95, 0.70)])
			h.append([_stab(Vector3(0.10, 0.15, 0.06), Vector3(0.115, 0.26, 0.075), 0.007, 0.005, 6), _tr(), alu]); h.append([kugel, _tr(Vector3(0.115, 0.265, 0.075), Vector3.ZERO, Vector3.ONE * 0.10), Color(0.95, 0.10, 0.05)])
			var vis := _m(Color(1.0, 0.62, 0.12), 0.0, 0.05, 0.9); vis.set_shader_parameter("relief", 0.0); vis.set_shader_parameter("leuchten", 0.25); Formen.instanz(_kopf, _schale(0.1405, -1.12, 1.12, -0.42, 0.52), vis).transform = gr
			Formen.instanz(_kopf, Formen.mische([[_schale(0.1392, 1.0, 3.3, -0.10, 0.10, true), gr, Color.WHITE]]), _akzent)
	Formen.instanz(_kopf, Formen.mische(h), _bunt(rau, 0.03))

static func _kreis(r: float) -> Array:
	var p := []
	for i in 18: p.append(Vector3(cos(TAU * i / 18), sin(TAU * i / 18), 0) * r)
	return p

## design: 0 Klassik, 1 Flammen, 2 Pfeile, 3 Wespe, 4 Strahlen, 5 Carbon
func faerbe(f: Color, akzent := Color(1.0, 0.33, 0.04), design := 0) -> void:
	_stoff.set_shader_parameter("farbe", f); _stoff.set_shader_parameter("akzent", akzent); _stoff.set_shader_parameter("design", design); _akzent.set_shader_parameter("farbe", akzent)

func oeffne_schirm(an: bool) -> void:
	_schirm.visible = an; _koerper.rotation.x = 1.25 if an else 0.0; _spur.visible = not an
	if not an: _punkte.clear()

func animiere(dt: float, tempo: float, roll: float, nick: float) -> void:
	_t += dt
	if _schirm.visible:
		for f in _flammen: f.visible = false
		_funken.emitting = false
	if _schirm.visible: _schirm.scale = _schirm.scale.lerp(Vector3.ONE, 1.0 - exp(-dt * 5.0)); return
	_schirm.scale = Vector3.ONE * 0.05
	# Stoff flattert, die Flügel verwinden sich, Hände, Füße und Kopf gehen mit
	var g := 1.0 - exp(-dt * 7.0); _kurve = lerpf(_kurve, roll, g); _zug = lerpf(_zug, nick, g)
	_stoff.set_shader_parameter("kurve", _kurve); _stoff.set_shader_parameter("zug", _zug); _stoff.set_shader_parameter("flattern", clampf(tempo / 42.0, 0.3, 1.8))
	_koerper.position.y = 0.007 * sin(_t * 37.0) * tempo / 50.0
	for i in _glieder.size():
		var q: Array = _glieder[i]; q[0].position = _biege(q[1]) + Vector3(0, 0.004 * sin(_t * 43.0 + i * 2.0), 0)
		if i % 2 == 0: q[0].rotation = Vector3(-_zug * 0.35 + _kurve * signf(q[1].x) * 0.30, maxf(-_zug, 0.0) * -signf(q[1].x) * 0.5, _kurve * 0.25)
		else: q[0].rotation.x = _zug * 0.30 + _kurve * signf(q[1].x) * 0.16
	_kopf.rotation = _kopf.rotation.lerp(Vector3(0.30 + _zug * 0.22, -_kurve * 0.62, -_kurve * 0.30), g)   # schaut in die Kurve
	_licht.material_override.set_shader_parameter("leuchten", 4.0 if fmod(_t, 1.1) < 0.12 else 0.15)
	var an := schub > 0.02
	for f in _flammen: f.visible = an; f.scale = Vector3.ONE * (0.5 + schub * (0.8 + randf() * 0.45))
	_funken.emitting = an

## Rauchspur: heller Kern, weiche Ränder, wird nach hinten breiter und wirbelt leicht
func spur(dt: float, farbe: Color, wind := Vector3.ZERO) -> void:
	for p in _punkte: p[2] += dt; if wind != Vector3.ZERO: p[0] += wind * dt; p[1] += wind * dt
	_lauf += dt; var t := global_transform; var l: Vector3 = _biege(Vector3(-1.16, 0.08, -0.06)); var r: Vector3 = _biege(Vector3(1.16, 0.08, -0.06)); _punkte.push_front([t * l, t * r, 0.0, _lauf])
	var dauer: float = [0.8, 0.9, 0.9, 0.85, 1.0, 1.15][rauch]
	while _punkte.size() > 60 or (_punkte.size() > 2 and _punkte[-1][2] > dauer): _punkte.pop_back()
	_staub.emitting = rauch == 4 and _spur.visible; _spur_netz.clear_surfaces()
	if _punkte.size() < 3: return
	for k in 2:
		for se in [-1.0, 1.0]:
			_spur_netz.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			for p in _punkte:
				var al: float = p[2] / dauer; var a: float = clampf(1.0 - al, 0.0, 1.0); var b: float = 0.05 + p[2] * [0.34, 0.60, 0.60, 0.72, 0.50, 0.75][rauch]; var c := _rauchfarbe(farbe, al, p[3]); c.a = minf(1.0, farbe.a * a * a * (1.7 if rauch == 0 else 2.1)); var w: Vector3 = p[k] + Vector3(0, sin(p[2] * 21.0 + _t * 9.0 + k * 2.0) * 0.10 * p[2], 0)
				_spur_netz.surface_set_color(c); _spur_netz.surface_add_vertex(w); c.a = 0.0
				_spur_netz.surface_set_color(c); _spur_netz.surface_add_vertex(w + Vector3(b, -b * 0.5, 0) * se)
			_spur_netz.surface_end()

var _lauf := 0.0
func _rauchfarbe(grund: Color, al: float, zeit: float) -> Color:
	match rauch:
		1: return Color(0.75, 0.95, 1.0).lerp(Color(0.05, 0.45, 1.0), minf(al * 3.0, 1.0))
		2: return Color(0.85, 1.0, 0.55).lerp(Color(0.15, 0.85, 0.05), minf(al * 3.0, 1.0))
		3: return Color(1.6, 1.3, 0.5).lerp(Color(1.3, 0.35, 0.02), minf(al * 3.5, 1.0)).lerp(Color(0.16, 0.05, 0.03), smoothstep(0.45, 1.0, al))
		4: return Color(1.2, 1.1, 0.85).lerp(Color(1.0, 0.72, 0.25), minf(al * 2.5, 1.0))
		5: return Color.from_hsv(fposmod(zeit * 2.3, 1.0), 0.88, 1.0)
	return grund.lightened(0.35).lerp(grund, minf(al * 3.2, 1.0))
