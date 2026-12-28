class_name Modelle
## Alle Figuren und Dinge werden im Code gebaut.

static func stoff(farbe: Color, rau := 0.6, metall := 0.0, lack := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = farbe
	m.roughness = rau
	m.metallic = metall
	if lack > 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = lack
	return m

static func teil(eltern: Node3D, netz: Mesh, m: Material, ort: Vector3, dreh := Vector3.ZERO) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = netz
	i.material_override = m
	i.position = ort
	i.rotation = dreh
	eltern.add_child(i)
	return i

static func kapsel(r: float, h: float) -> CapsuleMesh:
	var k := CapsuleMesh.new()
	k.radius = r
	k.height = h
	k.radial_segments = 12
	k.rings = 4
	return k

static func kugel(r: float) -> SphereMesh:
	var k := SphereMesh.new()
	k.radius = r
	k.height = 2.0 * r
	k.radial_segments = 16
	k.rings = 9
	return k

static func rohr(r1: float, r2: float, h: float, ecken := 14) -> CylinderMesh:
	var z := CylinderMesh.new()
	z.top_radius = r1
	z.bottom_radius = r2
	z.height = h
	z.radial_segments = ecken
	z.rings = 1
	return z

static func kiste(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b

## Glied zwischen zwei Punkten
static func glied(eltern: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> void:
	var d := b - a
	var i := teil(eltern, kapsel(r, d.length() + r * 1.6), m, (a + b) * 0.5)
	var achse := Vector3.UP.cross(d.normalized())
	if achse.length() > 0.001:
		i.transform.basis = Basis(achse.normalized(), Vector3.UP.angle_to(d))

static func fahrer(farbe: Color) -> Node3D:
	var n := Node3D.new()
	var neopren := stoff(Color(0.035, 0.04, 0.05), 0.45)
	var weste := stoff(farbe, 0.7)
	var haut := stoff(Color(0.72, 0.47, 0.33), 0.6)
	var helm := stoff(farbe.lerp(Color.WHITE, 0.65), 0.2, 0.1, 0.8)
	for s in [-1.0, 1.0]:
		var fuss := Vector3(s * 0.24, 0.12, 0)
		var knie := Vector3(s * 0.21, 0.55, -0.09)
		var huefte := Vector3(s * 0.13, 0.98, 0.02)
		teil(n, kiste(0.2, 0.22, 0.36), stoff(Color(0.08, 0.08, 0.09), 0.35), fuss + Vector3(0, 0.03, -0.02))
		glied(n, fuss, knie, 0.085, neopren)
		glied(n, knie, huefte, 0.11, neopren)
		var schulter := Vector3(s * 0.26, 1.52, 0)
		var ellbogen := Vector3(s * 0.52, 1.24, 0.03)
		var hand := Vector3(s * 0.66, 0.98, -0.06)
		glied(n, schulter, ellbogen, 0.07, neopren)
		glied(n, ellbogen, hand, 0.055, haut)
		teil(n, kugel(0.068), neopren, hand)
	glied(n, Vector3(0, 0.98, 0.02), Vector3(0, 1.45, 0), 0.17, neopren)
	var w := teil(n, kapsel(0.23, 0.6), weste, Vector3(0, 1.3, 0))
	w.scale = Vector3(1.05, 1.0, 0.82)
	teil(n, kiste(0.4, 0.035, 0.4), stoff(Color(0.1, 0.1, 0.1), 0.6), Vector3(0, 1.17, 0))
	teil(n, kugel(0.155), helm, Vector3(0, 1.79, 0))
	teil(n, kugel(0.11), stoff(Color(0.05, 0.08, 0.12), 0.05, 0.8), Vector3(0, 1.77, -0.075))
	return n

static func brett(farbe: Color) -> Node3D:
	var n := Node3D.new()
	var lack := stoff(farbe, 0.25, 0.1, 0.7)
	var chrom := stoff(Color(0.75, 0.77, 0.8), 0.22, 0.9)
	var p := teil(n, kapsel(0.2, 1.05), lack, Vector3(0, -0.03, 0), Vector3(0, 0, PI / 2))
	p.scale = Vector3(0.32, 1.0, 1.25)
	teil(n, rohr(0.07, 0.07, 0.6), chrom, Vector3(0, -0.13, 0), Vector3(0, 0, PI / 2))
	for s in [-1.0, 1.0]:
		teil(n, rohr(0.085, 0.062, 0.26), chrom, Vector3(s * 0.36, -0.2, 0))
		teil(n, rohr(0.07, 0.07, 0.04), stoff(Color(0.05, 0.05, 0.05)), Vector3(s * 0.36, -0.34, 0))
	teil(n, rohr(0.1, 0.1, 0.12), stoff(Color(0.9, 0.75, 0.1), 0.4), Vector3(0, -0.2, 0.04))
	return n

# Rumpf-Querschnitte: z, halbe Breite, Kiel, Kimm, Deck
const RUMPF := [
	[-1.75, 0.02, 0.28, 0.36, 0.44], [-1.35, 0.36, -0.02, 0.22, 0.48], [-0.7, 0.56, -0.14, 0.13, 0.50],
	[0.1, 0.62, -0.18, 0.12, 0.44], [0.9, 0.60, -0.17, 0.12, 0.34], [1.45, 0.52, -0.12, 0.14, 0.30],
]

static func _ring(q: Array) -> PackedVector3Array:
	var z: float = q[0]
	var b: float = q[1]
	return PackedVector3Array([
		Vector3(0, q[2], z), Vector3(b * 0.8, q[2] + 0.12, z), Vector3(b, q[3], z), Vector3(b * 0.86, q[4] - 0.05, z),
		Vector3(b * 0.45, q[4], z), Vector3(0, q[4] + 0.04, z), Vector3(-b * 0.45, q[4], z), Vector3(-b * 0.86, q[4] - 0.05, z),
		Vector3(-b, q[3], z), Vector3(-b * 0.8, q[2] + 0.12, z)])

static func rumpf(farbe: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ringe := RUMPF.map(_ring)
	var farben := [Color.WHITE, Color.WHITE, farbe, farbe, Color(0.05, 0.05, 0.06), Color(0.05, 0.05, 0.06), farbe, farbe, Color.WHITE, Color.WHITE]
	var ecke := func(p: Vector3, c: Color):
		st.set_color(c)
		st.add_vertex(p)
	for i in ringe.size() - 1:
		for j in 10:
			var k := (j + 1) % 10
			var a: Vector3 = ringe[i][j]
			var b: Vector3 = ringe[i][k]
			var c: Vector3 = ringe[i + 1][k]
			var d: Vector3 = ringe[i + 1][j]
			for p in [a, c, b, a, d, c]:
				ecke.call(p, farben[j])
	for ende in [[0, false], [ringe.size() - 1, true]]:
		var r: PackedVector3Array = ringe[ende[0]]
		var m := Vector3.ZERO
		for p in r:
			m += p / 10.0
		for j in 10:
			var tri := [m, r[j], r[(j + 1) % 10]] if ende[1] else [m, r[(j + 1) % 10], r[j]]
			for p in tri:
				ecke.call(p, farbe.darkened(0.3))
	st.generate_normals()
	return st.commit()

static func jetski(farbe: Color, nummer: int) -> Node3D:
	var n := Node3D.new()
	var m := stoff(Color.WHITE, 0.2, 0.15, 0.9)
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	teil(n, rumpf(farbe), m, Vector3.ZERO)
	var dunkel := stoff(Color(0.04, 0.04, 0.045), 0.5)
	var lack := stoff(farbe, 0.2, 0.15, 0.9)
	var sitz := teil(n, kapsel(0.17, 1.2), dunkel, Vector3(0, 0.56, 0.55), Vector3(PI / 2, 0, 0))
	sitz.scale = Vector3(1.1, 1.0, 0.8)
	var haube := teil(n, kapsel(0.26, 1.0), lack, Vector3(0, 0.55, -0.55), Vector3(PI / 2 - 0.12, 0, 0))
	haube.scale = Vector3(1.2, 1.0, 0.7)
	glied(n, Vector3(0, 0.6, -0.25), Vector3(0, 0.9, -0.18), 0.07, dunkel)
	glied(n, Vector3(-0.36, 0.92, -0.14), Vector3(0.36, 0.92, -0.14), 0.028, dunkel)
	teil(n, kiste(0.34, 0.18, 0.04), stoff(Color(0.2, 0.35, 0.45), 0.05, 0.7), Vector3(0, 0.87, -0.42), Vector3(-0.6, 0, 0))
	# Pilot am Gas
	var neo := stoff(Color(0.05, 0.06, 0.08), 0.5)
	var haut := stoff(Color(0.72, 0.47, 0.33), 0.6)
	for s in [-1.0, 1.0]:
		glied(n, Vector3(s * 0.14, 0.75, 0.55), Vector3(s * 0.3, 0.72, 0.12), 0.1, neo)
		glied(n, Vector3(s * 0.3, 0.72, 0.12), Vector3(s * 0.34, 0.42, 0.22), 0.08, neo)
		glied(n, Vector3(s * 0.22, 1.22, 0.36), Vector3(s * 0.33, 0.93, -0.12), 0.06, neo)
	glied(n, Vector3(0, 0.78, 0.55), Vector3(0, 1.18, 0.38), 0.17, stoff(Color(0.85, 0.12, 0.1), 0.7))
	teil(n, kugel(0.13), haut, Vector3(0, 1.52, 0.3))
	teil(n, kugel(0.14), lack, Vector3(0, 1.57, 0.33))
	for s in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = str(nummer)
		l.font_size = 72
		l.pixel_size = 0.005
		l.outline_size = 14
		l.position = Vector3(s * 0.63, 0.24, 0.1)
		l.rotation.y = s * PI / 2
		n.add_child(l)
	return n

static func schlauch_stoff() -> StandardMaterial3D:
	var m := stoff(Color(0.09, 0.1, 0.12), 0.35)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## Schlauch als Röhre entlang einer Kurve vom Heck zum Brett
static func schlauch(netz: ImmediateMesh, a: Vector3, b: Vector3, hinten: Vector3, zeit: float) -> void:
	var c1 := a + hinten * 2.5
	var weit := a.distance_to(b)
	var c2 := b + Vector3(0, -clampf(b.y * 0.9 + (18.0 - weit) * 0.25, 0.8, 9.0), 0)
	const N := 28
	const E := 7
	var pkt: Array[Vector3] = []
	for i in N + 1:
		var p := a.bezier_interpolate(c1, c2, b, float(i) / N)
		var w := Strecke.welle(p.x, p.z, zeit) - 0.06
		if i > 0 and i < N - 3:
			p.y = maxf(p.y, w)
		pkt.append(p)
	netz.clear_surfaces()
	netz.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var vorher := []
	for i in N + 1:
		var t := (pkt[mini(i + 1, N)] - pkt[maxi(i - 1, 0)]).normalized()
		var u := t.cross(Vector3(0.93, 0.0, 0.37)).normalized()
		var v := t.cross(u)
		var ring := []
		for j in E:
			var w := TAU * j / E
			var nr := u * cos(w) + v * sin(w)
			ring.append([pkt[i] + nr * 0.065, nr])
		if i > 0:
			for j in E:
				var k := (j + 1) % E
				for q in [vorher[j], ring[j], ring[k], vorher[j], ring[k], vorher[k]]:
					netz.surface_set_normal(q[1])
					netz.surface_add_vertex(q[0])
		vorher = ring
	netz.surface_end()

static func tropfen_bild() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 48
	t.height = 48
	return t

static func gischt(bild: Texture2D, menge: int, leben: float, groesse: float, tempo: float, winkel: float, richtung: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * groesse
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = bild
	q.material = m
	p.mesh = q
	p.amount = menge
	p.lifetime = leben
	p.local_coords = false
	p.direction = richtung
	p.spread = winkel
	p.initial_velocity_min = tempo * 0.65
	p.initial_velocity_max = tempo
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	var verlauf := Gradient.new()
	verlauf.colors = PackedColorArray([Color(0.92, 0.97, 1.0, 0.8), Color(0.85, 0.9, 1.0, 0.0)])
	p.color_ramp = verlauf
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
