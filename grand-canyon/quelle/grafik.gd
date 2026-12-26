# Aussehen: Materialien, Brocken, Wasser mit Spiegelung, Flagge am Lager.
extends Node3D

const WASSER := 1.0

var welt
var spieler
var sonne: DirectionalLight3D
var hoch := true
var wasser_mat: ShaderMaterial
var flagge_mat: ShaderMaterial
var spiegel: SubViewport
var spiegelkamera: Camera3D

static func fels_material(gebacken: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shader/fels.gdshader")
	for t in ["fels_n", "fels_h", "sand_n", "kaustik"]:
		m.set_shader_parameter(t, load("res://textur/%s.png" % t))
	m.set_shader_parameter("wasser", WASSER)
	m.set_shader_parameter("gebacken", gebacken)
	return m

# Fresnel-Randlicht für Figur und Tiere
static func randlicht(m: StandardMaterial3D) -> void:
	m.rim_enabled = true
	m.rim = 0.7
	m.rim_tint = 0.3
	m.roughness = 0.75

func starte() -> void:
	_brocken()
	_wasser()
	_flagge()

func _brocken_form(saat: int) -> ArrayMesh:
	var rausch := FastNoiseLite.new()
	rausch.seed = saat
	rausch.frequency = 0.9
	var kugel := SphereMesh.new()
	kugel.radius = 1.0
	kugel.height = 2.0
	kugel.radial_segments = 11
	kugel.rings = 7
	var a := kugel.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)  # harte Kanten
	for i in idx:
		var p := v[i]
		p *= 1.0 + rausch.get_noise_3dv(p) * 0.7
		p.y *= 0.65
		st.add_vertex(p)
	st.generate_normals()
	return st.commit()

func _brocken() -> void:
	var mat := fels_material(false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for art in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _brocken_form(art + 1)
		var orte: Array = []
		var versuche := 0
		while orte.size() < 260 and versuche < 20000:
			versuche += 1
			# ein Teil liegt rund ums Lager, der Rest weiter draußen
			var weite := 220.0 if orte.size() < 70 else 900.0
			var x := rng.randf_range(-weite, weite)
			var z := rng.randf_range(-weite, weite)
			if Vector2(x, z).length() < 45.0:
				continue
			# bevorzugt am Fuß der Wände
			var gefaelle: float = abs(welt.hoehe(x + 8, z) - welt.hoehe(x - 8, z)) + abs(welt.hoehe(x, z + 8) - welt.hoehe(x, z - 8))
			if gefaelle < 3.0 and rng.randf() > 0.08:
				continue
			var s := rng.randf_range(0.5, 2.0) * (2.5 if rng.randf() > 0.95 else 1.0)
			var b := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))).scaled(Vector3.ONE * s)
			orte.append(Transform3D(b, Vector3(x, welt.hoehe(x, z) + 0.15 * s, z)))
		mm.instance_count = orte.size()
		for i in orte.size():
			mm.set_instance_transform(i, orte[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		add_child(mmi)

func _wasser() -> void:
	if welt.echt:
		return
	wasser_mat = ShaderMaterial.new()
	wasser_mat.shader = load("res://shader/wasser.gdshader")
	wasser_mat.set_shader_parameter("wellen", load("res://textur/sand_n.png"))
	var flaeche := PlaneMesh.new()
	flaeche.size = Vector2(welt.HALB * 2.0, welt.HALB * 2.0)
	var mi := MeshInstance3D.new()
	mi.mesh = flaeche
	mi.material_override = wasser_mat
	mi.position.y = WASSER
	mi.layers = 1 << 1  # nicht im Spiegelbild
	add_child(mi)
	spiegel = SubViewport.new()
	spiegel.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(spiegel)
	spiegelkamera = Camera3D.new()
	spiegelkamera.cull_mask = 0xFFFFF & ~(1 << 1)
	spiegel.add_child(spiegelkamera)
	wasser_mat.set_shader_parameter("spiegel", spiegel.get_texture())

func _flagge() -> void:
	var mast := MeshInstance3D.new()
	var stab := CylinderMesh.new()
	stab.top_radius = 0.06
	stab.bottom_radius = 0.09
	stab.height = 5.0
	mast.mesh = stab
	var holz := StandardMaterial3D.new()
	holz.albedo_color = Color("4a3020")
	mast.material_override = holz
	mast.position = welt.lager + Vector3(5, 2.5, -9)
	add_child(mast)
	var tuch := PlaneMesh.new()
	tuch.size = Vector2(2.4, 1.4)
	tuch.subdivide_width = 16
	tuch.subdivide_depth = 6
	tuch.orientation = PlaneMesh.FACE_Z
	flagge_mat = ShaderMaterial.new()
	flagge_mat.shader = load("res://shader/flagge.gdshader")
	var mi := MeshInstance3D.new()
	mi.mesh = tuch
	mi.material_override = flagge_mat
	mi.position = welt.lager + Vector3(6.25, 4.2, -9)
	add_child(mi)

func _nah_am_wasser(p: Vector3) -> bool:
	for r in [0.0, 60.0, 150.0]:
		for i in 8:
			var q: Vector2 = Vector2.from_angle(i * TAU / 8.0) * r
			if welt.hoehe(p.x + q.x, p.z + q.y) < WASSER:
				return true
	return false

var _pruefen := 0.0
var _nah := false

func _process(dt: float) -> void:
	if flagge_mat:
		flagge_mat.set_shader_parameter("sonnenrichtung", sonne.global_transform.basis.z)
	if spiegel == null:
		return
	_pruefen -= dt
	if _pruefen <= 0.0:
		_pruefen = 0.5
		_nah = _nah_am_wasser(spieler.position)
	var an: bool = hoch and _nah and spieler.position.y > -50.0
	wasser_mat.set_shader_parameter("mit_spiegel", an)
	spiegel.render_target_update_mode = SubViewport.UPDATE_ALWAYS if an else SubViewport.UPDATE_DISABLED
	if not an:
		return
	var k: Camera3D = spieler.kamera
	var groesse := Vector2i(get_viewport().get_visible_rect().size * 0.5)
	if spiegel.size != groesse:
		spiegel.size = groesse
	var t := k.global_transform
	var pos := Vector3(t.origin.x, 2.0 * WASSER - t.origin.y, t.origin.z)
	var blick := -t.basis.z * Vector3(1, -1, 1)
	var oben := t.basis.y * Vector3(-1, 1, -1)
	spiegelkamera.global_transform = Transform3D(Basis.looking_at(blick, oben), pos)
	spiegelkamera.fov = k.fov
	spiegelkamera.far = k.far
