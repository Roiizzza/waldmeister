class_name Flieger
extends Node3D
## Wingsuit-Pilot, liegt bäuchlings in Flugrichtung -z. Dazu Rauchspuren und Notschirm.

var schub := 0.0
var _mat_basis: ShaderMaterial
var _koerper: Node3D
var _anzug: MeshInstance3D
var _flammen: Array[MeshInstance3D] = []
var _funken: CPUParticles3D
var _schirm: Node3D
var _spur: MeshInstance3D
var _spur_netz := ImmediateMesh.new()
var _punkte := []            # [links, rechts, Alter]
var spur_mat: StandardMaterial3D
var _t := 0.0
var _dunkel: ShaderMaterial

func _m(farbe: Color, abrieb := 0.08, rau := 0.5, metall := 0.0, relief := 0.12, muster := 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = _mat_basis.duplicate()
	m.set_shader_parameter("farbe", farbe); m.set_shader_parameter("abrieb", abrieb); m.set_shader_parameter("rau", rau)
	m.set_shader_parameter("metall", metall); m.set_shader_parameter("relief", relief); m.set_shader_parameter("muster", muster)
	return m

func _kapsel(p: Node, a: Vector3, b: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var c := CapsuleMesh.new(); c.radius = r; c.height = a.distance_to(b) + 2.0 * r; c.radial_segments = 14; c.rings = 5
	var i := Formen.instanz(p, c, mat); var y := (b - a).normalized(); var x := y.cross(Vector3(0.13, 1, 0.2)).normalized()
	i.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5); return i

const SPANNE := 1.02
func _vorn(x: float) -> float: return -0.60 + 0.42 * pow(x / SPANNE, 1.35)
func _hinten(x: float) -> float:
	if x < 0.40: return 0.98 + 0.06 * x / 0.40
	return lerpf(1.04, -0.02, pow((x - 0.40) / (SPANNE - 0.40), 0.82))

## Tragfläche des Anzugs: gewölbte Ober- und Unterseite
func _flaeche() -> ArrayMesh:
	var v := PackedVector3Array(); var ix := PackedInt32Array(); var nx := 44; var nz := 22
	for seite in 2:
		for i in nx + 1:
			var x := lerpf(-SPANNE, SPANNE, i / float(nx)); var ax := absf(x)
			for j in nz + 1:
				var u := j / float(nz); var z := lerpf(_vorn(ax), _hinten(ax), u)
				var dick := 0.13 * pow(sin(PI * pow(u, 0.62)), 0.8) * (1.0 - 0.72 * pow(ax / SPANNE, 1.5))
				dick *= 1.0 + 0.16 * cos(ax / 0.16 * TAU)       # geblähte Luftkammern
				v.append(Vector3(x, (dick if seite == 0 else -dick * 0.55) + 0.05 * ax * ax, z))
				if i < nx and j < nz:
					var q := seite * (nx + 1) * (nz + 1) + i * (nz + 1) + j
					if seite == 0: ix.append_array([q, q + nz + 1, q + 1, q + 1, q + nz + 1, q + nz + 2])
					else: ix.append_array([q, q + 1, q + nz + 1, q + 1, q + nz + 2, q + nz + 1])
	var n := PackedVector3Array(); n.resize(v.size())
	for k in range(0, ix.size(), 3):
		var f := (v[ix[k + 2]] - v[ix[k]]).cross(v[ix[k + 1]] - v[ix[k]])
		for o in 3: n[ix[k + o]] += f
	for k in n.size(): n[k] = n[k].normalized()
	return Formen.netz(v, n, ix)

func baue(mat_basis: ShaderMaterial, welt: Node) -> void:
	_mat_basis = mat_basis; _koerper = Node3D.new(); add_child(_koerper)
	var schwarz := _m(Color(0.035, 0.04, 0.05), 0.05, 0.6); var haut := _m(Color(0.6, 0.38, 0.26), 0.0, 0.5); var stoff := _m(Color(0.02, 0.50, 0.62), 0.05, 0.55, 0.0, 0.10, 2.0)
	_anzug = Formen.instanz(_koerper, _flaeche(), stoff)
	# Körper im Anzug
	var dunkel := _m(Color(0.02, 0.38, 0.48), 0.05, 0.6)
	Formen.instanz(_koerper, Formen.ring([Vector3(0, 0.03, -0.62), Vector3(0, 0.05, -0.50), Vector3(0, 0.06, -0.20), Vector3(0, 0.05, 0.10), Vector3(0, 0.03, 0.22)], [0.07, 0.17, 0.18, 0.15, 0.10], 18), dunkel).scale = Vector3(1.2, 0.85, 1)
	_dunkel = dunkel
	for x in [-1.0, 1.0]:
		_kapsel(_koerper, Vector3(x * 0.20, 0.06, -0.50), Vector3(x * 0.60, 0.06, -0.36), 0.058, dunkel); _kapsel(_koerper, Vector3(x * 0.60, 0.06, -0.36), Vector3(x * 0.98, 0.07, -0.16), 0.045, dunkel)
		_kapsel(_koerper, Vector3(x * 1.02, 0.07, -0.14), Vector3(x * 1.10, 0.07, -0.13), 0.042, schwarz)
		_kapsel(_koerper, Vector3(x * 0.11, 0.03, 0.18), Vector3(x * 0.26, 0.02, 0.62), 0.085, dunkel); _kapsel(_koerper, Vector3(x * 0.26, 0.02, 0.62), Vector3(x * 0.37, 0.01, 1.02), 0.062, dunkel)
		_kapsel(_koerper, Vector3(x * 0.385, 0.0, 1.06), Vector3(x * 0.41, -0.03, 1.20), 0.055, schwarz)
	# Fallschirmsack
	Formen.instanz(_koerper, Formen.kasten(Vector3(0.30, 0.15, 0.46), 0.05), schwarz, Vector3(0, 0.23, -0.20), Vector3(0.05, 0, 0))
	Formen.instanz(_koerper, Formen.kasten(Vector3(0.22, 0.03, 0.10), 0.012), _m(Color(0.95, 0.20, 0.02), 0.05, 0.5), Vector3(0, 0.31, -0.28), Vector3(0.05, 0, 0))
	Formen.instanz(_koerper, Formen.kasten(Vector3(0.22, 0.02, 0.05), 0.008), _m(Color(0.93, 0.93, 0.88), 0.05, 0.5), Vector3(0, 0.31, -0.12), Vector3(0.05, 0, 0))
	# Kopf mit Helm und Brille
	var kopf := Node3D.new(); kopf.position = Vector3(0, 0.10, -0.76); kopf.rotation.x = 0.35; _koerper.add_child(kopf)
	_kapsel(kopf, Vector3(0, -0.02, 0.02), Vector3(0, -0.02, 0.10), 0.06, haut)
	var hel := SphereMesh.new(); hel.radius = 0.135; hel.height = 0.27
	Formen.instanz(kopf, hel, _m(Color(0.95, 0.95, 0.90), 0.05, 0.12)).scale = Vector3(0.95, 1.0, 1.18)
	var str := []
	for i in 15: var w := 0.1 + (PI - 0.2) * i / 14; str.append(Vector3(0, sin(w) * 0.138, cos(w) * 0.162))
	Formen.instanz(kopf, Formen.ring(str, 0.024, 8), _m(Color(0.95, 0.20, 0.02), 0.03, 0.25))
	Formen.instanz(kopf, Formen.kasten(Vector3(0.20, 0.07, 0.06), 0.02), _m(Color(0.05, 0.10, 0.16), 0.0, 0.05, 0.6), Vector3(0, 0.0, -0.135))
	# Rauchfackeln an den Füßen
	var glut := StandardMaterial3D.new(); glut.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; glut.albedo_color = Color(4.0, 1.5, 0.45)
	for x in [-0.42, 0.42]:
		var fl := Formen.instanz(_koerper, Formen.ring([Vector3.ZERO, Vector3(0, 0, 0.12), Vector3(0, 0, 0.4), Vector3(0, 0, 1.0)], [0.03, 0.075, 0.055, 0.004], 12), glut, Vector3(x, 0.0, 1.24)); fl.visible = false; fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _flammen.append(fl)
	_funken = CPUParticles3D.new(); _funken.amount = 40; _funken.lifetime = 0.5; _funken.emitting = false; _funken.gravity = Vector3(0, -3, 0); _funken.layers = 2
	var b := SphereMesh.new(); b.radius = 0.014; b.height = 0.028; b.radial_segments = 6; b.rings = 3; b.material = glut; _funken.mesh = b; _funken.position = Vector3(0, 0, 1.4); _funken.direction = Vector3(0, 0, 1); _funken.spread = 14; _funken.initial_velocity_min = 4; _funken.initial_velocity_max = 10
	_funken.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; _funken.emission_box_extents = Vector3(0.42, 0.03, 0.03); _koerper.add_child(_funken)
	# Rauchspur, liegt in der Welt
	spur_mat = StandardMaterial3D.new(); spur_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; spur_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; spur_mat.vertex_color_use_as_albedo = true; spur_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_spur = MeshInstance3D.new(); _spur.mesh = _spur_netz; _spur.material_override = spur_mat; _spur.layers = 2; _spur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _spur.extra_cull_margin = 100.0; welt.add_child(_spur)
	_baue_schirm()

func _baue_schirm() -> void:
	_schirm = Node3D.new(); add_child(_schirm); _schirm.visible = false
	var f := [_m(Color(0.95, 0.22, 0.03), 0.04, 0.6), _m(Color(0.93, 0.93, 0.88), 0.04, 0.6)]
	for i in 9:   # Luftkammern im Bogen
		var w := (i - 4) * 0.17; var mi := Vector3(sin(w) * 4.2, cos(w) * 4.2 - 0.2, 0)
		Formen.instanz(_schirm, Formen.ring([Vector3(0, 0, -1.1), Vector3(0, 0.05, -0.9), Vector3(0, 0.05, 0.1), Vector3(0, 0, 1.0)], [0.30, 0.42, 0.36, 0.10], 14), f[i % 2], mi, Vector3(0, 0, -w)).scale = Vector3(1, 0.62, 1)
	var seil := _m(Color(0.1, 0.1, 0.1), 0.0, 0.8)
	for i in [0, 2, 4, 6, 8]:
		var w: float = (i - 4) * 0.17
		for z in [-0.8, 0.7]: _kapsel(_schirm, Vector3(signf(w) * 0.2, 0.4, -0.1), Vector3(sin(w) * 4.1, cos(w) * 4.1 - 0.4, z), 0.008, seil)

func faerbe(f: Color) -> void:
	_anzug.material_override.set_shader_parameter("farbe", f); _dunkel.set_shader_parameter("farbe", f.darkened(0.25))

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
	# Flattern und Anstellen: beim Steigen spannt sich der Anzug, im Sturz wird er schmaler
	var z := 0.012 * sin(_t * 41.0) * tempo / 50.0
	_anzug.scale = Vector3(1.0 - 0.10 * maxf(0.0, -nick), 1.0 + z * 6.0 + 0.35 * maxf(0.0, nick), 1.0)
	_koerper.position.y = z
	var an := schub > 0.02
	for f in _flammen: f.visible = an; f.scale = Vector3.ONE * (0.5 + schub * (0.8 + randf() * 0.45))
	_funken.emitting = an

func spur(dt: float, farbe: Color) -> void:
	for p in _punkte: p[2] += dt
	var t := global_transform; _punkte.push_front([t * Vector3(-1.10, 0.07, -0.10), t * Vector3(1.10, 0.07, -0.10), 0.0])
	while _punkte.size() > 46 or (_punkte.size() > 2 and _punkte[-1][2] > 0.8): _punkte.pop_back()
	_spur_netz.clear_surfaces()
	if _punkte.size() < 3: return
	for k in 2:
		_spur_netz.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for p in _punkte:
			var a: float = clampf(1.0 - p[2] / 0.8, 0.0, 1.0); var b: float = 0.03 + p[2] * 0.17; var c := farbe; c.a *= a * a
			for v in [Vector3(-b, b * 0.5, 0), Vector3(b, -b * 0.5, 0)]: _spur_netz.surface_set_color(c); _spur_netz.surface_add_vertex(p[k] + v)
		_spur_netz.surface_end()
