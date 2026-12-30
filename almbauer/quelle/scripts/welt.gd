class_name Welt
extends Node3D
## Zeigt den Stand der Simulation: Berg, Gebäude, Wiesen, Tiere, Wetter, Tageslicht.

const JE_ZELLE := 30
const JE_WEIDE := 44

var a: Alm
var hoch := true
var kamera: Camera3D
var bauer: Dictionary
var kuehe: Array = []
var hund: Dictionary
var wolf: Dictionary
var sonne: DirectionalLight3D
var umgebung: Environment
var himmel: ShaderMaterial
var boden: ShaderMaterial
var halmstoff: ShaderMaterial
var feld_mm: MultiMesh
var heu_mm: MultiMesh
var weide_mm: MultiMesh
var feld_alt: Array = []
var fest: PackedVector3Array
var feld_orte: Array = []
var fensterlicht: Array = []
var gondel: Node3D
var gondel_last: Array = []
var keller_bild: Array = []
var depot_bild: Array = []
var stadel_bild: Array = []
var tropfen: Array = []
var pfeil: Node3D
var almhuette: Node3D
var heinzen_bild: Node3D
var rauch: CPUParticles3D
var regen: CPUParticles3D
var schnee: CPUParticles3D
var spritzer: CPUParticles3D
var blitz := 0.0
var laterne: OmniLight3D
var laerchenstoff: StandardMaterial3D
var adler: Node3D
var zeit := 0.0
var phase := 0.0
var kuh_phase := {}
var _rausch: ImageTexture
var _schnee := 0.0
var _z := RandomNumberGenerator.new()

func h(p: Vector2) -> float:
	return Land.hoehe(p.x, p.y)

func ort3(p: Vector2, dy := 0.0) -> Vector3:
	return Vector3(p.x, h(p) + dy, p.y)

func baue(alm: Alm, hoch_: bool) -> void:
	a = alm
	hoch = hoch_
	_z.seed = 99
	var n := FastNoiseLite.new()
	n.seed = 3
	n.frequency = 0.022
	n.fractal_octaves = 4
	var bild := n.get_seamless_image(256, 256)
	bild.generate_mipmaps()
	_rausch = ImageTexture.create_from_image(bild)
	_umwelt()
	_gelaende()
	_gebaeude()
	_natur()
	_wiesen()
	_tiere()
	_wetterteile()
	aktualisiere(1.0)

func _umwelt() -> void:
	sonne = DirectionalLight3D.new()
	sonne.shadow_enabled = hoch
	sonne.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sonne.directional_shadow_max_distance = 60.0
	sonne.shadow_blur = 1.4
	sonne.shadow_bias = 0.05
	add_child(sonne)
	himmel = ShaderMaterial.new()
	himmel.shader = preload("res://shader/himmel.gdshader")
	himmel.set_shader_parameter("rauschen", _rausch)
	var sky := Sky.new()
	sky.sky_material = himmel
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	umgebung = Environment.new()
	umgebung.background_mode = Environment.BG_SKY
	umgebung.sky = sky
	umgebung.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	umgebung.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	umgebung.tonemap_mode = Environment.TONE_MAPPER_ACES
	umgebung.tonemap_white = 6.0
	umgebung.fog_enabled = true
	umgebung.fog_mode = Environment.FOG_MODE_DEPTH
	umgebung.fog_depth_begin = 45.0
	umgebung.fog_depth_end = 420.0
	umgebung.fog_sky_affect = 0.0
	umgebung.glow_enabled = hoch
	umgebung.glow_intensity = 0.5
	umgebung.glow_hdr_threshold = 1.0
	var we := WorldEnvironment.new()
	we.environment = umgebung
	add_child(we)

