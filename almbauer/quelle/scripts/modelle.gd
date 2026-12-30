class_name Modelle
## Alle Modelle entstehen hier aus gefasten Kisten, Rohren, Kapseln und Kugeln. Vorne ist -Z.

static var _stoffe := {}
static var _netze := {}

static func stoff(farbe: Color, rau := 0.85, metall := 0.0) -> StandardMaterial3D:
	var k := "%s%s%s" % [farbe, rau, metall]
	if not _stoffe.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = farbe
		m.roughness = rau
		m.metallic = metall
		_stoffe[k] = m
	return _stoffe[k]

## Holz, Fels, Schindeln: Rauschen als Maserung, aus drei Richtungen aufgebracht
static func maser(farbe: Color, masse: Vector3, freq := 0.05, rau := 0.85) -> StandardMaterial3D:
	var k := "h%s%s%s" % [farbe, masse, freq]
	if not _stoffe.has(k):
		var n := FastNoiseLite.new()
		n.frequency = freq
		n.fractal_octaves = 4
		var bild := n.get_seamless_image(128, 128)
		for y in 128:
			for x in 128:
				var v := 0.55 + bild.get_pixel(x, y).r * 0.8
				bild.set_pixel(x, y, Color(v, v, v))
		bild.generate_mipmaps()
		var m := StandardMaterial3D.new()
		m.albedo_color = farbe
		m.albedo_texture = ImageTexture.create_from_image(bild)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = masse
		m.roughness = rau
		_stoffe[k] = m
	return _stoffe[k]

static func leuchten(farbe: Color, kraft := 2.0) -> StandardMaterial3D:
	var k := "l%s%s" % [farbe, kraft]
	if not _stoffe.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = farbe
		m.emission_enabled = true
		m.emission = farbe
		m.emission_energy_multiplier = kraft
		_stoffe[k] = m
	return _stoffe[k]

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

static func kiste(eltern: Node3D, g: Vector3, m: Material, ort: Vector3, dreh := Vector3.ZERO) -> MeshInstance3D:
	var k := "b%s" % g
	if not _netze.has(k):
		var b := BoxMesh.new()
		b.size = g
		_netze[k] = b
	return teil(eltern, _netze[k], m, ort, dreh)

static func walze(eltern: Node3D, r: float, h: float, m: Material, ort: Vector3, dreh := Vector3.ZERO, r_oben := -1.0, ecken := 12) -> MeshInstance3D:
	var k := "z%s%s%s%s" % [r, h, r_oben, ecken]
	if not _netze.has(k):
		var z := CylinderMesh.new()
		z.bottom_radius = r
		z.top_radius = r if r_oben < 0.0 else r_oben
		z.height = h
		z.radial_segments = ecken
		z.rings = 1
		_netze[k] = z
	return teil(eltern, _netze[k], m, ort, dreh)

static func ball(eltern: Node3D, r: float, m: Material, ort: Vector3, masse := Vector3.ONE) -> MeshInstance3D:
	if not _netze.has("kugel"):
		var k := SphereMesh.new()
		k.radius = 1.0
		k.height = 2.0
		k.radial_segments = 14
		k.rings = 8
		_netze["kugel"] = k
	var i := teil(eltern, _netze["kugel"], m, ort)
	i.scale = masse * r
	return i

static func richtung(d: Vector3) -> Basis:
	var y := d.normalized()
	var hilf := Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK
	var z := hilf.cross(y).normalized()
	return Basis(y.cross(z), y, z)

static func rohr(eltern: Node3D, a: Vector3, b: Vector3, r: float, m: Material, ecken := 8) -> MeshInstance3D:
	var i := walze(eltern, 1.0, 1.0, m, Vector3.ZERO, Vector3.ZERO, -1.0, ecken)
	spanne(i, a, b, r)
	return i

static func spanne(i: Node3D, a: Vector3, b: Vector3, r: float) -> void:
	var d := b - a
	var l := maxf(0.001, d.length())
	var basis_ := richtung(d / l)
	basis_.x *= r
	basis_.z *= r
	basis_.y *= l
	i.transform = Transform3D(basis_, (a + b) * 0.5)

