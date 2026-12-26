class_name Kajak
extends Node3D
## Wildwasser-Kajak samt Fahrer. Bewegt wird es von spiel.gd, hier steckt Aussehen und Animation.

var schub := 0.0      ## 0..1, Fackeln brennen
var lenkung := 0.0    ## -1..1, bestimmt die Paddelseite
var _takt := 0.0
var _mat_basis: ShaderMaterial
var _paddel: Node3D
var _arme := []
var _koerper: Node3D
var _kopf: Node3D
var _flammen: Array[MeshInstance3D] = []
var _funken: CPUParticles3D
var _licht: OmniLight3D
var gischt: CPUParticles3D
var gischt_mat: StandardMaterial3D

func _m(farbe: Color, abrieb := 0.15, rau := 0.4, metall := 0.0, relief := 0.12, muster := 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = _mat_basis.duplicate()
	m.set_shader_parameter("farbe", farbe); m.set_shader_parameter("abrieb", abrieb); m.set_shader_parameter("rau", rau)
	m.set_shader_parameter("metall", metall); m.set_shader_parameter("relief", relief); m.set_shader_parameter("muster", muster)
	return m

func _kapsel(p: Node, a: Vector3, b: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var c := CapsuleMesh.new(); c.radius = r; c.height = a.distance_to(b) + 2.0 * r; c.radial_segments = 14; c.rings = 5
	var i := Formen.instanz(p, c, mat); _strecke(i, a, b); return i

func _strecke(i: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var y := (b - a).normalized(); var x := y.cross(Vector3(0.13, 0.2, 1)).normalized()
	i.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)

## Querschnitt des Rumpfs: t läuft von -1 (Bug) bis 1 (Heck). Liefert Halbbreite, Kiel, Naht, Deck.
func _spant(t: float) -> Array:
	var a := absf(t)
	var w := 0.40 * pow(maxf(0.0, 1.0 - pow(a, 2.5)), 0.72) + 0.012
	var kiel := 0.30 * pow(a, 2.7)                       # hochgezogene Enden
	var naht := kiel + 0.17 * (1.0 - 0.55 * pow(a, 3.0))
	var deck := naht + 0.17 * (1.0 - pow(a, 2.0)) + 0.035
	return [w, kiel, naht, deck]

func _schale(oben: bool) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var ix := PackedInt32Array(); var nz := 44; var nw := 16
	for j in nz + 1:
		var t := -1.0 + 2.0 * j / nz; var s := _spant(t)
		for i in nw + 1:
			var w := PI * i / nw; var c := cos(w); var h := sin(w)
			var y: float = lerpf(s[2], s[3], pow(h, 0.9)) if oben else lerpf(s[2], s[1], pow(h, 0.55))
			v.append(Vector3(signf(c) * pow(absf(c), 0.8) * s[0] * (1.0 if oben else 1.0), y, t * 1.8))
			if i < nw and j < nz:
				var q := j * (nw + 1) + i
				if oben: ix.append_array([q, q + nw + 1, q + 1, q + 1, q + nw + 1, q + nw + 2])
				else: ix.append_array([q, q + 1, q + nw + 1, q + 1, q + nw + 2, q + nw + 1])
	n.resize(v.size())
	for k in range(0, ix.size(), 3):
		var f := (v[ix[k + 2]] - v[ix[k]]).cross(v[ix[k + 1]] - v[ix[k]])
		for o in 3: n[ix[k + o]] += f
	for k in n.size(): n[k] = n[k].normalized()
	return Formen.netz(v, n, ix)

func baue(mat_basis: ShaderMaterial, mat_flagge: ShaderMaterial) -> void:
	_mat_basis = mat_basis
	var schwarz := _m(Color(0.035, 0.04, 0.045), 0.1, 0.5)
	Formen.instanz(self, _schale(true), _m(Color(0.66, 0.92, 0.04), 0.10, 0.2, 0.0, 0.06, 1.0))
	Formen.instanz(self, _schale(false), _m(Color(0.03, 0.20, 0.55), 0.25, 0.25, 0.0, 0.1))
	var naht := []
	for i in 80:
		var w := TAU * i / 80; var t := -cos(w); var s := _spant(t)
		naht.append(Vector3(signf(sin(w)) * s[0] * 1.01, s[2], t * 1.8))
	Formen.instanz(self, Formen.ring(naht, 0.016, 6, true), schwarz)
	# Luke mit Spritzdecke
	var rand := []; var decke := []; var dr := []
	for i in 36:
		var w := TAU * i / 36; rand.append(Vector3(cos(w) * 0.265, 0.385 - 0.03 * absf(sin(w)), 0.12 + sin(w) * 0.46))
	Formen.instanz(self, Formen.ring(rand, 0.026, 8, true), schwarz)
	for k in [[0.33, 0.27], [0.40, 0.26], [0.455, 0.19], [0.56, 0.165]]: decke.append(Vector3(0, k[0], 0.12)); dr.append(k[1])
	var de := Formen.instanz(self, Formen.ring(decke, dr, 24), _m(Color(0.07, 0.08, 0.10), 0.1, 0.7)); de.scale = Vector3(1, 1, 1.55); de.position.z = -0.066
	for t in [-0.93, 0.93]:   # Griffschlaufen
		var s := _spant(t); _kapsel(self, Vector3(-0.05, s[3] + 0.035, t * 1.8), Vector3(0.05, s[3] + 0.035, t * 1.8), 0.018, schwarz)
	# Fahne am Heck
	var mast := Vector3(-0.10, 0.36, 1.42)
	_kapsel(self, mast, mast + Vector3(-0.12, 0.92, 0.12), 0.012, schwarz)
	var tuch := Formen.flaeche(1, 1, 18, 8); var arr := tuch.surface_get_arrays(0); var vv: PackedVector3Array = arr[0]
	for i in vv.size(): vv[i] = Vector3(-(vv[i].x + 0.5) * 0.50, -(vv[i].z) * 0.32, (vv[i].x + 0.5) * 0.30)
	var fm := Formen.instanz(self, Formen.netz(vv, arr[1], arr[12], null, arr[4]), mat_flagge, mast + Vector3(-0.11, 0.74, 0.10)); fm.extra_cull_margin = 0.5

	# Fahrer
	_koerper = Node3D.new(); _koerper.position = Vector3(0, 0.46, 0.14); add_child(_koerper)
	var weste := _m(Color(0.90, 0.10, 0.03), 0.06, 0.6); var jacke := _m(Color(0.05, 0.16, 0.38), 0.08, 0.6); var haut := _m(Color(0.62, 0.38, 0.25), 0.02, 0.5)
	var helm := _m(Color(0.95, 0.94, 0.90), 0.08, 0.15); var hell := _m(Color(0.85, 0.95, 0.10), 0.05, 0.5); hell.set_shader_parameter("leuchten", 0.25)
	Formen.instanz(_koerper, Formen.ring([Vector3(0, -0.06, 0), Vector3(0, 0.1, 0), Vector3(0, 0.30, 0), Vector3(0, 0.45, 0), Vector3(0, 0.53, 0)], [0.15, 0.16, 0.185, 0.17, 0.07], 18), jacke).scale = Vector3(1.15, 1, 0.8)
	Formen.instanz(_koerper, Formen.ring([Vector3(0, 0.05, 0), Vector3(0, 0.08, 0), Vector3(0, 0.24, 0), Vector3(0, 0.42, 0), Vector3(0, 0.47, 0)], [0.17, 0.205, 0.225, 0.205, 0.14], 20), weste).scale = Vector3(1.12, 1, 0.84)
	Formen.instanz(_koerper, Formen.ring([Vector3(0, 0.13, 0), Vector3(0, 0.165, 0)], 0.224, 20), schwarz).scale = Vector3(1.12, 1, 0.84)
	for x in [-0.09, 0.09]: Formen.instanz(_koerper, Formen.kasten(Vector3(0.045, 0.24, 0.03), 0.012), hell, Vector3(x, 0.31, 0.18))
	_kopf = Node3D.new(); _kopf.position = Vector3(0, 0.54, -0.02); _koerper.add_child(_kopf)
	_kapsel(_kopf, Vector3.ZERO, Vector3(0, 0.08, 0), 0.055, haut); _kapsel(_kopf, Vector3(0, 0.14, -0.01), Vector3(0, 0.18, -0.01), 0.095, haut)
	Formen.instanz(_kopf, Formen.ring([Vector3(0, 0.12, 0.012), Vector3(0, 0.15, 0.01), Vector3(0, 0.21, 0.005), Vector3(0, 0.265, 0), Vector3(0, 0.30, 0), Vector3(0, 0.315, 0)], [0.115, 0.13, 0.132, 0.108, 0.06, 0.006], 24), helm).scale = Vector3(1, 1, 1.12)
	var streif := []
	for i in 15: var w := -0.1 + (PI + 0.2) * i / 14; streif.append(Vector3(0, 0.185 + sin(w) * 0.132, 0.005 - cos(w) * 0.148))
	Formen.instanz(_kopf, Formen.ring(streif, 0.022, 8), _m(Color(0.90, 0.10, 0.03), 0.05, 0.25))
	Formen.instanz(_kopf, Formen.kasten(Vector3(0.21, 0.018, 0.10), 0.008), schwarz, Vector3(0, 0.20, -0.16), Vector3(-0.12, 0, 0))

	# Doppelpaddel
	_paddel = Node3D.new(); add_child(_paddel)
	_kapsel(_paddel, Vector3(-0.98, 0, 0), Vector3(0.98, 0, 0), 0.017, schwarz)
	for x in [-1.0, 1.0]:
		var bl := Formen.instanz(_paddel, Formen.ring([Vector3(-0.23, 0, 0), Vector3(-0.17, 0, 0), Vector3(0.0, 0, 0), Vector3(0.17, 0, 0), Vector3(0.225, 0, 0)], [0.02, 0.075, 0.112, 0.105, 0.05], 16), _m(Color(0.98, 0.34, 0.02), 0.08, 0.3), Vector3(x * 1.10, 0, 0), Vector3(0.25 * x, 0, 0 if x > 0 else PI))
		bl.scale = Vector3(1, 1, 0.13)
		_arme.append([_kapsel(self, Vector3.ZERO, Vector3(0, 0.27, 0), 0.056, jacke), _kapsel(self, Vector3.ZERO, Vector3(0, 0.26, 0), 0.044, jacke), _kapsel(self, Vector3.ZERO, Vector3(0, 0.03, 0), 0.044, haut)])

	# Signalfackeln am Heck
	var glut := StandardMaterial3D.new(); glut.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; glut.albedo_color = Color(4.0, 1.5, 0.45)
	for x in [-0.13, 0.13]:
		_kapsel(self, Vector3(x, 0.47, 1.05), Vector3(x, 0.52, 1.55), 0.035, _m(Color(0.75, 0.75, 0.78), 0.1, 0.25, 0.8))
		var fl := Formen.instanz(self, Formen.ring([Vector3.ZERO, Vector3(0, 0, 0.15), Vector3(0, 0, 0.45), Vector3(0, 0, 1.1)], [0.035, 0.085, 0.06, 0.004], 12), glut, Vector3(x, 0.52, 1.58))
		fl.visible = false; fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _flammen.append(fl)
	_licht = OmniLight3D.new(); _licht.position = Vector3(0, 1.0, 2.0); _licht.light_color = Color(1, 0.45, 0.15); _licht.omni_range = 7.0; _licht.light_energy = 0.0; add_child(_licht)
	_funken = _partikel(46, 0.55, 0.026, glut); _funken.position = Vector3(0, 0.55, 1.8); _funken.direction = Vector3(0, 0.25, 1); _funken.spread = 16; _funken.initial_velocity_min = 3; _funken.initial_velocity_max = 8

	# Gischt am Bug
	gischt_mat = StandardMaterial3D.new(); gischt_mat.albedo_color = Color(0.95, 0.95, 0.92, 0.45); gischt_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gischt_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; gischt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gischt_mat.vertex_color_use_as_albedo = true
	var g := Gradient.new(); g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)]); g.offsets = PackedFloat32Array([0, 0.3, 1])
	var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5); gt.width = 48; gt.height = 48
	gischt_mat.albedo_texture = gt
	gischt = _partikel(110, 0.55, 0.34, gischt_mat, true); gischt.position = Vector3(0, 0.2, -1.1); gischt.direction = Vector3(0, 1, 0.1); gischt.spread = 70; gischt.initial_velocity_min = 1.8; gischt.initial_velocity_max = 5.0
	gischt.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; gischt.emission_box_extents = Vector3(0.45, 0.05, 0.7)