func _gelaende() -> void:
	boden = ShaderMaterial.new()
	boden.shader = preload("res://shader/gelaende.gdshader")
	boden.set_shader_parameter("rauschen", _rausch)
	var g := 1.4 if hoch else 2.2
	var xs := int(150.0 / g) + 1
	var zs := int(235.0 / g) + 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in zs:
		var z := -155.0 + j * g
		for i in xs:
			var x := -75.0 + i * g
			var weg := 0.0
			if z < 46.0 and z > -76.0:
				weg = clampf(1.6 - absf(x - Land.weg_x(z)), 0.0, 1.0)
			for hi in Land.HINDERNISSE:
				weg = maxf(weg, clampf((hi.z + 1.6 - Vector2(x, z).distance_to(Vector2(hi.x, hi.y))) * 0.8, 0.0, 1.0))
			# Talweg zwischen Markt, Händler und Bahn
			if absf(z - 45.0) < 1.6 and x > -12.0 and x < 26.0:
				weg = 1.0
			var fels := clampf((absf(x) - 52.0) / 8.0, 0.0, 1.0) + clampf((-z - 104.0) / 14.0, 0.0, 1.0)
			# Steilstufen zwischen Hof und Alm
			if z < -36.0 and z > -58.0 and absf(x - Land.weg_x(z)) > 7.0:
				fels = maxf(fels, 0.25 + 0.75 * clampf(sin(x * 0.19 + sin(z * 0.3) * 2.0) * 1.6 - 0.5, 0.0, 1.0))
			st.set_color(Color(weg, clampf(fels, 0.0, 1.0), 0))
			st.add_vertex(Vector3(x, Land.hoehe(x, z), z))
	for j in zs - 1:
		for i in xs - 1:
			var p := j * xs + i
			for q in [p, p + 1, p + xs, p + 1, p + xs + 1, p + xs]:
				st.add_index(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = boden
	add_child(mi)
	_gipfel()

func _gipfel() -> void:
	var n := FastNoiseLite.new()
	n.seed = 21
	n.frequency = 0.035
	var berge := [[-190.0, -290.0, 120.0, 150.0], [-40.0, -360.0, 170.0, 190.0], [130.0, -300.0, 135.0, 160.0], [250.0, -180.0, 100.0, 130.0],
		[-260.0, -120.0, 95.0, 130.0], [-230.0, 90.0, 70.0, 110.0], [240.0, 80.0, 75.0, 120.0], [30.0, 330.0, 90.0, 170.0]]
	for b in berge:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		const R := 9
		const S := 26
		var punkte := []
		for r in R + 1:
			var t := float(r) / R
			for s in S:
				var w := TAU * s / S
				var rad: float = b[3] * t * (1.0 + n.get_noise_2d(s * 14.0 + b[0], r * 9.0) * 0.7)
				var y: float = b[2] * pow(1.0 - t, 1.25) * (1.0 + n.get_noise_2d(s * 21.0, r * 17.0 + b[1]) * 0.55 * t) - 8.0
				punkte.append(Vector3(b[0] + cos(w) * rad, y + 12.0, b[1] + sin(w) * rad))
		for r in R:
			for s in S:
				var p := r * S + s
				var q := r * S + (s + 1) % S
				for tri in [[p, q, p + S], [q, q + S, p + S]]:
					var mitte: Vector3 = (punkte[tri[0]] + punkte[tri[1]] + punkte[tri[2]]) / 3.0
					var weiss: bool = mitte.y > b[2] * 0.55 + n.get_noise_2d(mitte.x * 3.0, mitte.z * 3.0) * 30.0
					var gruen: bool = mitte.y < b[2] * 0.22
					var farbe := Color(0.9, 0.93, 0.98) if weiss else (Color(0.1, 0.22, 0.14) if gruen else Color(0.3, 0.29, 0.32))
					for i in tri:
						st.set_color(farbe)
						st.add_vertex(punkte[i])
		st.generate_normals()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 1.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _bei(p: Vector2, dy := 0.0) -> Node3D:
	return Modelle.knoten(self, ort3(p, dy))

func _gebaeude() -> void:
	Modelle.haus(_bei(Land.HAUS), 6.4, 5.0, 2.8, fensterlicht, true, 4)
	var stall := Modelle.haus(_bei(Land.STALL), 7.6, 5.4, 2.4, fensterlicht, true, 2)
	Modelle.kiste(stall, Vector3(2.4, 2.1, 0.1), Modelle.stoff(Color(0.07, 0.05, 0.04)), Vector3(0, 1.45, 2.75))
	var stadel := Modelle.haus(_bei(Land.STADEL), 6.2, 4.4, 2.6, fensterlicht, false, 0)
	Modelle.kiste(stadel, Vector3(3.6, 2.2, 0.1), Modelle.stoff(Color(0.07, 0.05, 0.04)), Vector3(0, 1.5, 2.25))
	var heu := Modelle.maser(Color(0.95, 0.76, 0.26), Vector3.ONE * 2.0, 0.14)
	for i in 30:
		var b := Modelle.kiste(stadel, Vector3(0.62, 0.46, 0.7), heu, Vector3(-1.4 + (i % 5) * 0.7, 0.62 + (i / 10) * 0.48, 2.55 + (i / 5 % 2) * 0.74), Vector3(0, sin(i * 7.0) * 0.08, 0))
		stadel_bild.append(b)
	var senn := Modelle.haus(_bei(Land.SENNEREI), 5.0, 3.8, 2.4, fensterlicht, true, 1)
	Modelle.kiste(senn, Vector3(0.7, 1.6, 0.7), Modelle.maser(Color(0.6, 0.58, 0.55), Vector3.ONE), Vector3(1.6, 4.2, -0.6))
	# Käseregal vor der Sennerei
	for i in 2:
		Modelle.kiste(senn, Vector3(1.9, 0.08, 0.6), Modelle.maser(Color(0.5, 0.32, 0.16), Vector3.ONE), Vector3(1.6, 0.75 + i * 0.55, 2.55))
	for i in 12:
		keller_bild.append(Modelle.kaeselaib(senn, Vector3(0.85 + (i % 4) * 0.5, 0.9 + (i / 4) * 0.55 if i < 8 else 0.35, 2.55), 0.22))
	rauch = _partikel(40, 4.0, 0.7, Color(0.9, 0.9, 0.92, 0.5), Vector3(0.6, 0.5, 0))
	rauch.position = ort3(Land.SENNEREI, 5.1) + Vector3(1.6, 0, -0.6)
	rauch.direction = Vector3(0, 1, 0)
	rauch.spread = 12.0
	rauch.initial_velocity_min = 0.8
	rauch.initial_velocity_max = 1.4
	# Markt und Händler
	var markt := Modelle.stand_bude(_bei(Land.MARKT + Vector2(0, 3.5)), Color(0.85, 0.1, 0.1))
	for i in 6:
		Modelle.kaeselaib(markt, Vector3(-1.2 + i * 0.48, 1.12, 0.2), 0.22)
	Modelle.bauer(markt).knoten.position = Vector3(0.5, 0, -1.1)
	markt.rotation.y = PI
	var handel := Modelle.stand_bude(_bei(Land.HAENDLER + Vector2(0, 3.5)), Color(0.1, 0.3, 0.75))
	handel.rotation.y = PI
	var werkzeug := Modelle.maser(Color(0.6, 0.42, 0.2), Vector3.ONE * 3.0)
	for i in 5:
		Modelle.rohr(handel, Vector3(-1.3 + i * 0.65, 1.0, 0.3), Vector3(-1.1 + i * 0.65, 2.3, 0.6), 0.04, werkzeug)
		Modelle.kiste(handel, Vector3(0.45, 0.08, 0.1), Modelle.stoff(Color(0.7, 0.72, 0.75), 0.3, 0.9), Vector3(-1.1 + i * 0.65, 2.3, 0.6), Vector3(0, 0, 0.4))
	_seilbahn()
	_zaun(Land.HEIMWEIDE.grow(1.0), 1)
	_zaun(Rect2(-40, -97, 80, 41), 0)
	# Almhütte (erscheint beim Kauf)
	almhuette = _bei(Land.ALMHUETTE + Vector2(0, -3.5))
	Modelle.haus(almhuette, 6.0, 4.0, 2.2, fensterlicht, true, 2)
	# Heinzen neben den Wiesen
	heinzen_bild = Modelle.knoten(self)
	var stroh := Modelle.maser(Color(0.85, 0.66, 0.22), Vector3.ONE * 2.0, 0.14)
	for p in [Vector2(-17, -26), Vector2(-17, -18), Vector2(-17, -10), Vector2(13, -30), Vector2(13, -20)]:
		var n := Modelle.knoten(heinzen_bild, ort3(p))
		Modelle.rohr(n, Vector3.ZERO, Vector3(0, 2.0, 0), 0.08, werkzeug)
		for i in 3:
			Modelle.ball(n, 0.62 - i * 0.14, stroh, Vector3(0, 0.6 + i * 0.5, 0), Vector3(1, 0.7, 1))
	# Wegweiser und Brunnentrog
	var trog := _bei(Vector2(-1, -2))
	Modelle.kiste(trog, Vector3(2.0, 0.6, 0.8), Modelle.maser(Color(0.45, 0.28, 0.14), Vector3.ONE), Vector3(0, 0.3, 0))
	Modelle.kiste(trog, Vector3(1.8, 0.04, 0.6), Modelle.stoff(Color(0.2, 0.5, 0.75), 0.05, 0.4), Vector3(0, 0.6, 0))

func _zaun(r: Rect2, offen_seite: int) -> void:
	var holz := Modelle.maser(Color(0.45, 0.3, 0.17), Vector3(1.0, 2.0, 1.0))
	var ecken := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for s in 4:
		var von: Vector2 = ecken[s]
		var bis: Vector2 = ecken[(s + 1) % 4]
		var n := int(von.distance_to(bis) / 3.0)
		var vorher: Variant = null
		for i in n + 1:
			var p := von.lerp(bis, float(i) / n)
			# Durchlass für den Weg
			var luecke := (s == 2 if offen_seite == 0 else s == 3) and (absf(p.x - Land.weg_x(p.y)) < 7.0 if offen_seite == 0 else absf(p.y - 16.0) < 5.0)
			if luecke:
				vorher = null
				continue
			var fuss := ort3(p)
			Modelle.rohr(self, fuss, fuss + Vector3(0, 1.15, 0), 0.09, holz, 6)
			if vorher != null:
				for dy in [0.55, 0.95]:
					Modelle.rohr(self, vorher + Vector3(0, dy, 0), fuss + Vector3(0, dy, 0), 0.055, holz, 5)
			vorher = fuss

func _bahnpunkt(t: float) -> Vector3:
	var p := Land.BAHN_HOF.lerp(Land.BAHN_TAL, t)
	var von := h(Land.BAHN_HOF) + 5.2
	var bis := h(Land.BAHN_TAL) + 5.2
	return Vector3(p.x + 1.8, lerpf(von, bis, t) - sin(PI * fmod(t * 2.0, 1.0)) * 0.6, p.y)

func _seilbahn() -> void:
	var stahl := Modelle.stoff(Color(0.4, 0.42, 0.45), 0.35, 0.8)
	var holz := Modelle.maser(Color(0.45, 0.28, 0.14), Vector3(0.4, 1.2, 0.4))
	for p in [Land.BAHN_HOF, Land.BAHN_TAL]:
		var n := _bei(p)
		for sx in [0.4, 3.2]:
			for sz in [-1.0, 1.0]:
				Modelle.rohr(n, Vector3(sx, -0.5, sz), Vector3(sx, 5.6, sz), 0.14, holz)
		Modelle.kiste(n, Vector3(3.6, 0.25, 2.6), Modelle.maser(Color(0.26, 0.17, 0.14), Vector3.ONE), Vector3(1.8, 5.75, 0))
		Modelle.walze(n, 0.55, 0.14, stahl, Vector3(1.8, 5.2, 0), Vector3(0, 0, PI / 2))
	var mast := _bahnpunkt(0.5)
	var fuss := Vector2(mast.x, mast.z)
	for s in [-1.0, 1.0]:
		Modelle.rohr(self, ort3(fuss + Vector2(s * 1.4, 0)), mast + Vector3(s * 0.25, 0.3, 0), 0.12, stahl)
	Modelle.kiste(self, Vector3(1.6, 0.18, 0.4), stahl, mast + Vector3(0, 0.3, 0))
	for i in 24:
		Modelle.rohr(self, _bahnpunkt(i / 24.0), _bahnpunkt((i + 1) / 24.0), 0.04, stahl, 5)
	gondel = Modelle.knoten(self)
	Modelle.rohr(gondel, Vector3.ZERO, Vector3(0, -1.2, 0), 0.05, stahl)
	var rot := Modelle.stoff(Color(0.82, 0.1, 0.08), 0.35, 0.2)
	Modelle.kiste(gondel, Vector3(1.6, 0.14, 1.6), rot, Vector3(0, -2.55, 0))
	for sx in [-0.75, 0.75]:
		for sz in [-0.75, 0.75]:
			Modelle.rohr(gondel, Vector3(sx, -2.55, sz), Vector3(sx, -1.85, sz), 0.05, rot)
			Modelle.rohr(gondel, Vector3(sx, -1.85, sz), Vector3(0, -1.2, 0), 0.03, stahl, 5)
		Modelle.kiste(gondel, Vector3(0.07, 0.07, 1.6), rot, Vector3(sx, -1.85, 0))
		Modelle.kiste(gondel, Vector3(1.6, 0.07, 0.07), rot, Vector3(0, -1.85, sx))
	for i in 8:
		gondel_last.append(Modelle.kaeselaib(gondel, Vector3((i % 2) * 0.62 - 0.31, -2.32 + (i / 4) * 0.22, (i / 2 % 2) * 0.62 - 0.31), 0.28))
	for i in 10:
		var d := _bei(Land.BAHN_TAL)
		depot_bild.append(Modelle.kaeselaib(d, Vector3(-0.6 - (i % 3) * 0.55, 0.2 + (i / 3) * 0.22, 1.6), 0.26))

func _streue(netz: Mesh, stoff_: Material, orte: Array, gmin: float, gmax: float, schatten: bool, farbe: Callable) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = netz
	mm.instance_count = orte.size()
	for i in orte.size():
		var g := _z.randf_range(gmin, gmax)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _z.randf() * TAU).scaled(Vector3(g, g * _z.randf_range(0.85, 1.2), g)), orte[i]))
		mm.set_instance_color(i, farbe.call())
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if stoff_:
		mi.material_override = stoff_
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if schatten else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm

