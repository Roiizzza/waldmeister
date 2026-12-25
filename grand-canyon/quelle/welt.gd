# Gelände: echte Höhendaten (data/hoehe.bin), sonst ein erzeugter Canyon.
extends Node3D

const N := 501          # Punkte je Seite
const ZELLE := 8.0      # Meter je Feld, 4 x 4 km
const HALB := (N - 1) * ZELLE * 0.5
const CHUNK := 50

var h := PackedFloat32Array()
var echt := false
var lager := Vector3.ZERO

func erzeuge() -> void:
	if not _lade_echt():
		_erzeuge_canyon()
	_flaeche_lager()
	_baue_netz()
	_baue_kollision()
	_baue_deko()
	_baue_modelle()

func _lade_echt() -> bool:
	var f := FileAccess.open("res://data/hoehe.bin", FileAccess.READ)
	if f == null or f.get_length() != N * N * 4:
		return false
	h = f.get_buffer(N * N * 4).to_float32_array()
	var tief := INF
	for v in h:
		tief = min(tief, v)
	for i in h.size():
		h[i] -= tief
	echt = true
	return true

func _erzeuge_canyon() -> void:
	var grob := FastNoiseLite.new()
	grob.seed = 7
	grob.frequency = 0.0012
	grob.fractal_octaves = 4
	var fein := FastNoiseLite.new()
	fein.seed = 11
	fein.frequency = 0.012
	var rampe := FastNoiseLite.new()
	rampe.seed = 23
	rampe.frequency = 0.004
	h.resize(N * N)
	for z in N:
		for x in N:
			var wx := x * ZELLE - HALB
			var wz := z * ZELLE - HALB
			var fluss := 260.0 * sin(wx * 0.0022) + 120.0 * sin(wx * 0.0061) + 420.0
			var d: float = abs(wz - fluss) + grob.get_noise_2d(wx, wz) * 420.0
			var t := clampf((d - 40.0) / 1100.0, 0.0, 1.0) * 5.0
			var stufe := floorf(t)
			# Steile Wände, an manchen Stellen flache Rampen als Wege
			var weich := smoothstep(0.05, 0.35, rampe.get_noise_2d(wx, wz))
			var kante := smoothstep(0.68, 0.92, t - stufe)
			var y := (stufe + lerpf(kante, t - stufe, weich)) * 48.0
			h[z * N + x] = y + fein.get_noise_2d(wx, wz) * 3.0

func _flaeche_lager() -> void:
	var y := hoehe(0, 0)
	for z in N:
		for x in N:
			var r := Vector2(x * ZELLE - HALB, z * ZELLE - HALB).length()
			if r < 90.0:
				var i := z * N + x
				h[i] = lerpf(y, h[i], smoothstep(30.0, 90.0, r))
	lager = Vector3(0, y, 0)

func _punkt(x: int, z: int) -> float:
	return h[clampi(z, 0, N - 1) * N + clampi(x, 0, N - 1)]

# Höhe genau auf den Dreiecken (wie Netz und Kollision)
func hoehe(wx: float, wz: float) -> float:
	var fx := clampf((wx + HALB) / ZELLE, 0.0, N - 1.001)
	var fz := clampf((wz + HALB) / ZELLE, 0.0, N - 1.001)
	var x := int(fx)
	var z := int(fz)
	var u := fx - x
	var v := fz - z
	if u + v <= 1.0:
		return _punkt(x, z) + (_punkt(x + 1, z) - _punkt(x, z)) * u + (_punkt(x, z + 1) - _punkt(x, z)) * v
	return _punkt(x + 1, z + 1) + (_punkt(x, z + 1) - _punkt(x + 1, z + 1)) * (1.0 - u) + (_punkt(x + 1, z) - _punkt(x + 1, z + 1)) * (1.0 - v)

func _farbe(y: float, steil: float) -> Color:
	var schichten := [Color("5e3a30"), Color("a04628"), Color("c4683a"), Color("d99a5b"), Color("eac48c"), Color("8c3f2e")]
	var c: Color = schichten[int(floorf(y / 19.0)) % schichten.size()]
	return c.lerp(Color("b08555"), 0.45) if steil > 0.85 else c.darkened(0.12)

func _normale(x: int, z: int) -> Vector3:
	return Vector3(_punkt(x - 1, z) - _punkt(x + 1, z), 2.0 * ZELLE, _punkt(x, z - 1) - _punkt(x, z + 1)).normalized()

func _baue_netz() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	for cz in range(0, N - 1, CHUNK):
		for cx in range(0, N - 1, CHUNK):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for z in range(cz, cz + CHUNK + 1):
				for x in range(cx, cx + CHUNK + 1):
					var n := _normale(x, z)
					st.set_normal(n)
					st.set_color(_farbe(_punkt(x, z), n.y))
					st.add_vertex(Vector3(x * ZELLE - HALB, _punkt(x, z), z * ZELLE - HALB))
			var b := CHUNK + 1
			for z in CHUNK:
				for x in CHUNK:
					var i := z * b + x
					for j in [i, i + 1, i + b, i + 1, i + b + 1, i + b]:
						st.add_index(j)
			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			mi.material_override = mat
			add_child(mi)

func _baue_kollision() -> void:
	var form := HeightMapShape3D.new()
	form.map_width = N
	form.map_depth = N
	var daten := PackedFloat32Array(h)
	for i in daten.size():
		daten[i] /= ZELLE   # Form wird gleichmäßig mit ZELLE skaliert
	form.map_data = daten
	var koerper := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = form
	cs.scale = Vector3.ONE * ZELLE
	koerper.add_child(cs)
	add_child(koerper)

