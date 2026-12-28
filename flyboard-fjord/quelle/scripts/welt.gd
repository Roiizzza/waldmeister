class_name Welt
extends Node3D
## Fjord: Ufer und Berge aus Rauschen, Tannen, Felsen, Tore, Ziel, Fernberge.

const STUECK := 100.0
var rauschen := FastNoiseLite.new()
var tore: Array[Node3D] = []
var fernberge: MeshInstance3D

static func rausch_bild(freq: float, normal: bool, saat: int, staerke := 6.0) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.seed = saat
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.noise = n
	t.as_normal_map = normal
	t.bump_strength = staerke
	return t

func _ready() -> void:
	rauschen.seed = 4
	rauschen.frequency = 0.022
	rauschen.fractal_octaves = 4
	var boden := ShaderMaterial.new()
	boden.shader = preload("res://shader/gelaende.gdshader")
	boden.set_shader_parameter("korn", rausch_bild(0.035, false, 9))
	boden.set_shader_parameter("relief", rausch_bild(0.03, true, 12, 9.0))
	var baum := _tanne()
	var zufall := RandomNumberGenerator.new()
	zufall.seed = 11
	var s := -200.0
	while s < Strecke.LAENGE + 100.0:
		_stueck(s, boden, baum, zufall)
		s += STUECK
	_felsen(boden)
	_tore()
	_ziel()
	_fernberge()

## Höhe des Geländes: s = Strecke, d = Abstand vom Ufer nach außen
func hoehe(s: float, x: float) -> float:
	var d := absf(x - Strecke.mitte(s)) - Strecke.HALB
	var n := rauschen.get_noise_2d(x, s)
	if d < 0.0:
		return maxf(-5.0, d * 0.7 - 0.6)
	var h := -0.6 + smoothstep(0.0, 7.0, d) * 2.4 + pow(smoothstep(6.0, 95.0, d), 1.3) * (34.0 + 40.0 * n)
	h += rauschen.get_noise_2d(x * 3.3, s * 3.3) * smoothstep(1.0, 20.0, d) * 4.0
	return h

