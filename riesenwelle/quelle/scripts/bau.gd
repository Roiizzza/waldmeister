class_name Bau
## Baukasten: alle Modelle entstehen hier aus gefasten Kisten, Rohren und Stämmen.

static var _stoffe := {}
static var _netze := {}
static var hoch := true      # "Schnell" baut nur einfache Baeume

static func tex(n: String) -> ImageTexture:
	var k := "tex_" + n
	if not _stoffe.has(k):
		var im: Image = (load("res://assets/tex/%s.png" % n) as Texture2D).get_image()
		if im.is_compressed():
			im.decompress()
		im.generate_mipmaps(n.ends_with("_n"))
		_stoffe[k] = ImageTexture.create_from_image(im)
	return _stoffe[k]

## Material mit Textur, aus drei Richtungen aufgebracht (braucht keine UVs)
static func muster(farbe: Color, bild: String, kachel: float, rau := 0.8, metall := 0.0, relief := true) -> StandardMaterial3D:
	var k := "m%s%s%s%s%s" % [farbe, bild, kachel, rau, metall]
	if not _stoffe.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = farbe
		m.albedo_texture = tex(bild)
		if relief and bild in ["lack", "stoff", "fels", "schuppen", "schotter", "boden", "rinde"]:
			m.normal_enabled = true
			m.normal_texture = tex(bild + "_n")
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE / kachel
		m.roughness = rau
		m.metallic = metall
		_stoffe[k] = m
	return _stoffe[k]

static func stoff(farbe: Color, rau := 0.6, metall := 0.0) -> StandardMaterial3D:
	if metall >= 0.7:
		return muster(farbe.lightened(0.12), "stahl", 1.3, rau, metall)
	if metall >= 0.2:
		return muster(farbe, "lack", 2.6, rau, metall)
	return muster(farbe.lightened(0.04), "stoff", 0.45, rau, metall)

static func lack(farbe: Color) -> StandardMaterial3D:
	return stoff(farbe, 0.32, 0.25)

static func stahl() -> StandardMaterial3D:
	return stoff(Color(0.32, 0.33, 0.35), 0.35, 0.8)

static func dunkel() -> StandardMaterial3D:
	return stoff(Color(0.045, 0.045, 0.05), 0.65)

static func glas() -> StandardMaterial3D:
	if not _stoffe.has("glas"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.16, 0.27, 0.36)
		m.roughness = 0.05
		m.metallic = 0.85
		_stoffe["glas"] = m
	return _stoffe["glas"]

static func teil(eltern: Node3D, netz: Mesh, m: Material, ort: Vector3, dreh := Vector3.ZERO) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = netz
	i.material_override = m
	i.position = ort
	i.rotation = dreh
	eltern.add_child(i)
	return i

static func knoten(eltern: Node3D, ort := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = ort
	eltern.add_child(n)
	return n

## Kiste mit gefasten Kanten, damit nichts wie Bauklötze aussieht
static func fasnetz(g: Vector3, f := 0.08) -> ArrayMesh:
	var k := "f%s%s" % [g, f]
	if _netze.has(k):
		return _netze[k]
	f = minf(f, minf(g.x, minf(g.y, g.z)) * 0.3)
	var h := g / 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var ecke := func(sx: int, sy: int, sz: int, achse: int) -> Vector3:
		var p := Vector3(sx * (h.x - f), sy * (h.y - f), sz * (h.z - f))
		p[achse] = [sx, sy, sz][achse] * h[achse]
		return p
	var viereck := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3):
		var n := (b - a).cross(c - a)
		var liste := [a, b, c, a, c, d]
		if n.dot(a + c) > 0.0:
			liste = [a, c, b, a, d, c]
		for p in liste:
			st.add_vertex(p)
	for s in [-1, 1]:
		viereck.call(ecke.call(s, -1, -1, 0), ecke.call(s, 1, -1, 0), ecke.call(s, 1, 1, 0), ecke.call(s, -1, 1, 0))
		viereck.call(ecke.call(-1, s, -1, 1), ecke.call(1, s, -1, 1), ecke.call(1, s, 1, 1), ecke.call(-1, s, 1, 1))
		viereck.call(ecke.call(-1, -1, s, 2), ecke.call(1, -1, s, 2), ecke.call(1, 1, s, 2), ecke.call(-1, 1, s, 2))
	for a in [-1, 1]:
		for b in [-1, 1]:
			viereck.call(ecke.call(a, b, -1, 0), ecke.call(a, b, 1, 0), ecke.call(a, b, 1, 1), ecke.call(a, b, -1, 1))
			viereck.call(ecke.call(a, -1, b, 0), ecke.call(a, 1, b, 0), ecke.call(a, 1, b, 2), ecke.call(a, -1, b, 2))
			viereck.call(ecke.call(-1, a, b, 1), ecke.call(1, a, b, 1), ecke.call(1, a, b, 2), ecke.call(-1, a, b, 2))
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			for sz in [-1, 1]:
				var a: Vector3 = ecke.call(sx, sy, sz, 0)
				var b: Vector3 = ecke.call(sx, sy, sz, 1)
				var c: Vector3 = ecke.call(sx, sy, sz, 2)
				var liste := [a, b, c] if (b - a).cross(c - a).dot(a) < 0.0 else [a, c, b]
				for p in liste:
					st.add_vertex(p)
	st.generate_normals()
	_netze[k] = st.commit()
	return _netze[k]