func _frei(p: Vector2, rand_: float) -> bool:
	for f in Land.FELDER:
		if f.grow(rand_).has_point(p):
			return false
	for f in [Land.HEIMWEIDE, Land.ALM]:
		if f.grow(rand_).has_point(p):
			return false
	for hi in Land.HINDERNISSE:
		if p.distance_to(Vector2(hi.x, hi.y)) < hi.z + 2.0 + rand_:
			return false
	if p.y < 46.0 and p.y > -76.0 and absf(p.x - Land.weg_x(p.y)) < 2.5 + rand_:
		return false
	if p.x > 2.0 and p.x < 30.0 and p.y > -10.0 and p.y < 50.0 and absf(p.x - (8.0 + (p.y + 6.0) * 0.32)) < 4.0 + rand_:
		return false
	return not (absf(p.y - 47.0) < 6.0 and p.x > -16.0 and p.x < 30.0)

func _natur() -> void:
	var tannen := []
	var laerchen := []
	var felsen := []
	var versuche := 0
	while tannen.size() + laerchen.size() < (520 if hoch else 260) and versuche < 9000:
		versuche += 1
		var p := Vector2(_z.randf_range(-72, 72), _z.randf_range(-118, 72))
		var rand_wald := absf(p.x) > 45.0 or p.y < -103.0 or p.y > 57.0
		var hang := p.y < -34.0 and p.y > -56.0
		if (rand_wald or hang or (_z.randf() < 0.06 and _frei(p, 3.0))) and _frei(p, 2.0):
			(laerchen if _z.randf() < 0.22 else tannen).append(ort3(p, -0.2))
	for i in 260:
		var p := Vector2(_z.randf_range(-60, 60), _z.randf_range(-110, 58))
		if _frei(p, 0.5):
			felsen.append(ort3(p, -0.1))
	var tanne := Modelle.tanne_netz()
	_streue(tanne, null, tannen, 0.7, 1.35, hoch, func(): var t := _z.randf_range(0.8, 1.15); return Color(t, t, t))
	var laerche: ArrayMesh = tanne.duplicate()
	laerchenstoff = (tanne.surface_get_material(0) as StandardMaterial3D).duplicate()
	laerche.surface_set_material(0, laerchenstoff)
	_streue(laerche, null, laerchen, 0.65, 1.15, hoch, func(): return Color.WHITE)
	var brocken := SphereMesh.new()
	brocken.radius = 0.6
	brocken.height = 0.8
	brocken.radial_segments = 7
	brocken.rings = 4
	_streue(brocken, Modelle.maser(Color(0.55, 0.53, 0.5), Vector3.ONE * 0.7, 0.09), felsen, 0.4, 1.8, hoch, func(): return Color.WHITE)
	# Bergsee auf der Alm
	var see := Modelle.walze(self, 7.0, 0.3, Modelle.stoff(Color(0.08, 0.38, 0.52), 0.04, 0.6), ort3(Vector2(46, -76), 0.25), Vector3.ZERO, -1.0, 28)
	see.scale = Vector3(1.0, 1.0, 1.5)
	# Kurzgras und Blumen
	halmstoff = ShaderMaterial.new()
	halmstoff.shader = preload("res://shader/gras.gdshader")
	var gras := []
	var blumen := []
	var menge := 5200 if hoch else 1800
	while gras.size() < menge:
		var p := Vector2(_z.randf_range(-48, 48), _z.randf_range(-100, 56))
		if Land.in_feld(p) or not _frei_gras(p):
			continue
		gras.append(ort3(p))
		if _z.randf() < 0.07:
			blumen.append(ort3(p))
	_streue(Modelle.halme_netz(9, 0.36, 0.34, 0.035), halmstoff, gras, 0.7, 1.4, false, func(): return Color(0.2, 0.42, 0.09).lerp(Color(0.42, 0.6, 0.16), _z.randf()))
	var bluete := SphereMesh.new()
	bluete.radius = 0.07
	bluete.height = 0.07
	bluete.radial_segments = 6
	bluete.rings = 3
	var bm := StandardMaterial3D.new()
	bm.vertex_color_use_as_albedo = true
	bm.roughness = 0.6
	var orte := []
	for p in blumen:
		for i in 4:
			orte.append(p + Vector3(_z.randf_range(-0.4, 0.4), 0.3, _z.randf_range(-0.4, 0.4)))
	var blumen_farben := [Color(1, 1, 1), Color(1.0, 0.82, 0.08), Color(0.18, 0.28, 0.9), Color(0.95, 0.25, 0.5)]
	_blumen = _streue(bluete, bm, orte, 0.8, 1.3, false, func(): return blumen_farben[_z.randi() % 4])
	# Adler
	adler = Modelle.knoten(self)
	var braun := Modelle.stoff(Color(0.2, 0.13, 0.08))
	Modelle.ball(adler, 0.35, braun, Vector3.ZERO, Vector3(0.7, 0.6, 1.8))
	for s in [-1.0, 1.0]:
		Modelle.kiste(adler, Vector3(1.8, 0.05, 0.55), braun, Vector3(s * 0.95, 0.05, 0), Vector3(0, 0, s * 0.12))