func _stueck(s0: float, boden: Material, baum: Mesh, zufall: RandomNumberGenerator) -> void:
	# Ringe quer zum Fjord: an den Ufern dicht, in der Ferne grob
	var quer: Array[float] = [-150, -120, -96, -76, -60, -48, -39, -31, -25, -19, -14, -10, -6.5, -4, -2, 0, 2.0, 5.0]
	var spalten: Array[float] = []
	for q in quer:
		spalten.append(q - Strecke.HALB if q <= 2.0 else -12.0)
	spalten.sort()
	var rechts: Array[float] = []
	for q in spalten:
		rechts.append(-q)
	rechts.reverse()
	spalten.append_array(rechts)
	const Z := 24
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var breit := spalten.size()
	for i in Z + 1:
		var s := s0 + STUECK * i / Z
		for u in spalten:
			var x: float = Strecke.mitte(s) + u
			var h := hoehe(s, x)
			var mulde := clampf(0.86 + (h - hoehe(s + 4.0, x + 4.0)) * 0.03, 0.6, 1.0)
			st.set_color(Color(mulde, 0, 0))
			st.set_uv(Vector2(x, s) * 0.1)
			st.add_vertex(Vector3(x, h, -s))
	for i in Z:
		for j in breit - 1:
			var a := i * breit + j
			var b := a + breit
			for k in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = boden
	add_child(mi)

	var orte: Array[Transform3D] = []
	var toene: Array[Color] = []
	for i in 330:
		var s := s0 + zufall.randf() * STUECK
		var d := 3.0 + pow(zufall.randf(), 1.5) * 75.0
		var x := Strecke.mitte(s) + (Strecke.HALB + d) * (-1.0 if zufall.randf() < 0.5 else 1.0)
		var h := hoehe(s, x)
		if h < 0.8 or h > 27.0 or rauschen.get_noise_2d(x * 1.7 + 400.0, s * 1.7) < -0.18:
			continue
		var g := zufall.randf_range(0.65, 1.45)
		var b := Basis(Vector3.UP, zufall.randf() * TAU).scaled(Vector3(g, g * zufall.randf_range(0.85, 1.3), g))
		orte.append(Transform3D(b, Vector3(x, h - 0.3, -s)))
		var t := zufall.randf_range(0.7, 1.15)
		toene.append(Color(t, t, t * zufall.randf_range(0.9, 1.1)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = baum
	mm.instance_count = orte.size()
	for i in orte.size():
		mm.set_instance_transform(i, orte[i])
		mm.set_instance_color(i, toene[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.visibility_range_end = 430.0
	add_child(mmi)

func _tanne() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dreieck := func(a: Vector3, ca: Color, b: Vector3, cb: Color, c: Vector3, cc: Color):
		st.set_color(ca)
		st.add_vertex(a)
		st.set_color(cb)
		st.add_vertex(b)
		st.set_color(cc)
		st.add_vertex(c)
	var stamm := Color(0.12, 0.07, 0.04)
	for j in 5:
		var a := TAU * j / 5
		var b := TAU * (j + 1) / 5
		var p := Vector3(cos(a), 0, sin(a)) * 0.22
		var q := Vector3(cos(b), 0, sin(b)) * 0.22
		dreieck.call(p, stamm, Vector3(0, 2.6, 0), stamm, q, stamm)
	for etage in 6:
		var y := 1.0 + etage * 0.95
		var r := 2.1 - etage * 0.29
		var spitze := Vector3(0, y + 1.75, 0)
		var dunkel := Color(0.020, 0.075, 0.050).lerp(Color(0.07, 0.17, 0.075), etage / 6.0)
		for j in 12:
			var a := TAU * j / 12 + etage * 0.7
			var b := TAU * (j + 1) / 12 + etage * 0.7
			var ra := r * (1.0 if j % 2 == 0 else 0.58)
			var rb := r * (1.0 if j % 2 == 1 else 0.58)
			var p := Vector3(cos(a) * ra, y - (0.25 if j % 2 == 0 else 0.0), sin(a) * ra)
			var q := Vector3(cos(b) * rb, y - (0.25 if j % 2 == 1 else 0.0), sin(b) * rb)
			dreieck.call(p, dunkel.lightened(0.04), spitze, dunkel.darkened(0.2), q, dunkel.lightened(0.04))
	st.generate_normals()
	var netz := st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	netz.surface_set_material(0, m)
	return netz

func _felsen(boden: Material) -> void:
	var zufall := RandomNumberGenerator.new()
	zufall.seed = 5
	for f in Strecke.felsen():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const B := 14
		const H := 7
		var pkt := []
		for i in H + 1:
			var breite := -0.5 + (PI * 0.5 + 0.5) * i / H
			for j in B:
				var l := TAU * j / B
				var r: float = f.z * (1.0 + rauschen.get_noise_3d(cos(l) * 90.0 + f.x, sin(breite) * 90.0, sin(l) * 90.0) * 0.55)
				if i == H:
					r = f.z
					pkt.append(Vector3(0, r * 1.1, 0))
				else:
					pkt.append(Vector3(cos(l) * cos(breite) * r, sin(breite) * r * 1.15, sin(l) * cos(breite) * r))
		for i in H:
			for j in B:
				var a := i * B + j
				var b := i * B + (j + 1) % B
				for k in [a, b, a + B, b, b + B, a + B]:
					st.set_color(Color(clampf(0.75 + pkt[k].y * 0.2, 0.4, 1.0), 0, 0))
					st.add_vertex(pkt[k])
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = boden
		mi.position = Vector3(f.x, -0.1, f.y)
		mi.rotation.y = zufall.randf() * TAU
		add_child(mi)

func _tore() -> void:
	for i in Strecke.TORE.size():
		var n := Node3D.new()
		n.position = Strecke.tor_ort(i)
		var s: float = Strecke.TORE[i][0]
		n.rotation.y = atan2(-(Strecke.mitte(s + 8.0) - Strecke.mitte(s - 8.0)), 16.0)
		var ring := TorusMesh.new()
		ring.inner_radius = 2.7
		ring.outer_radius = 3.15
		ring.rings = 40
		ring.ring_segments = 12
		var m := Modelle.stoff(Color(1.0, 0.45, 0.08), 0.35)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.4, 0.05)
		m.emission_energy_multiplier = 0.9
		var r := Modelle.teil(n, ring, m, Vector3.ZERO, Vector3(PI / 2, 0, 0))
		r.name = "Ring"
		for k in 8:
			var w := TAU * k / 8
			Modelle.teil(n, Modelle.kugel(0.22), Modelle.stoff(Color.WHITE, 0.3), Vector3(cos(w), sin(w), 0) * 2.92)
		# Boje mit Seil, an der das Tor hängt
		var h := n.position.y
		if h > 3.4:
			Modelle.teil(n, Modelle.rohr(0.03, 0.03, h - 3.0, 6), Modelle.stoff(Color(0.1, 0.1, 0.1)), Vector3(0, -3.0 - (h - 3.0) / 2.0, 0))
			Modelle.teil(n, Modelle.kugel(0.55), Modelle.stoff(Color(0.9, 0.12, 0.08), 0.3), Vector3(0, -h + 0.15, 0))
		add_child(n)
		tore.append(n)

func _ziel() -> void:
	var n := Node3D.new()
	var x := Strecke.mitte(Strecke.ZIEL)
	n.position = Vector3(x, 0, -Strecke.ZIEL)
	var weiss := Modelle.stoff(Color(0.92, 0.93, 0.95), 0.4)
	for s in [-1.0, 1.0]:
		Modelle.teil(n, Modelle.rohr(0.5, 0.7, 19.0), weiss, Vector3(s * 20.0, 9.0, 0))
	for i in 40:
		for j in 3:
			var schwarz := (i + j) % 2 == 0
			Modelle.teil(n, Modelle.kiste(1.0, 1.0, 0.25), Modelle.stoff(Color(0.03, 0.03, 0.03)) if schwarz else weiss, Vector3(-19.5 + i, 17.0 + j, 0))
	var l := Label3D.new()
	l.text = "ZIEL"
	l.font_size = 260
	l.pixel_size = 0.015
	l.outline_size = 40
	l.position = Vector3(0, 21.5, 0.3)
	n.add_child(l)
	add_child(n)

func _fernberge() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 220
	var dunst := Color(0.64, 0.62, 0.72)
	for lage in [[560.0, 110.0, 0.0, 0.28], [470.0, 60.0, 300.0, 0.62]]:
		for i in N:
			var p := []
			for k in [i, i + 1]:
				var w: float = TAU * (k % N) / N
				var h: float = 18.0 + lage[1] * pow(clampf(0.55 + rauschen.get_noise_2d(cos(w) * 190.0 + lage[2], sin(w) * 190.0), 0.0, 1.0), 1.5)
				var f: Vector3 = Vector3(cos(w), 0, sin(w)) * float(lage[0])
				p.append([f + Vector3(0, -4, 0), f * 0.985 + Vector3(0, h * 0.62, 0), f * 0.97 + Vector3(0, h, 0), h])
			var fels: Color = Color(0.17, 0.22, 0.34).lerp(dunst, 1.0 - lage[3] - 0.1)
			var fuss: Color = fels.lerp(dunst, 0.75)
			var schnee := Color(1.0, 0.82, 0.74).lerp(dunst, 0.25)
			var ecke := func(v: Vector3, c: Color):
				st.set_color(c)
				st.add_vertex(v)
			var a: Array = p[0]
			var b: Array = p[1]
			for q in [[a[0], fuss], [b[0], fuss], [a[1], fels], [a[1], fels], [b[0], fuss], [b[1], fels]]:
				ecke.call(q[0], q[1])
			var ga := schnee if a[3] > lage[1] * 0.45 else fels
			var gb := schnee if b[3] > lage[1] * 0.45 else fels
			for q in [[a[1], fels], [b[1], fels], [a[2], ga], [a[2], ga], [b[1], fels], [b[2], gb]]:
				ecke.call(q[0], q[1])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	fernberge = MeshInstance3D.new()
	fernberge.mesh = st.commit()
	fernberge.material_override = m
	add_child(fernberge)