func _klotz(mesh: Mesh, farbe: Color, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = farbe
	mi.material_override = m
	mi.position = pos
	add_child(mi)
	return mi

func _baue_deko() -> void:
	# Lagerfeuer
	var feuer := CylinderMesh.new()
	feuer.top_radius = 0.0
	feuer.bottom_radius = 0.6
	feuer.height = 1.4
	var f := _klotz(feuer, Color("ff8a1f"), lager + Vector3(0, 0.7, -6))
	f.material_override.emission_enabled = true
	f.material_override.emission = Color("ff6a00")
	var licht := OmniLight3D.new()
	licht.light_color = Color("ff9a3c")
	licht.omni_range = 18.0
	licht.position = lager + Vector3(0, 2, -6)
	add_child(licht)
	# Fluss im erzeugten Canyon
	if not echt:
		var wasser := PlaneMesh.new()
		wasser.size = Vector2(HALB * 2.0, HALB * 2.0)
		_klotz(wasser, Color("3b7f8c"), Vector3(0, 1.0, 0))
	# Büsche
	var busch := SphereMesh.new()
	busch.radius = 1.0
	busch.height = 1.4
	busch.radial_segments = 7
	busch.rings = 4
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = busch
	mm.instance_count = 12000
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in mm.instance_count:
		var x := rng.randf_range(-HALB, HALB)
		var z := rng.randf_range(-HALB, HALB)
		if Vector2(x, z).length() < 25.0:
			x += 60.0
		var s := rng.randf_range(0.5, 1.4)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, s)), Vector3(x, hoehe(x, z) + 0.3, z)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var gruen := StandardMaterial3D.new()
	gruen.albedo_color = Color("5d6b32")
	mmi.material_override = gruen
	add_child(mmi)

# ---------- Modelle aus der Asset-Fabrik ----------
func _grenzen(n: Node, t: Transform3D, teile: Array) -> void:
	if n is Node3D:
		t = t * n.transform
	if n is MeshInstance3D:
		teile.append([n, t * n.get_aabb()])
	for k in n.get_children():
		_grenzen(k, t, teile)

# Stellt ein Modell mit gewünschter Höhe auf den Boden
func _modell(datei: String, x: float, z: float, hoch: float, dreh := 0.0, fest := true, ton := Color.WHITE) -> void:
	var m: Node3D = load("res://modelle/%s.glb" % datei).instantiate()
	var teile: Array = []
	_grenzen(m, Transform3D.IDENTITY, teile)
	var box: AABB = teile[0][1]
	for t in teile:
		box = box.merge(t[1])
		var mi: MeshInstance3D = t[0]
		mi.visibility_range_end = 450.0
		if ton != Color.WHITE:
			for i in mi.mesh.get_surface_count():
				var mat: BaseMaterial3D = mi.mesh.surface_get_material(i).duplicate()
				mat.albedo_color = ton
				mi.set_surface_override_material(i, mat)
	var s := hoch / box.size.y
	var halter := Node3D.new()
	halter.position = Vector3(x, hoehe(x, z) - 0.05, z)
	halter.rotation.y = dreh
	m.scale *= s
	m.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * s
	halter.add_child(m)
	if fest:
		var koerper := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var form := CylinderShape3D.new()
		form.radius = min(box.size.x, box.size.z) * s * 0.3
		form.height = hoch
		cs.shape = form
		cs.position.y = hoch * 0.5
		koerper.add_child(cs)
		halter.add_child(koerper)
	add_child(halter)

func _baue_modelle() -> void:
	# Lager
	_modell("brunnen", 12, 4, 3.2)
	_modell("werkbank", -7, -3, 1.5, 0.8)
	_modell("truhe", -6, 2, 1.0, 1.9)
	_modell("kiste", -8.5, 4, 1.1, 0.3)
	_modell("rucksack", -5, 3.5, 0.7, 2.4, false)
	_modell("wegweiser", -3, 14, 2.4, 3.1)
	_modell("lore", 16, -12, 1.6, 0.6)
	# Wahrzeichen (Bogen ohne Kollision, damit man hindurchgehen kann)
	var sandstein := Color(1.0, 0.66, 0.45)
	_modell("felsbogen", 0, 60, 14.0, 0.0, false, sandstein)
	_modell("felsbogen", -360, 480, 22.0, 0.9, false, sandstein)
	_modell("stele", -240, 320, 4.0)
	_modell("stele", -600, 800, 6.0)
	_modell("stele", -1080, 1440, 8.0)
	# Verstreut
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for eintrag in [["kaktus", 90, 2.0, 4.5], ["baumstumpf", 30, 0.6, 1.2], ["steinhaufen", 30, 1.0, 2.5]]:
		var gesetzt := 0
		while gesetzt < eintrag[1]:
			var x := rng.randf_range(-600.0, 600.0)
			var z := rng.randf_range(-600.0, 600.0)
			# nur auf halbwegs flachem Boden, nicht mitten im Lager
			if Vector2(x, z).length() < 25.0 or abs(hoehe(x + 2, z) - hoehe(x - 2, z)) > 1.5 or abs(hoehe(x, z + 2) - hoehe(x, z - 2)) > 1.5:
				continue
			_modell(eintrag[0], x, z, rng.randf_range(eintrag[2], eintrag[3]), rng.randf() * TAU)
			gesetzt += 1