var _blumen: MultiMesh
var _blumen_mi_an := true

func _frei_gras(p: Vector2) -> bool:
	for hi in Land.HINDERNISSE:
		if p.distance_to(Vector2(hi.x, hi.y)) < hi.z + 1.0:
			return false
	if p.y < 46.0 and p.y > -76.0 and absf(p.x - Land.weg_x(p.y)) < 1.8:
		return false
	return not (absf(p.y - 45.0) < 2.0 and p.x > -12.0 and p.x < 26.0)

func _wiesen() -> void:
	var halm := Modelle.halme_netz(11, 0.95, 0.42, 0.035)
	var orte := []
	for c in a.felder:
		for i in JE_ZELLE:
			# Raster mit Zufall, damit die Wiese dicht ist
			var p := Vector2(c.x - 2.0 + (i % 5 + _z.randf_range(0.15, 0.85)) * 0.8, c.z - 2.0 + (i / 5 + _z.randf_range(0.15, 0.85)) * 0.667)
			orte.append(ort3(p))
	feld_orte = orte
	feld_mm = _streue(halm, halmstoff, orte, 0.8, 1.2, false, func(): return Color(0.4, 0.6, 0.15))
	var haufen := SphereMesh.new()
	haufen.radius = 0.5
	haufen.height = 1.0
	haufen.radial_segments = 8
	haufen.rings = 4
	var hm := StandardMaterial3D.new()
	hm.vertex_color_use_as_albedo = true
	hm.roughness = 0.95
	hm.albedo_texture = _rausch
	hm.uv1_scale = Vector3(5, 14, 1)
	var horte := []
	for c in a.felder:
		for i in 5:
			var p := Vector2(c.x + [-1.1, 1.1, 0.0, -1.2, 1.0][i], c.z + [-1.0, -0.9, 0.1, 1.1, 1.0][i])
			horte.append(ort3(p, 0.02))
	fest = PackedVector3Array(horte)
	heu_mm = _streue(haufen, hm, horte, 1.0, 1.0, false, func(): return Color.WHITE)
	var worte := []
	for c in a.weide:
		for i in JE_WEIDE:
			worte.append(ort3(Vector2(c.x + _z.randf_range(-3.5, 3.5), c.z + _z.randf_range(-3.5, 3.5))))
	weide_mm = _streue(Modelle.halme_netz(8, 0.5, 0.4, 0.035), halmstoff, worte, 0.8, 1.2, false, func(): return Color(0.34, 0.55, 0.14))
	_weide_orte = worte
	feld_alt.resize(a.felder.size())