func _partikel(n: int, leben: float, gr: float, mat: Material, quad := false) -> CPUParticles3D:
	var c := CPUParticles3D.new(); c.amount = n; c.lifetime = leben; c.emitting = false; c.gravity = Vector3(0, -9, 0); c.layers = 2
	if quad: var q := QuadMesh.new(); q.size = Vector2.ONE * gr; q.material = mat; c.mesh = q
	else: var b := SphereMesh.new(); b.radius = gr * 0.5; b.height = gr; b.radial_segments = 6; b.rings = 3; b.material = mat; c.mesh = b
	c.scale_amount_min = 0.5; c.scale_amount_max = 1.6; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(c); return c

func animiere(dt: float, tempo: float, luft: bool) -> void:
	_takt += dt * (5.0 + tempo * 0.16) * (0.12 if luft else 1.0)
	var zug := sin(_takt)                       # >0: rechtes Blatt im Wasser
	zug = clampf(zug + lenkung * -0.7, -1.0, 1.0)
	var vor := cos(_takt)
	var ziel_rot := Vector3(0.0, -signf(zug) * vor * 0.42 * minf(1.0, absf(zug) * 2.0 + 0.3), -zug * 0.62)
	var ziel_pos := Vector3(0, 0.80 + 0.04 * absf(zug), -0.32)
	if luft: ziel_rot = Vector3(0, 0, 0.12 * sin(_takt)); ziel_pos = Vector3(0, 1.20, -0.22)
	var g := 1.0 - exp(-dt * 16.0)
	_paddel.rotation = _paddel.rotation.lerp(ziel_rot, g); _paddel.position = _paddel.position.lerp(ziel_pos, g)
	_koerper.rotation = Vector3(-0.16 - 0.04 * absf(zug), _paddel.rotation.y * 0.55, -lenkung * 0.20 + _paddel.rotation.z * 0.10)
	_kopf.rotation = Vector3(0.08, -lenkung * 0.4 - _koerper.rotation.y * 0.8, lenkung * 0.12)
	for i in 2:
		var x := -1.0 if i == 0 else 1.0
		var hand: Vector3 = _paddel.transform * Vector3(x * 0.33, 0, 0); var schulter := _koerper.transform * Vector3(x * 0.215, 0.42, -0.01)
		var weg := hand - schulter; var l := minf(weg.length(), 0.56); var beuge := sqrt(maxf(0.0, 0.29 * 0.29 - l * l * 0.25))
		var ell := (schulter + hand) * 0.5 + Vector3(x * 0.8, -0.7, 0.25).normalized() * beuge
		_strecke(_arme[i][0], schulter, ell); _strecke(_arme[i][1], ell, hand); _strecke(_arme[i][2], hand - Vector3(0.02, 0, 0), hand + Vector3(0.02, 0, 0))
	var an := schub > 0.02
	for f in _flammen: f.visible = an; f.scale = Vector3.ONE * (0.5 + schub * (0.8 + randf() * 0.45))
	_funken.emitting = an; _licht.light_energy = schub * (2.2 + randf() * 0.8)