static func kapsel(eltern: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> MeshInstance3D:
	var k := CapsuleMesh.new()
	k.radius = r
	k.height = a.distance_to(b) + r * 2.0
	k.radial_segments = 12
	k.rings = 4
	var i := teil(eltern, k, m, (a + b) * 0.5)
	i.basis = richtung(b - a)
	return i

# ---------- Figuren ----------

static func bauer(eltern: Node3D) -> Dictionary:
	var n := knoten(eltern)
	var haut := stoff(Color(0.8, 0.56, 0.42), 0.7)
	var hemd := stoff(Color(0.82, 0.1, 0.08))
	var leder := maser(Color(0.34, 0.2, 0.09), Vector3.ONE * 2.0, 0.09)
	var hose := stoff(Color(0.16, 0.12, 0.09))
	var bart := stoff(Color(0.5, 0.36, 0.2), 0.95)
	var beine := []
	var arme := []
	for s in [-1.0, 1.0]:
		var b := knoten(n, Vector3(s * 0.15, 0.88, 0))
		kapsel(b, Vector3.ZERO, Vector3(0, -0.34, 0), 0.12, leder)
		kapsel(b, Vector3(0, -0.4, 0), Vector3(0, -0.68, 0), 0.095, stoff(Color(0.85, 0.83, 0.76)))
		kiste(b, Vector3(0.2, 0.14, 0.34), hose, Vector3(0, -0.8, -0.06))
		beine.append(b)
		var a := knoten(n, Vector3(s * 0.36, 1.42, 0))
		kapsel(a, Vector3.ZERO, Vector3(s * 0.06, -0.3, 0), 0.1, hemd)
		kapsel(a, Vector3(s * 0.06, -0.33, 0), Vector3(s * 0.08, -0.6, -0.04), 0.07, haut)
		ball(a, 0.085, haut, Vector3(s * 0.085, -0.66, -0.05))
		arme.append(a)
	kapsel(n, Vector3(0, 0.95, 0), Vector3(0, 1.33, 0), 0.27, hemd)
	for s in [-1.0, 1.0]:
		rohr(n, Vector3(s * 0.14, 0.95, -0.26), Vector3(s * 0.17, 1.52, -0.19), 0.035, leder)
	kiste(n, Vector3(0.38, 0.1, 0.05), leder, Vector3(0, 1.2, -0.28))
	walze(n, 0.28, 0.14, leder, Vector3(0, 0.92, 0))
	ball(n, 0.2, haut, Vector3(0, 1.79, 0))
	ball(n, 0.15, bart, Vector3(0, 1.69, -0.08), Vector3(1.1, 0.8, 1.0))
	ball(n, 0.05, haut, Vector3(0, 1.78, -0.2))
	for s in [-1.0, 1.0]:
		ball(n, 0.025, stoff(Color(0.05, 0.05, 0.07), 0.3), Vector3(s * 0.07, 1.84, -0.175))
	var filz := stoff(Color(0.11, 0.24, 0.12))
	walze(n, 0.31, 0.04, filz, Vector3(0, 1.93, 0))
	walze(n, 0.2, 0.22, filz, Vector3(0, 2.05, 0), Vector3.ZERO, 0.13)
	walze(n, 0.205, 0.05, stoff(Color(0.6, 0.12, 0.08)), Vector3(0, 1.97, 0))
	rohr(n, Vector3(0.18, 1.98, 0), Vector3(0.28, 2.3, 0.12), 0.025, stoff(Color(0.9, 0.9, 0.85)), 6)
	# Sense in der Hand
	var sense := knoten(n, Vector3(0.1, 1.0, -0.35))
	rohr(sense, Vector3(0.35, 0.35, 0.1), Vector3(-0.35, -0.75, -0.55), 0.03, maser(Color(0.6, 0.42, 0.2), Vector3.ONE * 3.0))
	kiste(sense, Vector3(0.85, 0.03, 0.12), stoff(Color(0.75, 0.77, 0.8), 0.25, 0.9), Vector3(0.0, -0.8, -0.62), Vector3(0, 0.35, 0))
	# Motormäher
	var maeher := knoten(n, Vector3(0, 0, -1.0))
	kiste(maeher, Vector3(0.6, 0.35, 0.55), stoff(Color(0.85, 0.12, 0.06), 0.35, 0.3), Vector3(0, 0.45, 0))
	kiste(maeher, Vector3(1.7, 0.08, 0.22), stoff(Color(0.6, 0.62, 0.66), 0.3, 0.8), Vector3(0, 0.12, -0.45))
	for s in [-1.0, 1.0]:
		walze(maeher, 0.24, 0.14, stoff(Color(0.05, 0.05, 0.05)), Vector3(s * 0.42, 0.24, 0.05), Vector3(0, 0, PI / 2))
		rohr(maeher, Vector3(s * 0.2, 0.55, 0.2), Vector3(s * 0.3, 1.0, 0.75), 0.03, stoff(Color(0.1, 0.1, 0.1), 0.4, 0.6))
	# Rückentrage mit Heu
	var trage := knoten(n, Vector3(0, 1.1, 0.34))
	var heu_teile := []
	var heu := maser(Color(0.95, 0.76, 0.26), Vector3.ONE * 3.0, 0.14)
	for i in 24:
		var t := kiste(trage, Vector3(0.34, 0.24, 0.34), heu, Vector3((i % 2) * 0.36 - 0.18, (i / 4) * 0.26, (i / 2 % 2) * 0.34), Vector3(0, i * 0.3, 0))
		heu_teile.append(t)
	var kanne := knoten(n, Vector3(-0.52, 0.45, -0.05))
	walze(kanne, 0.15, 0.4, stoff(Color(0.72, 0.74, 0.78), 0.3, 0.85), Vector3.ZERO)
	walze(kanne, 0.15, 0.14, stoff(Color(0.72, 0.74, 0.78), 0.3, 0.85), Vector3(0, 0.27, 0), Vector3.ZERO, 0.08)
	return {"knoten": n, "beine": beine, "arme": arme, "sense": sense, "maeher": maeher, "heu": heu_teile, "kanne": kanne}

static func kuh(eltern: Node3D, nr: int) -> Dictionary:
	var n := knoten(eltern)
	var grund: Color = [Color(0.93, 0.9, 0.84), Color(0.52, 0.3, 0.14), Color(0.62, 0.5, 0.36), Color(0.9, 0.88, 0.82), Color(0.42, 0.22, 0.1)][nr % 5]
	var fleck: Color = [Color(0.45, 0.2, 0.08), Color(0.92, 0.89, 0.82), Color(0.4, 0.28, 0.18), Color(0.08, 0.07, 0.07), Color(0.93, 0.9, 0.84)][nr % 5]
	var fell := stoff(grund, 0.9)
	var f2 := stoff(fleck, 0.9)
	var rosa := stoff(Color(0.93, 0.6, 0.6), 0.6)
	var horn := stoff(Color(0.9, 0.85, 0.7), 0.5)
	var dunkel := stoff(Color(0.08, 0.06, 0.05), 0.5)
	kapsel(n, Vector3(0, 1.0, -0.45), Vector3(0, 1.0, 0.55), 0.46, fell)
	var z := RandomNumberGenerator.new()
	z.seed = nr * 91 + 5
	for i in 7:
		var w := z.randf_range(-1.4, 1.4)
		var s := 1.0 if i % 2 == 0 else -1.0
		ball(n, z.randf_range(0.17, 0.3), f2, Vector3(s * cos(w) * 0.32, 1.0 + sin(w) * 0.32, z.randf_range(-0.55, 0.6)), Vector3(0.8, 0.85, 1.15))
	var beine := []
	for i in 4:
		var b := knoten(n, Vector3(-0.27 if i % 2 == 0 else 0.27, 0.82, -0.45 if i < 2 else 0.55))
		kapsel(b, Vector3.ZERO, Vector3(0, -0.62, 0), 0.11, fell)
		walze(b, 0.12, 0.14, dunkel, Vector3(0, -0.75, 0))
		beine.append(b)
	ball(n, 0.24, rosa, Vector3(0, 0.55, 0.38), Vector3(1.0, 0.75, 1.1))
	var hals := knoten(n, Vector3(0, 1.2, -0.75))
	kapsel(hals, Vector3.ZERO, Vector3(0, 0.22, -0.32), 0.23, fell)
	var kopf := knoten(hals, Vector3(0, 0.3, -0.45))
	ball(kopf, 0.26, fell, Vector3.ZERO, Vector3(0.95, 1.0, 1.15))
	ball(kopf, 0.14, f2, Vector3(0, 0.1, -0.17), Vector3(0.7, 1.1, 0.8))
	ball(kopf, 0.18, rosa, Vector3(0, -0.11, -0.25), Vector3(1.05, 0.8, 0.9))
	for s in [-1.0, 1.0]:
		ball(kopf, 0.035, dunkel, Vector3(s * 0.17, 0.07, -0.2))
		ball(kopf, 0.025, dunkel, Vector3(s * 0.07, -0.1, -0.41))
		ball(kopf, 0.1, fell, Vector3(s * 0.3, 0.1, 0.03), Vector3(1.3, 0.55, 0.7))
		rohr(kopf, Vector3(s * 0.14, 0.2, 0.02), Vector3(s * 0.26, 0.36, -0.02), 0.04, horn, 6)
		rohr(kopf, Vector3(s * 0.26, 0.36, -0.02), Vector3(s * 0.24, 0.48, -0.08), 0.025, horn, 6)
	var messing := stoff(Color(0.95, 0.72, 0.2), 0.3, 0.9)
	walze(n, 0.27, 0.09, stoff(Color(0.5, 0.08, 0.05)), Vector3(0, 1.14, -0.83), Vector3(-0.75, 0, 0))
	walze(n, 0.13, 0.19, messing, Vector3(0, 0.82, -0.98), Vector3.ZERO, 0.07)
	rohr(n, Vector3(0, 1.1, 0.95), Vector3(0.05, 0.55, 1.12), 0.035, fell, 6)
	ball(n, 0.08, f2, Vector3(0.05, 0.5, 1.13), Vector3(1, 1.5, 1))
	# Schmuck für den Almabtrieb
	var schmuck := knoten(kopf, Vector3(0, 0.34, 0))
	for i in 9:
		var w := TAU * i / 9
		ball(schmuck, 0.09, stoff([Color(0.95, 0.15, 0.2), Color(1.0, 0.85, 0.15), Color(0.2, 0.65, 0.25)][i % 3], 0.6), Vector3(cos(w) * 0.2, sin(w) * 0.2, 0))
	schmuck.visible = false
	return {"knoten": n, "beine": beine, "hals": hals, "schmuck": schmuck}

static func hund(eltern: Node3D, grau := false) -> Dictionary:
	var n := knoten(eltern)
	var fell := stoff(Color(0.36, 0.37, 0.4) if grau else Color(0.08, 0.07, 0.07))
	var hell := stoff(Color(0.55, 0.55, 0.57) if grau else Color(0.92, 0.9, 0.86))
	var s := 1.25 if grau else 1.0
	kapsel(n, Vector3(0, 0.5, -0.22) * s, Vector3(0, 0.5, 0.3) * s, 0.2 * s, fell)
	ball(n, 0.16 * s, hell, Vector3(0, 0.47, -0.3) * s)
	var beine := []
	for i in 4:
		var b := knoten(n, Vector3(-0.13 if i % 2 == 0 else 0.13, 0.4, -0.22 if i < 2 else 0.3) * s)
		kapsel(b, Vector3.ZERO, Vector3(0, -0.34, 0) * s, 0.055 * s, fell)
		beine.append(b)
	ball(n, 0.17 * s, fell, Vector3(0, 0.76, -0.45) * s)
	kapsel(n, Vector3(0, 0.71, -0.55) * s, Vector3(0, 0.7, -0.7) * s, 0.075 * s, hell)
	ball(n, 0.035 * s, stoff(Color(0.03, 0.03, 0.03), 0.3), Vector3(0, 0.73, -0.78) * s)
	for q in [-1.0, 1.0]:
		walze(n, 0.07 * s, 0.17 * s, fell, Vector3(q * 0.1, 0.94, -0.43) * s, Vector3(0, 0, -q * 0.3), 0.0)
		ball(n, 0.03 * s, leuchten(Color(1.0, 0.75, 0.1), 2.5) if grau else stoff(Color(0.2, 0.1, 0.05), 0.2), Vector3(q * 0.07, 0.8, -0.59) * s)
	rohr(n, Vector3(0, 0.55, 0.45) * s, Vector3(0, 0.82, 0.72) * s, 0.06 * s, hell if not grau else fell, 6)
	return {"knoten": n, "beine": beine}

# ---------- Gebäude ----------

## Satteldach: First läuft entlang X
static func dach(eltern: Node3D, breit: float, tief: float, hoch: float, y: float, m: Material) -> void:
	var schraeg := atan2(hoch, tief / 2.0)
	var lang := Vector2(tief / 2.0, hoch).length() + 0.45
	for s in [-1.0, 1.0]:
		kiste(eltern, Vector3(breit + 0.9, 0.16, lang), m, Vector3(0, y + hoch / 2.0, s * tief / 4.0), Vector3(s * schraeg, 0, 0))
	rohr(eltern, Vector3(-breit / 2 - 0.45, y + hoch + 0.08, 0), Vector3(breit / 2 + 0.45, y + hoch + 0.08, 0), 0.11, m)

static func giebel(eltern: Node3D, breit: float, tief: float, hoch: float, y: float, m: Material) -> void:
	var p := PrismMesh.new()
	p.size = Vector3(tief, hoch, breit)
	teil(eltern, p, m, Vector3(0, y + hoch / 2.0, 0), Vector3(0, PI / 2, 0))

static func fenster(eltern: Node3D, ort: Vector3, licht: Array) -> void:
	var rahmen := stoff(Color(0.93, 0.92, 0.86))
	kiste(eltern, Vector3(0.95, 0.95, 0.08), rahmen, ort)
	var glas := StandardMaterial3D.new()
	glas.albedo_color = Color(0.14, 0.2, 0.28)
	glas.roughness = 0.1
	glas.metallic = 0.6
	glas.emission_enabled = true
	glas.emission = Color(1.0, 0.72, 0.32)
	glas.emission_energy_multiplier = 0.0
	licht.append(glas)
	kiste(eltern, Vector3(0.74, 0.74, 0.1), glas, ort)
	kiste(eltern, Vector3(0.05, 0.74, 0.12), rahmen, ort)
	kiste(eltern, Vector3(0.74, 0.05, 0.12), rahmen, ort)
	for s in [-1.0, 1.0]:
		kiste(eltern, Vector3(0.28, 0.95, 0.07), stoff(Color(0.12, 0.38, 0.2)), ort + Vector3(s * 0.64, 0, 0))
	# Blumenkasten
	kiste(eltern, Vector3(1.1, 0.18, 0.28), maser(Color(0.4, 0.24, 0.12), Vector3.ONE), ort + Vector3(0, -0.6, 0.12))
	for i in 7:
		ball(eltern, 0.09, stoff(Color(0.95, 0.12, 0.16) if i % 2 == 0 else Color(1.0, 0.5, 0.65)), ort + Vector3(-0.45 + i * 0.15, -0.46, 0.14))

## Blockhaus; die Vorderseite zeigt nach +Z (talwärts zur Kamera)
static func haus(eltern: Node3D, breit: float, tief: float, wand: float, licht: Array, stein := true, fensterzahl := 2) -> Node3D:
	var n := knoten(eltern)
	var holz := maser(Color(0.52, 0.31, 0.15), Vector3(0.25, 1.6, 0.25), 0.07)
	var balken := maser(Color(0.36, 0.2, 0.09), Vector3(0.3, 1.0, 0.3), 0.08)
	var schindel := maser(Color(0.26, 0.17, 0.14), Vector3(1.4, 0.7, 0.7), 0.11)
	var fels := maser(Color(0.6, 0.58, 0.55), Vector3.ONE * 0.6, 0.09)
	kiste(n, Vector3(breit + 0.3, 1.4, tief + 0.3), fels if stein else balken, Vector3(0, -0.2, 0))
	kiste(n, Vector3(breit, wand, tief), holz, Vector3(0, 0.5 + wand / 2.0, 0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			kiste(n, Vector3(0.24, wand, 0.24), balken, Vector3(sx * breit / 2, 0.5 + wand / 2.0, sz * tief / 2))
	giebel(n, breit, tief, tief * 0.32, 0.5 + wand, holz)
	dach(n, breit, tief + 0.5, tief * 0.34, 0.5 + wand, schindel)
	# Steine halten die Schindeln
	for i in 6:
		ball(n, 0.2, fels, Vector3(-breit / 2 + 0.5 + i * (breit - 1.0) / 5.0, 0.62 + wand + tief * 0.2, (tief * 0.22) * (1.0 if i % 2 == 0 else -1.0)), Vector3(1.2, 0.6, 1.0))
	kiste(n, Vector3(1.1, 1.9, 0.12), balken, Vector3(0, 1.45, tief / 2 + 0.02))
	ball(n, 0.07, stoff(Color(0.9, 0.75, 0.3), 0.3, 0.9), Vector3(0.36, 1.45, tief / 2 + 0.12))
	for i in fensterzahl:
		var s := -1.0 if i % 2 == 0 else 1.0
		fenster(n, Vector3(s * (breit / 2 - 1.15 - (i / 2) * 1.9), 1.75, tief / 2 + 0.02), licht)
	return n

static func stand_bude(eltern: Node3D, farbe: Color) -> Node3D:
	var n := knoten(eltern)
	var holz := maser(Color(0.55, 0.36, 0.18), Vector3(0.4, 1.5, 0.4))
	kiste(n, Vector3(3.6, 1.0, 1.4), holz, Vector3(0, 0.5, 0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			rohr(n, Vector3(sx * 1.7, 0, sz * 0.8), Vector3(sx * 1.7, 2.8 + sz * -0.2, sz * 0.8), 0.09, holz)
	for i in 8:
		kiste(n, Vector3(0.5, 0.08, 2.2), stoff(farbe if i % 2 == 0 else Color(0.95, 0.93, 0.88)), Vector3(-1.75 + i * 0.5, 2.82, 0.05), Vector3(0.14, 0, 0))
	return n

static func kaeselaib(eltern: Node3D, ort: Vector3, r := 0.32) -> MeshInstance3D:
	var i := walze(eltern, r, r * 0.6, stoff(Color(0.98, 0.76, 0.22), 0.55), ort, Vector3.ZERO, -1.0, 16)
	walze(i, r * 1.02, r * 0.3, stoff(Color(0.78, 0.5, 0.12), 0.6), Vector3.ZERO, Vector3.ZERO, -1.0, 16)
	return i

static func tanne_netz() -> ArrayMesh:
	if not _netze.has("tanne"):
		var netz := ArrayMesh.new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var z := RandomNumberGenerator.new()
		z.seed = 12
		for e in 6:
			var y := 0.9 + e * 0.95
			var r := 2.1 * (1.0 - e / 7.0)
			const N := 11
			for j in N:
				var a := TAU * j / N + e * 0.7
				var b := TAU * (j + 1) / N + e * 0.7
				var m := (a + b) / 2.0
				var spitze := Vector3(0, y + 1.5 - e * 0.04, 0)
				var zacke := r * z.randf_range(1.0, 1.28)
				var pkt := [Vector3(cos(a) * r * 0.72, y + 0.22, sin(a) * r * 0.72), Vector3(cos(m) * zacke, y - 0.18, sin(m) * zacke), Vector3(cos(b) * r * 0.72, y + 0.22, sin(b) * r * 0.72)]
				for t in [[pkt[0], pkt[1]], [pkt[1], pkt[2]]]:
					var no: Vector3 = (t[1] - t[0]).cross(spitze - t[0]).normalized()
					if no.y < 0.0:
						no = -no
					for p in [spitze, t[0], t[1]]:
						var hell: float = 0.6 + e * 0.07 + (0.0 if p == spitze else 0.25)
						st.set_color(Color(hell, hell, hell))
						st.set_normal(no)
						st.add_vertex(p)
		st.commit(netz)
		var m2 := StandardMaterial3D.new()
		m2.albedo_color = Color(0.06, 0.2, 0.1)
		m2.vertex_color_use_as_albedo = true
		m2.cull_mode = BaseMaterial3D.CULL_DISABLED
		m2.roughness = 0.95
		netz.surface_set_material(0, m2)
		var stamm := CylinderMesh.new()
		stamm.bottom_radius = 0.28
		stamm.top_radius = 0.16
		stamm.height = 2.2
		stamm.radial_segments = 7
		var feld := stamm.get_mesh_arrays()
		var v: PackedVector3Array = feld[Mesh.ARRAY_VERTEX]
		for i in v.size():
			v[i].y += 0.7
		feld[Mesh.ARRAY_VERTEX] = v
		netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, feld)
		netz.surface_set_material(1, maser(Color(0.3, 0.18, 0.1), Vector3(1.5, 0.4, 1.5)))
		_netze["tanne"] = netz
	return _netze["tanne"]

## Büschel aus Halmen, UV.y = Höhe
static func halme_netz(n: int, hoch: float, radius: float, breit: float) -> ArrayMesh:
	var k := "halme%s%s%s%s" % [n, hoch, radius, breit]
	if not _netze.has(k):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var z := RandomNumberGenerator.new()
		z.seed = n * 31 + 4
		for i in n:
			var w := z.randf() * TAU
			var p := Vector3(cos(w), 0, sin(w)) * sqrt(z.randf()) * radius
			var q := Vector3(cos(w + 1.7), 0, sin(w + 1.7)) * breit
			var h := hoch * z.randf_range(0.6, 1.0)
			var neig := Vector3(cos(w), 0, sin(w)) * h * z.randf_range(0.05, 0.35)
			for eck in [[p - q, 0.0], [p + q, 0.0], [p + neig + Vector3(0, h, 0), 1.0]]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(0, eck[1]))
				st.add_vertex(eck[0])
		_netze[k] = st.commit()
	return _netze[k]