var _weide_orte: Array = []
var _weide_alt := {}

func _zeige_wiesen(herbst: float) -> void:
	for i in a.felder.size():
		var c: Dictionary = a.felder[i]
		var schluessel := "%d_%d_%d_%d" % [int(c.gemaeht), int(c.gras * 12.0), int(c.trocken * 10.0), int(herbst * 4.0)]
		if feld_alt[i] == schluessel:
			continue
		feld_alt[i] = schluessel
		var reif: bool = c.gras > 0.6
		var gruen := Color(0.22, 0.46, 0.1).lerp(Color(0.62, 0.66, 0.2), clampf((c.gras - 0.5) * 2.0, 0.0, 1.0)).lerp(Color(0.6, 0.45, 0.14), herbst)
		var hoch_: float = 0.12 if c.gemaeht else 0.14 + c.gras * (1.0 if reif else 0.6)
		for j in JE_ZELLE:
			var k := i * JE_ZELLE + j
			var b := Basis(Vector3.UP, j * 2.4 + i).scaled(Vector3(1.0, hoch_, 1.0))
			feld_mm.set_instance_transform(k, Transform3D(b, feld_orte[k]))
			feld_mm.set_instance_color(k, Color(0.5, 0.52, 0.24) if c.gemaeht else gruen)
		var farbe := Color(0.24, 0.4, 0.08).lerp(Color(0.92, 0.68, 0.2), c.trocken)
		for j in 5:
			var k := i * 5 + j
			var g: float = (1.15 + c.trocken * 0.25) if c.gemaeht else 0.0
			heu_mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, j * 1.7 + i).scaled(Vector3(g * 1.0, g * 0.8, g * 0.6)), fest[k]))
			heu_mm.set_instance_color(k, farbe * (1.12 if c.trocken >= 1.0 else 1.0))
	for i in a.weide.size():
		var c: Dictionary = a.weide[i]
		var s := "%d_%d" % [int(c.gras * 8.0), int(herbst * 4.0)]
		if _weide_alt.get(i) == s:
			continue
		_weide_alt[i] = s
		var farbe := Color(0.36, 0.3, 0.12).lerp(Color(0.3, 0.56, 0.13), c.gras).lerp(Color(0.62, 0.42, 0.12), herbst)
		for j in JE_WEIDE:
			var k := i * JE_WEIDE + j
			weide_mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, j * 1.9).scaled(Vector3(1, 0.25 + c.gras * 0.85, 1)), _weide_orte[k]))
			weide_mm.set_instance_color(k, farbe)