static func kiste(eltern: Node3D, g: Vector3, m: Material, ort: Vector3, dreh := Vector3.ZERO, fase := 0.08) -> MeshInstance3D:
	return teil(eltern, fasnetz(g, fase), m, ort, dreh)

static func zylinder(r: float, h: float, ecken := 16, r2 := -1.0) -> CylinderMesh:
	var z := CylinderMesh.new()
	z.top_radius = r if r2 < 0.0 else r2
	z.bottom_radius = r
	z.height = h
	z.radial_segments = ecken
	z.rings = 1
	return z

static func kugel(r: float) -> SphereMesh:
	var k := SphereMesh.new()
	k.radius = r
	k.height = r * 2.0
	k.radial_segments = 14
	k.rings = 8
	return k

## Basis, deren Y-Achse in Richtung d zeigt
static func richtung(d: Vector3) -> Basis:
	var y := d.normalized()
	var hilf := Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK
	var z := hilf.cross(y).normalized()
	return Basis(y.cross(z), y, z)

static func rohr(eltern: Node3D, a: Vector3, b: Vector3, r: float, m: Material, ecken := 10) -> MeshInstance3D:
	var i := teil(eltern, zylinder(r, 1.0, ecken), m, Vector3.ZERO)
	spanne(i, a, b)
	return i