## Fasst das Kajak für Gegner zu zwei Netzen zusammen (Rumpf, Oberkörper), das spart Zeichenaufrufe.
func fasse_zusammen() -> Array:
	var oben: Array[Node] = [_koerper, _paddel]
	for a in _arme: oben.append_array(a)
	var st := [SurfaceTool.new(), SurfaceTool.new()]
	for x in st: x.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sammle(self, Transform3D.IDENTITY, 0, oben, st)
	return [st[0].commit(), st[1].commit()]

func _sammle(k: Node, t: Transform3D, ziel: int, oben: Array[Node], st: Array) -> void:
	for c in k.get_children():
		if not c is Node3D or c is CPUParticles3D or c is Light3D or (c is MeshInstance3D and _flammen.has(c)): continue
		var z := 1 if c in oben else ziel; var tt: Transform3D = t * c.transform
		if c is MeshInstance3D:
			var m := c.material_override as ShaderMaterial
			if m == null or m.shader != _mat_basis.shader: continue
			var f: Color = m.get_shader_parameter("farbe"); f = f.srgb_to_linear(); f.a = 1.0 if m.get_shader_parameter("muster") else 0.0
			var a: Array = c.mesh.surface_get_arrays(0); var nb := tt.basis.inverse().transposed(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for i in ix: st[z].set_color(f); st[z].set_normal((nb * n[i]).normalized()); st[z].add_vertex(tt * v[i])
		_sammle(c, tt, z, oben, st)

## Tauscht Deck- und Westenfarbe in einem zusammengefassten Netz
static func faerbe(m: ArrayMesh, neu: Color) -> ArrayMesh:
	var a := m.surface_get_arrays(0); var f: PackedColorArray = a[Mesh.ARRAY_COLOR]; var l := neu.srgb_to_linear()
	var weste := Color(0.90, 0.10, 0.03).srgb_to_linear()
	for i in f.size():
		if f[i].a > 0.5: f[i] = Color(l, 1.0)
		elif absf(f[i].r - weste.r) < 0.02 and absf(f[i].g - weste.g) < 0.02: f[i] = Color(l, 0.0)
	a[Mesh.ARRAY_COLOR] = f; var g := ArrayMesh.new(); g.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return g