func _tiere() -> void:
	bauer = Modelle.bauer(self)
	hund = Modelle.hund(self)
	wolf = Modelle.hund(self, true)
	laterne = OmniLight3D.new()
	laterne.light_color = Color(1.0, 0.72, 0.35)
	laterne.omni_range = 14.0
	bauer.knoten.add_child(laterne)
	laterne.position = Vector3(0.6, 1.4, -0.4)
	pfeil = Modelle.knoten(self)
	var gold := Modelle.leuchten(Color(1.0, 0.78, 0.1), 1.4)
	Modelle.walze(pfeil, 0.5, 0.8, gold, Vector3(0, 0, 0), Vector3(PI, 0, 0), 0.0, 4)
	Modelle.walze(pfeil, 0.17, 0.6, gold, Vector3(0, 0.65, 0), Vector3.ZERO, -1.0, 6)

func _kuh_dazu() -> void:
	var i := kuehe.size()
	var m := Modelle.kuh(self, i)
	m.knoten.scale = Vector3.ONE * _z.randf_range(0.92, 1.06)
	var t := Modelle.ball(self, 0.18, Modelle.leuchten(Color(0.85, 0.95, 1.0), 1.3), Vector3.ZERO, Vector3(1, 1.3, 1))
	Modelle.walze(t, 0.75, 0.9, Modelle.leuchten(Color(0.85, 0.95, 1.0), 1.3), Vector3(0, 0.8, 0), Vector3.ZERO, 0.0)
	tropfen.append(t)
	kuehe.append(m)

func _partikel(anzahl: int, leben: float, groesse: float, farbe: Color, schwere: Vector3) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * groesse
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	var im := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			im.set_pixel(x, y, Color(1, 1, 1, clampf((1.0 - Vector2(x - 15.5, y - 15.5).length() / 15.5) * 1.5, 0.0, 1.0)))
	m.albedo_texture = ImageTexture.create_from_image(im)
	q.material = m
	c.mesh = q
	c.amount = anzahl
	c.lifetime = leben
	c.preprocess = leben
	c.color = farbe
	c.gravity = schwere
	var kurve := Gradient.new()
	kurve.set_color(0, Color.WHITE)
	kurve.set_color(1, Color(1, 1, 1, 0))
	c.color_ramp = kurve
	c.local_coords = false
	c.emitting = false
	add_child(c)
	return c

func _wetterteile() -> void:
	regen = _partikel(700 if hoch else 300, 0.9, 1.0, Color(0.75, 0.84, 1.0, 0.55), Vector3(0, -20, 0))
	(regen.mesh as QuadMesh).size = Vector2(0.035, 0.7)
	schnee = _partikel(600 if hoch else 260, 5.0, 0.14, Color(1, 1, 1, 0.95), Vector3(0, -0.4, 0))
	for p in [regen, schnee]:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(22, 1, 18)
		p.direction = Vector3(0, -1, 0)
		p.spread = 6.0
	regen.initial_velocity_min = 9.0
	regen.initial_velocity_max = 13.0
	schnee.initial_velocity_min = 1.2
	schnee.initial_velocity_max = 2.4
	schnee.spread = 25.0
	spritzer = _partikel(30, 0.6, 0.16, Color(0.85, 0.85, 0.35, 0.95), Vector3(0, -9, 0))
	spritzer.preprocess = 0.0
	spritzer.direction = Vector3(0, 1, 0)
	spritzer.spread = 60.0
	spritzer.initial_velocity_min = 1.5
	spritzer.initial_velocity_max = 4.0

## Halme und Krümel, die beim Mähen fliegen
func staub(p: Vector2) -> void:
	spritzer.position = ort3(p, 0.5)
	spritzer.restart()
	spritzer.emitting = true
	spritzer.one_shot = true

# ---------- jedes Bild ----------