## verschiebt ein Einheitsrohr (Länge 1) zwischen zwei Punkte – für Seile
static func spanne(i: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var l := maxf(0.001, d.length())
	var basis_ := richtung(d / l)
	basis_.y *= l
	i.transform = Transform3D(basis_, (a + b) * 0.5)

static func seil(eltern: Node3D, r := 0.05) -> MeshInstance3D:
	return teil(eltern, zylinder(r, 1.0, 6), stoff(Color(0.13, 0.12, 0.11), 0.4, 0.6), Vector3.ZERO)

static func rinde(r := 0.5, laenge := 14.0, farbe := Color.WHITE) -> StandardMaterial3D:
	var um := maxf(1.0, roundf(TAU * r / 1.3))
	var lang := maxf(0.5, snappedf(laenge / 1.6, 0.5))
	var k := "rinde%s%s%s" % [um, lang, farbe]
	if not _stoffe.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = farbe
		m.albedo_texture = tex("rinde")
		m.normal_enabled = true
		m.normal_texture = tex("rinde_n")
		m.normal_scale = 1.4
		# die Mantelflaeche eines Zylinders nutzt nur die obere Haelfte (v 0..0,5)
		m.uv1_scale = Vector3(um, lang * 2.0, 1)
		m.roughness = 0.95
		_stoffe[k] = m
	return _stoffe[k]

static func rausch(freq: float, normal: bool, saat: int, gr := Vector2(256, 256)) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.frequency = freq
	n.seed = saat
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = int(gr.x)
	t.height = int(gr.y)
	t.seamless = true
	t.noise = n
	t.as_normal_map = normal
	t.bump_strength = 7.0
	return t

## Schnittflaeche mit Jahresringen, Blickrichtung +Y
static func stirn(eltern: Node3D, r: float, ort: Vector3, dreh := Vector3.ZERO) -> MeshInstance3D:
	if not _netze.has("stirn"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 18:
			for w in [-1.0, TAU * i / 18.0, TAU * (i + 1) / 18.0]:
				var p := Vector3.ZERO if w < 0.0 else Vector3(cos(w), 0, sin(w))
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(0.5 + p.x * 0.47, 0.5 + p.z * 0.47))
				st.add_vertex(p)
		_netze["stirn"] = st.commit()
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex("stirn")
		m.roughness = 0.85
		_stoffe["stirn"] = m
	var mi := teil(eltern, _netze["stirn"], _stoffe["stirn"], ort, dreh)
	mi.scale = Vector3(r, 1, r)
	return mi

## Stamm entlang der X-Achse
static func stamm(eltern: Node3D, laenge: float, r: float, ort := Vector3.ZERO) -> Node3D:
	var n := knoten(eltern, ort)
	teil(n, zylinder(r, laenge, 18, r * 0.9), rinde(r, laenge), Vector3.ZERO, Vector3(0, 0, -PI / 2))
	stirn(n, r * 0.9, Vector3(laenge / 2.0 + 0.005, 0, 0), Vector3(0, 0, -PI / 2))
	stirn(n, r, Vector3(-laenge / 2.0 - 0.005, 0, 0), Vector3(0, 0, PI / 2))
	# Aststummel
	for i in 3:
		var w := 2.1 * i + laenge
		var p := Vector3((i - 1) * laenge * 0.28, cos(w) * r * 0.85, sin(w) * r * 0.85)
		rohr(n, p, p + Vector3(0.12, cos(w) * r * 0.55, sin(w) * r * 0.55), r * 0.17, rinde(0.1, 0.5), 6)
	return n

static func _nadelstoff() -> StandardMaterial3D:
	return _karte("zweig", 0.42)

## Material fuer Blatt- und Nadelkarten mit Ausschnitt
static func _karte(bild: String, schwelle := 0.45) -> StandardMaterial3D:
	var k := "karte_" + bild
	if not _stoffe.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex(bild)
		if bild == "farn":
			m.albedo_color = Color(0.68, 0.7, 0.6)
		elif bild == "buschel":
			m.albedo_color = Color(0.8, 0.82, 0.7)
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = schwelle
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.9
		m.backlight_enabled = true
		m.backlight = Color(0.12, 0.16, 0.06)
		_stoffe[k] = m
	return _stoffe[k]

## Nadelbaum: Stamm plus haengende Zweigkarten in Etagen
static func tanne_netz(fein := true) -> ArrayMesh:
	var k := "tanne%s" % fein
	if _netze.has(k):
		return _netze[k]
	var netz := ArrayMesh.new()
	var holz := SurfaceTool.new()
	holz.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seiten := 8 if fein else 5
	for j in seiten:
		var ecken := []
		for i in [j, j + 1]:
			var w: float = TAU * i / seiten
			var d := Vector3(cos(w), 0, sin(w))
			ecken.append([d, d * 0.26, d * 0.04 + Vector3(0, 8.2, 0), float(i) / seiten])
		for q in [[0, 1], [1, 1], [0, 2], [0, 2], [1, 1], [1, 2]]:
			var e: Array = ecken[q[0]]
			holz.set_normal(e[0])
			holz.set_uv(Vector2(e[3], 0.0 if q[1] == 1 else 0.5))
			holz.add_vertex(e[q[1]])
	holz.commit(netz)
	netz.surface_set_material(0, rinde(0.26, 8.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := RandomNumberGenerator.new()
	z.seed = 77
	var etagen := 10 if fein else 6
	var zweige := 7 if fein else 5
	for e in etagen:
		var t := float(e) / etagen
		var y := 1.5 + t * 6.6
		var lang := 2.45 * (1.0 - t) + 0.45
		for j in zweige:
			var w := TAU * j / zweige + e * 2.4 + z.randf_range(-0.25, 0.25)
			var d := Vector3(cos(w), 0, sin(w))
			var q := Vector3(-d.z, 0, d.x)
			var l := lang * z.randf_range(0.85, 1.12)
			var breit := l * (0.46 if fein else 0.55)
			var punkte := [[0.0, 0.35], [0.55, 0.12], [1.0, -0.32]] if fein else [[0.0, 0.35], [1.0, -0.25]]
			var hell := 0.62 + t * 0.45 + z.randf_range(-0.08, 0.08)
			for i in punkte.size() - 1:
				var v := []
				for pt in [punkte[i], punkte[i + 1]]:
					var mitte: Vector3 = d * l * pt[0] + Vector3(0, y + l * 0.22 * pt[1] * 2.0, 0)
					var tief: float = hell * (0.55 + 0.45 * pt[0])
					v.append([mitte - q * breit - Vector3(0, breit * 0.25, 0), Vector2(pt[0], 0.0), tief])
					v.append([mitte + q * breit - Vector3(0, breit * 0.25, 0), Vector2(pt[0], 1.0), tief])
				for idx in [0, 1, 2, 2, 1, 3]:
					st.set_normal((d * 0.5 + Vector3.UP).normalized())
					st.set_color(Color(v[idx][2], v[idx][2], v[idx][2]))
					st.set_uv(v[idx][1])
					st.add_vertex(v[idx][0])
	# Wipfel
	for j in 3:
		var w := PI * j / 3.0
		var q := Vector3(cos(w), 0, sin(w)) * 0.5
		var v := [[Vector3(0, 7.6, 0) - q, Vector2(0, 0)], [Vector3(0, 7.6, 0) + q, Vector2(0, 1)], [Vector3(0, 9.3, 0), Vector2(1, 0.5)]]
		for x in v:
			st.set_normal(Vector3.UP)
			st.set_color(Color.WHITE)
			st.set_uv(x[1])
			st.add_vertex(x[0])
	st.commit(netz)
	var nadel := ShaderMaterial.new()
	nadel.shader = preload("res://shader/nadeln.gdshader")
	nadel.set_shader_parameter("bild", tex("zweig"))
	netz.surface_set_material(1, nadel)
	_netze[k] = netz
	return netz

static func _streue(eltern: Node3D, netz: Mesh, orte: Array, z: RandomNumberGenerator, gmin: float, gmax: float, schatten: bool, material: Material = null, kippen := 0.0) -> void:
	if orte.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = netz
	mm.instance_count = orte.size()
	for i in orte.size():
		var g := z.randf_range(gmin, gmax)
		var b := Basis(Vector3.UP, z.randf() * TAU) * Basis(Vector3.RIGHT, z.randf_range(-kippen, kippen))
		mm.set_instance_transform(i, Transform3D(b.scaled(Vector3(g, g * z.randf_range(0.85, 1.25), g)), orte[i]))
		var t := z.randf_range(0.78, 1.15)
		mm.set_instance_color(i, Color(t * z.randf_range(0.92, 1.08), t, t * z.randf_range(0.85, 1.0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if material:
		mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if schatten else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eltern.add_child(mi)

## Wald: orte = Array[Vector3]; "nah" entscheidet, welche Baeume fein gebaut werden
static func wald(eltern: Node3D, orte: Array, saat := 1, gmin := 0.8, gmax := 1.5, nah := Callable()) -> void:
	var z := RandomNumberGenerator.new()
	z.seed = saat
	var fein := []
	var grob := []
	for o in orte:
		if hoch and (not nah.is_valid() or nah.call(o)):
			fein.append(o)
		else:
			grob.append(o)
	_streue(eltern, tanne_netz(true), fein, z, gmin, gmax, true)
	_streue(eltern, tanne_netz(false), grob, z, gmin, gmax, false)

## Grasbueschel und Farne: gekreuzte Karten
static func pflanze_netz(bild: String, breit: float, hoch: float) -> ArrayMesh:
	var k := "pflanze" + bild
	if not _netze.has(k):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in 3:
			var w := PI * j / 3.0
			var q := Vector3(cos(w), 0, sin(w)) * breit / 2.0
			var v := [[-q, Vector2(0, 1)], [q, Vector2(1, 1)], [-q + Vector3(0, hoch, 0), Vector2(0, 0)], [q + Vector3(0, hoch, 0), Vector2(1, 0)]]
			for i in [0, 2, 1, 1, 2, 3]:
				st.set_normal(Vector3.UP)
				st.set_color(Color.WHITE)
				st.set_uv(v[i][1])
				st.add_vertex(v[i][0])
		var netz := st.commit()
		netz.surface_set_material(0, _karte(bild))
		_netze[k] = netz
	return _netze[k]

static func pflanzen(eltern: Node3D, bild: String, orte: Array, breit: float, hoch: float, saat: int) -> void:
	var z := RandomNumberGenerator.new()
	z.seed = saat
	_streue(eltern, pflanze_netz(bild, breit, hoch), orte, z, 0.6, 1.35, false)

static func brocken_netz() -> ArrayMesh:
	if not _netze.has("brocken"):
		var k := SphereMesh.new()
		k.radius = 1.0
		k.height = 2.0
		k.radial_segments = 10
		k.rings = 6
		var a := k.get_mesh_arrays()
		var r := FastNoiseLite.new()
		r.seed = 4
		r.frequency = 0.9
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		for i in a[Mesh.ARRAY_INDEX]:
			var p: Vector3 = a[Mesh.ARRAY_VERTEX][i]
			p *= 1.0 + r.get_noise_3dv(p * 1.4) * 0.7
			p.y *= 0.65
			st.add_vertex(p)
		st.generate_normals()
		_netze["brocken"] = st.commit()
	return _netze["brocken"]

static func felsen(eltern: Node3D, orte: Array, gmin: float, gmax: float, saat: int) -> void:
	var z := RandomNumberGenerator.new()
	z.seed = saat
	var m := muster(Color(0.85, 0.82, 0.78), "fels", 2.2, 0.95)
	_streue(eltern, brocken_netz(), orte, z, gmin, gmax, true, m, 0.3)

static func stumpf(eltern: Node3D, ort: Vector3, r: float, h := 0.6) -> void:
	teil(eltern, zylinder(r * 1.15, h, 14, r), rinde(r, h), ort + Vector3(0, h / 2.0, 0))
	stirn(eltern, r, ort + Vector3(0, h + 0.008, 0))
	for i in 4:
		var w := TAU * i / 4 + r * 9.0
		var d := Vector3(cos(w), 0, sin(w))
		rohr(eltern, ort + d * r * 0.8 + Vector3(0, h * 0.35, 0), ort + d * r * 1.9 + Vector3(0, 0.02, 0), r * 0.2, rinde(0.1, 0.5), 6)

## Fasst alle festen Einzelteile eines Knotens je Material zu einem Netz zusammen
static func verschmelze(n: Node3D) -> void:
	var gruppen := {}
	for c in n.get_children():
		if c is MeshInstance3D and c.material_override != null and c.get_child_count() == 0:
			if not gruppen.has(c.material_override):
				gruppen[c.material_override] = []
			gruppen[c.material_override].append(c)
	for m in gruppen:
		var liste: Array = gruppen[m]
		if liste.size() < 2:
			continue
		var orte := PackedVector3Array()
		var normalen := PackedVector3Array()
		var uvs := PackedVector2Array()
		var folge := PackedInt32Array()
		for c in liste:
			var a: Array = c.mesh.surface_get_arrays(0)
			var t: Transform3D = c.transform
			var nb := t.basis.inverse().transposed()
			var ab := orte.size()
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for i in v.size():
				orte.append(t * v[i])
				normalen.append((nb * a[Mesh.ARRAY_NORMAL][i]).normalized())
				uvs.append(a[Mesh.ARRAY_TEX_UV][i] if a[Mesh.ARRAY_TEX_UV] != null else Vector2.ZERO)
			if a[Mesh.ARRAY_INDEX] != null and a[Mesh.ARRAY_INDEX].size() > 0:
				for i in a[Mesh.ARRAY_INDEX]:
					folge.append(ab + i)
			else:
				for i in v.size():
					folge.append(ab + i)
			c.free()
		var daten := []
		daten.resize(Mesh.ARRAY_MAX)
		daten[Mesh.ARRAY_VERTEX] = orte
		daten[Mesh.ARRAY_NORMAL] = normalen
		daten[Mesh.ARRAY_TEX_UV] = uvs
		daten[Mesh.ARRAY_INDEX] = folge
		var netz := ArrayMesh.new()
		netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, daten)
		teil(n, netz, m, Vector3.ZERO)

static func kapsel(eltern: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> MeshInstance3D:
	var k := CapsuleMesh.new()
	k.radius = r
	k.height = a.distance_to(b) + r * 1.7
	k.radial_segments = 12
	k.rings = 4
	var i := teil(eltern, k, m, (a + b) * 0.5)
	i.basis = richtung(b - a)
	return i

static func ball(eltern: Node3D, r: float, m: Material, ort: Vector3, masse := Vector3.ONE) -> MeshInstance3D:
	var i := teil(eltern, kugel(r), m, ort)
	i.scale = masse
	return i

static var _nummer := 0

## Waldarbeiter mit Gelenken, Gesicht, Helm mit Gehoerschutz. Ursprung an den Fuessen, Blick nach -Z.
static func arbeiter(eltern: Node3D, ort: Vector3, weste := Color(0.95, 0.42, 0.05), helm := Color(0.95, 0.8, 0.1)) -> Node3D:
	var n := knoten(eltern, ort)
	var nr := _nummer
	_nummer += 1
	var haut := muster([Color(0.78, 0.54, 0.40), Color(0.66, 0.44, 0.31), Color(0.50, 0.32, 0.22), Color(0.82, 0.60, 0.46)][nr % 4], "stoff", 3.0, 0.65, 0.0, false)
	var bart := stoff([Color(0.16, 0.09, 0.04), Color(0.45, 0.28, 0.12), Color(0.55, 0.55, 0.54), Color(0.07, 0.05, 0.04)][(nr * 3 + 1) % 4], 0.95)
	var hemd := stoff([Color(0.42, 0.07, 0.05), Color(0.08, 0.16, 0.3), Color(0.1, 0.24, 0.13), Color(0.3, 0.3, 0.32)][nr % 4], 0.9)
	var hose := stoff(Color(0.1, 0.12, 0.17), 0.85)
	var warn := stoff(weste, 0.7)
	var reflex := muster(Color(0.86, 0.9, 0.92), "stahl", 0.5, 0.25, 0.4)
	var leder := stoff(Color(0.24, 0.13, 0.05), 0.6)
	var sohle := dunkel()
	var handschuh := stoff(Color(0.72, 0.56, 0.22), 0.8)
	var beine := []
	var knie := []
	var arme := []
	var ellbogen := []
	for s in [-1.0, 1.0]:
		var b := knoten(n, Vector3(s * 0.12, 0.93, 0))
		kapsel(b, Vector3.ZERO, Vector3(0, -0.4, 0), 0.108, hose)
		kiste(b, Vector3(0.14, 0.3, 0.05), warn, Vector3(0, -0.2, -0.1), Vector3.ZERO, 0.02)
		var k := knoten(b, Vector3(0, -0.42, 0))
		kapsel(k, Vector3.ZERO, Vector3(0, -0.34, 0), 0.088, hose)
		rohr(k, Vector3(0, -0.27, 0), Vector3(0, -0.43, 0), 0.098, leder, 12)
		kapsel(k, Vector3(0, -0.445, 0.02), Vector3(0, -0.45, -0.13), 0.085, leder)
		kiste(k, Vector3(0.19, 0.05, 0.34), sohle, Vector3(0, -0.5, -0.055), Vector3.ZERO, 0.025)
		var a := knoten(n, Vector3(s * 0.3, 1.47, 0))
		ball(a, 0.105, hemd, Vector3.ZERO)
		kapsel(a, Vector3.ZERO, Vector3(s * 0.04, -0.27, 0), 0.077, hemd)
		var e := knoten(a, Vector3(s * 0.04, -0.29, 0))
		kapsel(e, Vector3.ZERO, Vector3(0, -0.22, 0), 0.066, hemd)
		rohr(e, Vector3(0, -0.2, 0), Vector3(0, -0.27, 0), 0.066, handschuh, 10)
		ball(e, 0.065, handschuh, Vector3(0, -0.32, 0), Vector3(0.8, 1.2, 1.0))
		kapsel(e, Vector3(-s * 0.03, -0.28, -0.04), Vector3(-s * 0.035, -0.34, -0.065), 0.024, handschuh)
		for q in [b, k, a, e]:
			verschmelze(q)
		beine.append(b)
		knie.append(k)
		arme.append(a)
		ellbogen.append(e)
	var rumpf := knoten(n)
	# Huefte, Guertel mit Taschen
	teil(rumpf, zylinder(0.19, 0.2, 14, 0.18), hose, Vector3(0, 0.96, 0)).scale.z = 0.75
	teil(rumpf, zylinder(0.2, 0.07, 14), leder, Vector3(0, 1.06, 0)).scale.z = 0.76
	for s in [-1.0, 1.0]:
		kiste(rumpf, Vector3(0.11, 0.13, 0.08), leder, Vector3(s * 0.17, 1.0, -0.11), Vector3(0, s * 0.5, 0), 0.025)
	kiste(rumpf, Vector3(0.06, 0.05, 0.02), stahl(), Vector3(0, 1.06, -0.155), Vector3.ZERO, 0.008)
	# Oberkoerper: Hemd, Warnweste, Reflexstreifen, Funkgeraet
	teil(rumpf, zylinder(0.19, 0.46, 16, 0.265), warn, Vector3(0, 1.31, 0)).scale.z = 0.66
	kapsel(rumpf, Vector3(-0.19, 1.5, 0), Vector3(0.19, 1.5, 0), 0.115, hemd).scale.z = 0.95
	for y in [1.17, 1.3]:
		teil(rumpf, zylinder(0.197 + (y - 1.08) * 0.165, 0.045, 16, 0.205 + (y - 1.08) * 0.165), reflex, Vector3(0, y, 0)).scale.z = 0.68
	for s in [-1.0, 1.0]:
		rohr(rumpf, Vector3(s * 0.12, 1.34, -0.165), Vector3(s * 0.15, 1.6, -0.085), 0.022, reflex, 8)
	rohr(rumpf, Vector3(0, 1.1, -0.152), Vector3(0, 1.52, -0.172), 0.012, sohle, 6)
	kiste(rumpf, Vector3(0.08, 0.13, 0.05), sohle, Vector3(0.13, 1.42, -0.17), Vector3.ZERO, 0.015)
	rohr(rumpf, Vector3(0.155, 1.48, -0.17), Vector3(0.155, 1.6, -0.17), 0.008, sohle, 6)
	# Kopf
	rohr(rumpf, Vector3(0, 1.55, 0), Vector3(0, 1.66, 0), 0.065, haut, 10)
	ball(rumpf, 0.13, haut, Vector3(0, 1.74, 0), Vector3(0.95, 1.08, 1.0))
	for s in [-1.0, 1.0]:
		ball(rumpf, 0.022, muster(Color(0.92, 0.9, 0.86), "stoff", 3.0, 0.4, 0.0, false), Vector3(s * 0.045, 1.755, -0.115), Vector3(1, 0.75, 0.7))
		ball(rumpf, 0.011, sohle, Vector3(s * 0.045, 1.755, -0.132))
		kapsel(rumpf, Vector3(s * 0.022, 1.785, -0.128), Vector3(s * 0.07, 1.79, -0.116), 0.01, bart)
		ball(rumpf, 0.03, haut, Vector3(s * 0.128, 1.735, 0.01), Vector3(0.5, 1.1, 0.8))
	kapsel(rumpf, Vector3(0, 1.75, -0.132), Vector3(0, 1.715, -0.148), 0.019, haut)
	kapsel(rumpf, Vector3(-0.03, 1.678, -0.118), Vector3(0.03, 1.678, -0.118), 0.009, stoff(Color(0.4, 0.17, 0.14), 0.6))
	if nr % 3 != 2:
		ball(rumpf, 0.095, bart, Vector3(0, 1.645, -0.047), Vector3(1.08, 0.72, 0.95))
		kapsel(rumpf, Vector3(-0.045, 1.695, -0.125), Vector3(0.045, 1.695, -0.125), 0.016, bart)
	# Forsthelm mit Krempe, Gehoerschutz und hochgeklapptem Visier
	var hl := lack(helm)
	var kalotte := SphereMesh.new()
	kalotte.radius = 0.158
	kalotte.height = 0.14
	kalotte.is_hemisphere = true
	kalotte.radial_segments = 16
	kalotte.rings = 6
	teil(rumpf, kalotte, hl, Vector3(0, 1.805, 0.005))
	teil(rumpf, zylinder(0.178, 0.022, 18, 0.165), hl, Vector3(0, 1.808, 0.0)).scale.z = 1.08
	kiste(rumpf, Vector3(0.035, 0.03, 0.27), hl, Vector3(0, 1.935, 0.01), Vector3.ZERO, 0.012)
	for s in [-1.0, 1.0]:
		teil(rumpf, zylinder(0.063, 0.065, 14), lack(Color(0.8, 0.12, 0.04)), Vector3(s * 0.158, 1.735, 0.01), Vector3(0, 0, PI / 2))
		rohr(rumpf, Vector3(s * 0.168, 1.79, 0.01), Vector3(s * 0.15, 1.83, 0.01), 0.012, sohle, 6)
	# Gittervisier: nur Rahmen und feine Staebe
	var draht := muster(Color(0.1, 0.1, 0.11), "stoff", 0.3, 0.4)
	var oben := Vector3(0, 1.915, -0.215)
	var unten := Vector3(0, 1.855, -0.15)
	for p in [oben, unten]:
		rohr(rumpf, p + Vector3(-0.12, 0, 0.02), p + Vector3(0.12, 0, 0.02), 0.007, draht, 5)
	for i in 9:
		var x := -0.12 + i * 0.03
		rohr(rumpf, oben + Vector3(x, 0, 0.02), unten + Vector3(x, 0, 0.02), 0.003, draht, 4)
	verschmelze(rumpf)
	n.set_meta("beine", beine)
	n.set_meta("knie", knie)
	n.set_meta("arme", arme)
	n.set_meta("ellbogen", ellbogen)
	laufe(n, 0.0, 0.0)
	return n

static func laufe(n: Node3D, phase: float, staerke: float) -> void:
	var w := sin(phase) * 0.6 * staerke
	var beine: Array = n.get_meta("beine")
	var knie: Array = n.get_meta("knie")
	var arme: Array = n.get_meta("arme")
	var ell: Array = n.get_meta("ellbogen")
	beine[0].rotation.x = w
	beine[1].rotation.x = -w
	knie[0].rotation.x = -maxf(0.0, cos(phase)) * 0.9 * staerke
	knie[1].rotation.x = -maxf(0.0, -cos(phase)) * 0.9 * staerke
	arme[0].rotation.x = -w * 0.7
	arme[1].rotation.x = w * 0.7
	for e in ell:
		e.rotation.x = 0.18 + 0.4 * staerke

## Arme und Knie in Arbeitshaltung (Saege halten)
static func halte(n: Node3D) -> void:
	for a in n.get_meta("arme"):
		a.rotation.x = 0.75
	for e in n.get_meta("ellbogen"):
		e.rotation.x = 0.7
	var beine: Array = n.get_meta("beine")
	var knie: Array = n.get_meta("knie")
	beine[0].rotation.x = 0.45
	beine[1].rotation.x = -0.1
	knie[0].rotation.x = -0.6
	knie[1].rotation.x = -0.25

## Rad mit Profilreifen, Felge und Radmuttern
static func rad(eltern: Node3D, ort: Vector3, r: float, breite: float) -> Node3D:
	var n := knoten(eltern, ort)
	var d := knoten(n)
	var gummi := muster(Color(0.07, 0.07, 0.075), "stoff", 0.25, 0.85)
	var felge := muster(Color(0.8, 0.81, 0.83), "stahl", 0.8, 0.3, 0.85)
	var aussen := signf(ort.x) if ort.x != 0.0 else 1.0
	teil(d, zylinder(r * 0.93, breite, 22), gummi, Vector3.ZERO, Vector3(0, 0, PI / 2))
	for s in [-1.0, 1.0]:
		var wulst := TorusMesh.new()
		wulst.inner_radius = r * 0.64
		wulst.outer_radius = r * 0.95
		wulst.rings = 22
		wulst.ring_segments = 8
		var t := teil(d, wulst, gummi, Vector3(s * breite * 0.36, 0, 0), Vector3(0, 0, PI / 2))
		t.scale.y = 0.55
	for i in 18:
		var w := TAU * i / 18
		for s in [-1.0, 1.0]:
			kiste(d, Vector3(breite * 0.52, r * 0.09, r * 0.19), gummi, Vector3(s * breite * 0.21, cos(w + s * 0.09) * r * 0.955, sin(w + s * 0.09) * r * 0.955), Vector3(w + s * 0.09, 0, 0), 0.012)
	teil(d, zylinder(r * 0.6, 0.04, 20), felge, Vector3(aussen * breite * 0.47, 0, 0), Vector3(0, 0, PI / 2))
	teil(d, zylinder(r * 0.48, 0.05, 20), dunkel(), Vector3(aussen * breite * 0.48, 0, 0), Vector3(0, 0, PI / 2))
	teil(d, zylinder(r * 0.2, 0.14, 14, r * 0.14), felge, Vector3(aussen * breite * 0.52, 0, 0), Vector3(0, 0, -aussen * PI / 2))
	for i in 8:
		var w := TAU * i / 8
		kiste(d, Vector3(0.035, r * 0.3, r * 0.11), felge, Vector3(aussen * breite * 0.5, cos(w) * r * 0.33, sin(w) * r * 0.33), Vector3(w, 0, 0), 0.015)
		ball(d, r * 0.045, felge, Vector3(aussen * breite * 0.55, cos(w) * r * 0.2, sin(w) * r * 0.2))
	verschmelze(d)
	n.set_meta("dreh", d)
	return n

## Holzlaster: Sattelzug mit Rungen. Fahrtrichtung -Z, Ursprung am Boden unter der Kupplung.
static func truck(eltern: Node3D, farbe: Color) -> Dictionary:
	var n := knoten(eltern)
	var zug := knoten(n)
	var auflieger_vor := knoten(n, Vector3(0, 0, 0.3))
	var l := lack(farbe)
	var chrom := stoff(Color(0.8, 0.82, 0.85), 0.2, 0.9)
	kiste(zug, Vector3(1.2, 0.32, 6.4), dunkel(), Vector3(0, 0.95, -1.9))
	kiste(zug, Vector3(2.5, 1.9, 1.9), l, Vector3(0, 2.15, -2.1), Vector3.ZERO, 0.22)
	kiste(zug, Vector3(2.1, 1.15, 1.9), l, Vector3(0, 1.72, -3.95), Vector3.ZERO, 0.3)
	kiste(zug, Vector3(2.2, 0.75, 0.06), glas(), Vector3(0, 2.6, -3.04), Vector3(-0.12, 0, 0), 0.02)
	for s in [-1.0, 1.0]:
		kiste(zug, Vector3(0.06, 0.7, 1.0), glas(), Vector3(s * 1.25, 2.55, -2.35), Vector3.ZERO, 0.02)
		kiste(zug, Vector3(0.62, 0.2, 1.5), l, Vector3(s * 1.12, 1.35, -3.95), Vector3.ZERO, 0.08)
		rohr(zug, Vector3(s * 1.1, 1.3, -1.0), Vector3(s * 1.1, 4.0, -1.0), 0.11, chrom)
		teil(zug, zylinder(0.36, 1.3, 16), chrom, Vector3(s * 0.95, 0.85, -1.8), Vector3(PI / 2, 0, 0))
		teil(zug, kugel(0.14), stoff(Color(1.0, 0.95, 0.7), 0.1), Vector3(s * 0.75, 1.5, -4.88))
	kiste(zug, Vector3(1.5, 0.85, 0.1), chrom, Vector3(0, 1.68, -4.93), Vector3.ZERO, 0.03)
	for i in 6:
		kiste(zug, Vector3(1.36, 0.04, 0.05), dunkel(), Vector3(0, 1.38 + i * 0.12, -4.99), Vector3.ZERO, 0.01)
	kiste(zug, Vector3(2.55, 0.35, 0.3), chrom, Vector3(0, 0.85, -5.0))
	var rot := stoff(Color(0.85, 0.08, 0.04), 0.25, 0.3)
	var orange := stoff(Color(1.0, 0.55, 0.05), 0.25, 0.3)
	for s in [-1.0, 1.0]:
		# Spiegel, Tuergriffe, Trittstufen, Kotfluegel, Schmutzfaenger
		rohr(zug, Vector3(s * 1.2, 2.3, -3.0), Vector3(s * 1.55, 2.5, -3.15), 0.035, chrom, 6)
		kiste(zug, Vector3(0.12, 0.55, 0.22), dunkel(), Vector3(s * 1.57, 2.5, -3.17), Vector3.ZERO, 0.04)
		kiste(zug, Vector3(0.04, 0.05, 0.22), chrom, Vector3(s * 1.27, 1.95, -1.75), Vector3.ZERO, 0.012)
		kiste(zug, Vector3(0.012, 1.35, 0.03), dunkel(), Vector3(s * 1.253, 2.1, -2.9), Vector3.ZERO, 0.004)
		kiste(zug, Vector3(0.012, 1.35, 0.03), dunkel(), Vector3(s * 1.253, 2.1, -1.65), Vector3.ZERO, 0.004)
		for y in [0.72, 1.02]:
			kiste(zug, Vector3(0.28, 0.07, 0.75), chrom, Vector3(s * 1.22, y, -2.7), Vector3.ZERO, 0.02)
		for z in [-0.35, 0.95]:
			kiste(zug, Vector3(0.55, 0.08, 1.25), dunkel(), Vector3(s * 1.12, 1.22, z), Vector3.ZERO, 0.03)
		kiste(zug, Vector3(0.55, 0.7, 0.04), dunkel(), Vector3(s * 1.12, 0.75, 1.65), Vector3.ZERO, 0.012)
		ball(zug, 0.09, orange, Vector3(s * 1.12, 1.45, -4.62))
		for x in [0.35, 0.8]:
			ball(zug, 0.055, orange, Vector3(s * x, 3.13, -3.0))
		rohr(zug, Vector3(s * 1.1, 3.7, -1.0), Vector3(s * 1.1, 4.12, -1.0), 0.14, dunkel())
		for z in [-2.25, -1.35]:
			teil(zug, zylinder(0.375, 0.06, 16), dunkel(), Vector3(s * 0.95, 0.85, z), Vector3(PI / 2, 0, 0))
		kiste(auflieger_vor, Vector3(0.22, 0.2, 0.05), rot, Vector3(s * 1.0, 0.95, 9.8), Vector3.ZERO, 0.02)
	kiste(zug, Vector3(2.3, 0.16, 0.5), lack(farbe), Vector3(0, 3.16, -2.75), Vector3(0.1, 0, 0), 0.06)
	kiste(zug, Vector3(0.5, 0.16, 0.02), lack(Color(0.95, 0.95, 0.9)), Vector3(0, 0.86, -5.17), Vector3.ZERO, 0.004)
	var raeder := []
	for z in [-4.0, -0.35, 0.95]:
		for s in [-1.0, 1.0]:
			raeder.append(rad(zug, Vector3(s * 1.12, 0.55, z), 0.55, 0.42))
	var auflieger := auflieger_vor
	kiste(auflieger, Vector3(0.5, 0.35, 10.5), dunkel(), Vector3(0, 1.15, 4.4))
	for z in [0.4, 3.2, 6.0, 8.6]:
		kiste(auflieger, Vector3(2.7, 0.22, 0.28), l, Vector3(0, 1.42, z))
		for s in [-1.0, 1.0]:
			kiste(auflieger, Vector3(0.16, 1.9, 0.2), l, Vector3(s * 1.3, 2.4, z), Vector3.ZERO, 0.04)
	for z in [7.2, 8.6]:
		for s in [-1.0, 1.0]:
			raeder.append(rad(auflieger, Vector3(s * 1.12, 0.55, z), 0.55, 0.42))
	kiste(auflieger, Vector3(2.5, 0.2, 0.15), stoff(Color(0.8, 0.1, 0.05), 0.4), Vector3(0, 0.95, 9.7))
	verschmelze(zug)
	verschmelze(auflieger)
	var ladung := knoten(auflieger, Vector3(0, 1.53, 4.5))
	return {"knoten": n, "zug": zug, "auflieger": auflieger, "ladung": ladung, "raeder": raeder}

## Lagenplatz eines Stamms auf dem Laster (relativ zu "ladung")
static func ladeplatz(i: int) -> Vector3:
	var plaetze := [Vector3(-0.82, 0.38, 0), Vector3(0, 0.38, 0), Vector3(0.82, 0.38, 0), Vector3(-0.41, 1.07, 0), Vector3(0.41, 1.07, 0), Vector3(0, 1.76, 0)]
	return plaetze[i % 6]