func aktualisiere(dt: float) -> void:
	zeit += dt
	var j := a.jahreszeit()
	var herbst: float = 1.0 if j == 2 else 0.0
	_schnee = move_toward(_schnee, 1.0 if j == 3 else (0.0), dt * 0.5)
	boden.set_shader_parameter("schnee", _schnee)
	boden.set_shader_parameter("gras", [Color(0.26, 0.54, 0.13), Color(0.30, 0.50, 0.12), Color(0.52, 0.40, 0.12), Color(0.3, 0.38, 0.14)][j])
	boden.set_shader_parameter("nass", 1.0 if a.wetter in ["regen", "gewitter"] else 0.0)
	halmstoff.set_shader_parameter("schnee", _schnee)
	halmstoff.set_shader_parameter("wind", a.wind)
	laerchenstoff.albedo_color = [Color(0.18, 0.42, 0.1), Color(0.1, 0.3, 0.1), Color(0.86, 0.52, 0.06), Color(0.3, 0.24, 0.18)][j]
	_zeige_wiesen(herbst)
	_zeige_blumen(j <= 1)
	_licht(dt)
	_zeige_figuren(dt)
	_zeige_dinge(dt)

func _zeige_blumen(an: bool) -> void:
	if an != _blumen_mi_an:
		_blumen_mi_an = an
		_blumen.visible_instance_count = -1 if an else 0

func _licht(dt: float) -> void:
	var t := a.tagzeit
	var nacht := clampf((t - 0.72) / 0.1, 0.0, 1.0) - clampf((t - 0.95) / 0.05, 0.0, 1.0)
	var abend := clampf(1.0 - absf(t - 0.72) / 0.14, 0.0, 1.0) + clampf(1.0 - t / 0.1, 0.0, 1.0) * 0.6
	var truebe: float = {"sonne": 0.0, "wolken": 0.35, "regen": 0.75, "gewitter": 1.0, "nebel": 0.65, "schnee": 0.55}[a.wetter]
	var lauf := clampf(t / 0.75, 0.0, 1.0)
	var hoehe_ := 0.28 + sin(lauf * PI) * 0.75
	var richtung := Vector3(cos(lauf * PI) * 0.8, hoehe_, 0.35).normalized()
	if nacht > 0.5:
		richtung = Vector3(-0.3, 0.75, -0.55).normalized()
	sonne.look_at_from_position(Vector3.ZERO, -richtung, Vector3.UP)
	var farbe := Color(1.0, 0.95, 0.86).lerp(Color(1.0, 0.6, 0.3), abend).lerp(Color(0.5, 0.62, 1.0), nacht)
	blitz = maxf(0.0, blitz - dt * 3.0)
	sonne.light_color = farbe
	sonne.light_energy = lerpf(1.3, 0.35, truebe * 0.7) * lerpf(1.0, 0.55, nacht) + blitz * 2.0
	var zenit := Color(0.08, 0.32, 0.74).lerp(Color(0.2, 0.2, 0.45), abend).lerp(Color(0.33, 0.37, 0.44), truebe).lerp(Color(0.012, 0.02, 0.08), nacht)
	var horizont := Color(0.66, 0.82, 0.96).lerp(Color(1.0, 0.58, 0.32), abend).lerp(Color(0.56, 0.6, 0.66), truebe).lerp(Color(0.06, 0.1, 0.22), nacht)
	himmel.set_shader_parameter("zenit", zenit)
	himmel.set_shader_parameter("horizont", horizont)
	himmel.set_shader_parameter("wolke", Color(1, 1, 1).lerp(Color(1.0, 0.7, 0.55), abend).lerp(Color(0.45, 0.48, 0.55), truebe).lerp(Color(0.1, 0.13, 0.22), nacht))
	himmel.set_shader_parameter("dichte", lerpf(0.32, 1.0, truebe))
	himmel.set_shader_parameter("sterne", nacht * (1.0 - truebe))
	himmel.set_shader_parameter("blitz", blitz)
	umgebung.ambient_light_color = Color(0.62, 0.74, 0.95).lerp(Color(0.72, 0.75, 0.8), truebe).lerp(Color(0.42, 0.52, 0.85), nacht)
	umgebung.ambient_light_energy = 0.75 + nacht * 0.4 + blitz
	umgebung.fog_light_color = horizont
	var nebel: bool = a.wetter == "nebel"
	umgebung.fog_depth_begin = move_toward(umgebung.fog_depth_begin, 8.0 if nebel else 45.0, dt * 25.0)
	umgebung.fog_depth_end = move_toward(umgebung.fog_depth_end, 75.0 if nebel else (200.0 if truebe > 0.5 else 430.0), dt * 200.0)
	for m in fensterlicht:
		m.emission_energy_multiplier = nacht * 2.2
	laterne.light_energy = nacht * 2.0

func _gehe(beine: Array, p: float, staerke: float) -> void:
	for i in beine.size():
		var v := PI if i == 1 or i == 2 else 0.0
		beine[i].rotation.x = sin(p + v) * 0.55 * staerke

func _zeige_figuren(dt: float) -> void:
	# Bauer
	var n: Node3D = bauer.knoten
	n.position = ort3(a.ort)
	n.rotation.y = -a.blick
	phase += a.tempo * dt * 1.5
	var w := clampf(a.tempo / 5.0, 0.0, 1.0)
	bauer.beine[0].rotation.x = sin(phase) * 0.7 * w
	bauer.beine[1].rotation.x = -sin(phase) * 0.7 * w
	var arm := sin(phase) * 0.5 * w
	var art := a.arbeit_art
	var maehen := art == "maehen"
	var motor: bool = a.habe.has("maeher")
	bauer.sense.visible = maehen and not motor
	bauer.maeher.visible = maehen and motor
	if maehen and not motor:
		var s := sin(zeit * 9.0)
		bauer.sense.rotation.y = s * 0.9
		bauer.arme[0].rotation = Vector3(1.0, s * 0.5, 0)
		bauer.arme[1].rotation = Vector3(1.0, s * 0.5, 0)
	elif art == "melken" or art == "wenden":
		var s := sin(zeit * 14.0) * 0.25
		bauer.arme[0].rotation = Vector3(1.1 + s, 0, 0)
		bauer.arme[1].rotation = Vector3(1.1 - s, 0, 0)
	elif maehen:
		bauer.arme[0].rotation = Vector3(0.8, 0, 0)
		bauer.arme[1].rotation = Vector3(0.8, 0, 0)
	else:
		bauer.arme[0].rotation = Vector3(-arm + (0.9 if a.rufe > 0.0 else 0.0), 0, 0)
		bauer.arme[1].rotation = Vector3(arm + (2.4 if a.rufe > 0.0 else 0.0), 0, 0)
	var voll := int(ceil(float(a.trage_heu)))
	for i in bauer.heu.size():
		bauer.heu[i].visible = i < voll
	bauer.kanne.visible = a.trage_milch > 0
	n.visible = not a.bahn.mit
	# Kühe
	while kuehe.size() < a.kuehe.size():
		_kuh_dazu()
	for i in kuehe.size():
		var da := i < a.kuehe.size()
		kuehe[i].knoten.visible = da
		tropfen[i].visible = false
		if not da:
			continue
		var k: Dictionary = a.kuehe[i]
		var m: Dictionary = kuehe[i]
		var kn: Node3D = m.knoten
		kn.position = kn.position.lerp(ort3(k.ort), 1.0 if kn.position.distance_to(ort3(k.ort)) > 8.0 else minf(1.0, dt * 14.0))
		kn.rotation.y = lerp_angle(kn.rotation.y, -k.blick, minf(1.0, dt * 6.0))
		kuh_phase[i] = kuh_phase.get(i, i * 1.7) + k.tempo * dt * 2.6
		_gehe(m.beine, kuh_phase[i], clampf(k.tempo / 2.0, 0.0, 1.0))
		var senk: float = -0.85 if k.frisst and k.tempo < 0.3 else 0.0
		m.hals.rotation.x = lerpf(m.hals.rotation.x, senk + (sin(zeit * 5.0 + i) * 0.06 if senk != 0.0 else sin(zeit * 0.8 + i) * 0.05), minf(1.0, dt * 3.0))
		m.schmuck.visible = a.jahreszeit() == 2 and k.stall
		if k.milch >= 1.0:
			tropfen[i].visible = true
			tropfen[i].position = kn.position + Vector3(0, 2.7 + sin(zeit * 3.0 + i) * 0.12, 0)
	# Hund und Wolf
	var hn: Node3D = hund.knoten
	hn.visible = a.habe.has("hund")
	var ziel := ort3(a.hund.ort)
	var d := ziel - hn.position
	d.y = 0.0
	if d.length() > 0.04:
		hn.rotation.y = atan2(-d.x, -d.z)
		_gehe(hund.beine, zeit * 16.0, 1.0)
	else:
		_gehe(hund.beine, 0.0, 0.0)
	hn.position = ziel
	var wn: Node3D = wolf.knoten
	wn.visible = a.wolf.da
	if a.wolf.da:
		var zw := ort3(a.wolf.ort)
		var dw := zw - wn.position
		if Vector2(dw.x, dw.z).length() > 0.01:
			wn.rotation.y = atan2(-dw.x, -dw.z)
		wn.position = zw
		_gehe(wolf.beine, zeit * 9.0, 0.8)

func gondel_t() -> float:
	var t: float = a.bahn.t if a.bahn.faehrt else 0.0
	return t if a.bahn.seite == 0 else 1.0 - t

func _zeige_dinge(dt: float) -> void:
	gondel.position = _bahnpunkt(gondel_t())
	gondel.rotation.z = sin(zeit * 1.7) * a.wind * 0.12
	gondel.rotation.x = sin(zeit * 2.3) * (0.06 if a.bahn.faehrt else 0.015)
	for i in gondel_last.size():
		gondel_last[i].visible = i < ceili(a.bahn.ladung.size() / 2.0)
	for i in keller_bild.size():
		keller_bild[i].visible = i < a.keller.size()
	for i in depot_bild.size():
		depot_bild[i].visible = i < a.depot.size()
	for i in stadel_bild.size():
		stadel_bild[i].visible = i < ceili(a.heu / 2.0)
	almhuette.visible = a.habe.has("huette")
	heinzen_bild.visible = a.habe.has("heinzen")
	rauch.emitting = a.lager_milch >= 3
	var p := ort3(a.ort, 9.0)
	regen.position = p + Vector3(0, 0, -5)
	schnee.position = p + Vector3(0, -2, -5)
	regen.emitting = a.wetter in ["regen", "gewitter"]
	schnee.emitting = a.wetter == "schnee"
	regen.gravity.x = a.wind * 7.0
	adler.position = Vector3(cos(zeit * 0.11) * 40.0, 46.0 + sin(zeit * 0.3) * 3.0, -50.0 + sin(zeit * 0.11) * 40.0)
	adler.rotation.y = -zeit * 0.11
	var ziel := a.auftrag_ziel()
	pfeil.visible = ziel != Vector2.INF and a.ort.distance_to(ziel) > 3.0
	if pfeil.visible:
		pfeil.position = ort3(ziel, 5.0 + sin(zeit * 4.0) * 0.35)
		pfeil.rotation.y = zeit * 2.0
