extends Node3D
## Ablauf, Meer, Kamera, Gischt, Ton und Speichern.

const DATEI := "user://riesenwelle-stand.cfg"
const STIMMUNG := {
	"lagune": {"sonne": Vector3(0.45, 0.55, -0.70), "horizont": Color(0.76, 0.91, 0.95), "zenit": Color(0.09, 0.45, 0.82), "farbe": Color(1.0, 0.97, 0.88), "wolken": Color(1.0, 1.0, 1.0), "dichte": 0.33, "tief": Color(0.0, 0.20, 0.32), "flach": Color(0.04, 0.76, 0.66), "licht": Color(1.0, 0.97, 0.9), "umgebung": Color(0.65, 0.8, 0.95)},
	"mond": {"sonne": Vector3(0.35, 0.34, -0.87), "horizont": Color(0.10, 0.17, 0.33), "zenit": Color(0.008, 0.015, 0.07), "farbe": Color(0.68, 0.80, 1.0), "wolken": Color(0.16, 0.22, 0.38), "dichte": 0.38, "tief": Color(0.0, 0.02, 0.07), "flach": Color(0.05, 0.40, 0.55), "licht": Color(0.66, 0.76, 1.0), "umgebung": Color(0.32, 0.42, 0.7)},
	"azur": {"sonne": Vector3(0.55, 0.42, -0.72), "horizont": Color(0.70, 0.86, 0.96), "zenit": Color(0.04, 0.30, 0.72), "farbe": Color(1.0, 0.94, 0.80), "wolken": Color(1.0, 1.0, 1.0), "dichte": 0.40, "tief": Color(0.0, 0.10, 0.24), "flach": Color(0.0, 0.62, 0.62), "licht": Color(1.0, 0.95, 0.85), "umgebung": Color(0.62, 0.75, 0.95)},
	"sturm": {"sonne": Vector3(0.3, 0.35, -0.89), "horizont": Color(0.42, 0.49, 0.55), "zenit": Color(0.10, 0.13, 0.19), "farbe": Color(0.75, 0.82, 0.92), "wolken": Color(0.55, 0.60, 0.68), "dichte": 0.86, "tief": Color(0.01, 0.07, 0.11), "flach": Color(0.10, 0.42, 0.40), "licht": Color(0.72, 0.80, 0.90), "umgebung": Color(0.55, 0.62, 0.75)},
	"monster": {"sonne": Vector3(0.72, 0.13, -0.68), "horizont": Color(1.0, 0.56, 0.32), "zenit": Color(0.10, 0.14, 0.38), "farbe": Color(1.0, 0.66, 0.32), "wolken": Color(0.86, 0.45, 0.45), "dichte": 0.52, "tief": Color(0.02, 0.06, 0.17), "flach": Color(0.04, 0.46, 0.48), "licht": Color(1.0, 0.70, 0.48), "umgebung": Color(0.55, 0.45, 0.70)},
}

var zustand := "titel"
var nr := 0
var welle: Welle
var f: Surfer
var welt: Node3D
var modell: Dictionary
var meer: MeshInstance3D
var meerstoff_: ShaderMaterial
var lippe: MeshInstance3D
var stoffe: Array = []       # alle Stoffe, die die Wellenwerte brauchen
var kamera: Camera3D
var hud: Hud
var ton: Ton
var bild: ShaderMaterial
var sonnenlicht: DirectionalLight3D
var umgebung: Environment
var g_lippe: CPUParticles3D
var g_kamm: CPUParticles3D
var g_walze: CPUParticles3D
var g_brett: CPUParticles3D
var g_platsch: CPUParticles3D
var regen: CPUParticles3D
var spur: ImmediateMesh
var spur_punkte: Array = []
var dinge_knoten := {}
var moewen: Array = []
var delfine: Array = []
var bester := [0, 0, 0, 0, 0]
var medaillen := [0, 0, 0, 0, 0]
var geschafft := [false, false, false, false, false]
var kw: KiteWelt          # gesetzt, solange gekitet wird
var kite_nr := 0
var kite_bester := [0, 0, 0]
var kite_hoch := [0.0, 0.0, 0.0]
var level := -1            # laufende Herausforderung, -1 = freie Fahrt
var sterne := [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
var level_ok := false
var level_sterne := 0
var neigen := true          # Kite mit Handy-Neigung steuern
var neig_mitte := 0.0
var _ohne_sensor := 0.0
var hoch := true
var testlauf := false
var neu_rekord := false
var zeit := 0.0
var wackel := 0.0
var unter := 0.0
var blitz := 0.0
var _blitz_in := 4.0
var grab_anteil := 0.0
var zeitlupe := 1.0
var _platsch_zeit := 0.0
var _ende_t := 0.0
var _fps_zeit := 0.0
var _fps_bilder := 0
var _punktbild: ImageTexture
var _rausch: ImageTexture
var _kraeusel: ImageTexture

func _ready() -> void:
	DisplayServer.window_set_title("Riesenwelle")
	var c := ConfigFile.new()
	var ton_an := true
	if c.load(DATEI) == OK:
		bester = c.get_value("s", "bester", bester)
		medaillen = c.get_value("s", "medaillen", medaillen)
		geschafft = c.get_value("s", "geschafft", geschafft)
		hoch = c.get_value("s", "hoch", true)
		kite_bester = c.get_value("s", "kite_bester", kite_bester)
		kite_hoch = c.get_value("s", "kite_hoch", kite_hoch)
		neigen = c.get_value("s", "neigen", true)
		sterne = c.get_value("s", "sterne", sterne)
		# ältere Spielstände kennen nur drei Wellen
		while bester.size() < Welle.DATEN.size():
			bester.append(0)
			medaillen.append(0)
			geschafft.append(false)
		ton_an = c.get_value("s", "ton", true)
	if neigen:
		Neigung.start()
	_rausch = _rauschbild(0.018, false, 5)
	_kraeusel = _rauschbild(0.03, true, 11)
	ton = Ton.new()
	add_child(ton)
	ton.an = ton_an
	kamera = Camera3D.new()
	kamera.far = 1500.0
	add_child(kamera)
	var ebene := CanvasLayer.new()
	ebene.layer = 1
	add_child(ebene)
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bild = ShaderMaterial.new()
	bild.shader = preload("res://shader/bild.gdshader")
	rect.material = bild
	ebene.add_child(rect)
	var oben := CanvasLayer.new()
	oben.layer = 2
	add_child(oben)
	hud = Hud.new()
	hud.spiel = self
	hud.knopf.connect(_knopf)
	oben.add_child(hud)
	lade(0)

## Nahtloses Rauschen, sofort berechnet (NoiseTexture2D wäre erst später fertig)
func _rauschbild(freq: float, normal: bool, saat: int) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = saat
	n.frequency = freq
	n.fractal_octaves = 4
	var im := n.get_seamless_image(256, 256)
	if normal:
		im.convert(Image.FORMAT_RGBA8)
		im.bump_map_to_normal_map(7.0)
	im.generate_mipmaps(normal)
	return ImageTexture.create_from_image(im)

func offen(i: int) -> bool:
	return i != 2 or geschafft[1]

func _stoff(pfad: String, st: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(pfad)
	m.set_shader_parameter("rauschen", _rausch)
	m.set_shader_parameter("sonne", (st.sonne as Vector3).normalized())
	m.set_shader_parameter("horizont", st.horizont)
	m.set_shader_parameter("zenit", st.zenit)
	m.set_shader_parameter("sonnenfarbe", st.farbe)
	m.set_shader_parameter("wolkenfarbe", st.wolken)
	m.set_shader_parameter("wolkendichte", st.dichte)
	stoffe.append(m)
	return m

func _neue_welt() -> void:
	if welt:
		welt.free()
	welt = Node3D.new()
	add_child(welt)
	kw = null
	stoffe.clear()
	dinge_knoten.clear()
	spur_punkte.clear()
	Bau.hoch = hoch
	get_viewport().scaling_3d_scale = 1.0 if hoch else 0.65
	get_viewport().msaa_3d = Viewport.MSAA_2X if hoch else Viewport.MSAA_DISABLED

func _umwelt(st: Dictionary) -> void:
	sonnenlicht = DirectionalLight3D.new()
	sonnenlicht.light_color = st.licht
	sonnenlicht.light_energy = 1.25
	welt.add_child(sonnenlicht)
	sonnenlicht.look_at_from_position(Vector3.ZERO, -Vector3(-0.3, 0.7, 0.55).normalized(), Vector3.UP)
	# weiche Schatten auf Brett und Körper
	sonnenlicht.shadow_enabled = hoch
	sonnenlicht.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sonnenlicht.directional_shadow_max_distance = 30.0
	sonnenlicht.shadow_blur = 1.5
	sonnenlicht.shadow_bias = 0.04
	var sky := Sky.new()
	sky.sky_material = _stoff("res://shader/himmel.gdshader", st)
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_REALTIME if false else Sky.PROCESS_MODE_INCREMENTAL
	umgebung = Environment.new()
	umgebung.background_mode = Environment.BG_SKY
	umgebung.sky = sky
	umgebung.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	umgebung.ambient_light_color = st.umgebung
	umgebung.ambient_light_energy = 0.8
	umgebung.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	umgebung.tonemap_mode = Environment.TONE_MAPPER_ACES
	umgebung.tonemap_exposure = 0.85
	umgebung.tonemap_white = 6.0
	umgebung.glow_enabled = hoch
	umgebung.glow_intensity = 0.6
	umgebung.glow_bloom = 0.05
	umgebung.glow_hdr_threshold = 0.95
	umgebung.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var we := WorldEnvironment.new()
	we.environment = umgebung
	welt.add_child(we)

func lade_kite(i: int) -> void:
	kite_nr = i
	_neue_welt()
	var st: Dictionary = STIMMUNG[FreiMeer.DATEN[i].stimmung]
	_umwelt(st)
	kw = KiteWelt.new()
	welt.add_child(kw)
	kw.baue(self, i, st)
	blitz = 0.0
	wackel = 0.0
	unter = 0.0

func lade(i: int) -> void:
	nr = i
	_neue_welt()
	welle = Welle.new(i)
	f = Surfer.new(welle)
	var st: Dictionary = STIMMUNG[welle.d.id]
	_umwelt(st)

	var meerstoff := _stoff("res://shader/meer.gdshader", st)
	meerstoff.set_shader_parameter("kraeusel", _kraeusel)
	meerstoff.set_shader_parameter("tief", st.tief)
	meerstoff.set_shader_parameter("flach", st.flach)
	meer = MeshInstance3D.new()
	meer.mesh = _meernetz()
	meer.material_override = meerstoff
	meer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	meerstoff_ = meerstoff
	meer.custom_aabb = AABB(Vector3(-900, -40, -900), Vector3(1800, 100, 1800))
	welt.add_child(meer)
	var lippenstoff := _stoff("res://shader/lippe.gdshader", st)
	lippenstoff.set_shader_parameter("tief", st.tief)
	lippenstoff.set_shader_parameter("flach", (st.flach as Color).lightened(0.12))
	lippe = MeshInstance3D.new()
	lippe.mesh = _lippennetz()
	lippe.material_override = lippenstoff
	lippe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lippe.custom_aabb = AABB(Vector3(-60, -10, -30), Vector3(120, 60, 90))
	welt.add_child(lippe)

	modell = Modelle.fahrer(welt, Color(0.95, 0.3, 0.1), Color(0.05, 0.8, 0.75))
	# Randlicht in Sonnenfarbe auf allen Teilen des Surfers
	var rand_ := ShaderMaterial.new()
	rand_.shader = preload("res://shader/rand.gdshader")
	rand_.set_shader_parameter("farbe", st.farbe)
	rand_.set_shader_parameter("kraft", 0.5 if welle.d.id == "sturm" else 0.7)
	for teil in modell.knoten.find_children("*", "MeshInstance3D", true, false):
		teil.material_overlay = rand_
	_gischt(st)
	spur = ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = spur
	var sm := StandardMaterial3D.new()
	sm.vertex_color_use_as_albedo = true
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = sm
	welt.add_child(mi)
	_leben_am_meer()
	wackel = 0.0
	unter = 0.0
	zeitlupe = 1.0
	_ende_t = 0.0
	_bild_update(10.0)

## Stützstellen: in der Mitte dicht, nach außen immer gröber
func _raster(min_: float, a: float, b: float, max_: float, fein: float) -> PackedFloat32Array:
	var r := PackedFloat32Array()
	var links := []
	var x := a
	var schritt := fein
	while x > min_:
		schritt *= 1.16
		x -= schritt
		links.push_front(maxf(x, min_))
	r.append_array(links)
	x = a
	while x < b:
		r.append(x)
		x += fein
	schritt = fein
	while x < max_:
		r.append(x)
		schritt *= 1.16
		x += schritt
	r.append(max_)
	return r

func _meernetz() -> ArrayMesh:
	var fein := 1.0 if hoch else 1.5
	var xs := _raster(-800.0, -38.0, 60.0, 800.0, fein * maxf(1.0, welle.hoehe / 8.0))
	var zs := _raster(-700.0, -welle.hoehe * 1.2, welle.hoehe * 2.6, 700.0, fein * 0.55 * maxf(1.0, welle.hoehe / 7.0))
	var orte := PackedVector3Array()
	for z in zs:
		for x in xs:
			orte.append(Vector3(x, 0, z))
	var folge := PackedInt32Array()
	var nx := xs.size()
	for j in zs.size() - 1:
		for i in nx - 1:
			var a := j * nx + i
			folge.append_array([a, a + 1, a + nx, a + 1, a + nx + 1, a + nx])
	return _netz(orte, folge)

## x = Abstand zur Bruchstelle, z = 0..1 entlang der geworfenen Lippe
func _lippennetz() -> ArrayMesh:
	var orte := PackedVector3Array()
	var folge := PackedInt32Array()
	const NS := 18
	var nx := 0
	var x := -20.0
	while x <= 8.01:
		for j in NS:
			orte.append(Vector3(x, 0, float(j) / (NS - 1)))
		x += 0.45
		nx += 1
	for i in nx - 1:
		for j in NS - 1:
			var a := i * NS + j
			folge.append_array([a, a + NS, a + 1, a + 1, a + NS, a + NS + 1])
	return _netz(orte, folge)

func _netz(orte: PackedVector3Array, folge: PackedInt32Array) -> ArrayMesh:
	var felder := []
	felder.resize(Mesh.ARRAY_MAX)
	felder[Mesh.ARRAY_VERTEX] = orte
	felder[Mesh.ARRAY_INDEX] = folge
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, felder)
	return m

func _punkt() -> ImageTexture:
	if _punktbild == null:
		var im := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
				var flocke := 0.75 + 0.25 * sin(x * 1.3) * sin(y * 1.7)
				im.set_pixel(x, y, Color(1, 1, 1, clampf((1.0 - d) * 1.4, 0.0, 1.0) * flocke))
		_punktbild = ImageTexture.create_from_image(im)
	return _punktbild

func _partikel(anzahl: int, leben: float, groesse: float, farbe: Color, schwere: Vector3) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * groesse
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _punkt()
	m.disable_fog = true
	q.material = m
	c.mesh = q
	c.amount = anzahl if hoch else anzahl / 2
	c.lifetime = leben
	c.preprocess = leben
	c.color = farbe
	c.gravity = schwere
	c.scale_amount_min = 0.4
	c.scale_amount_max = 1.5
	var kurve := Gradient.new()
	kurve.set_color(0, Color.WHITE)
	kurve.set_color(1, Color(1, 1, 1, 0))
	c.color_ramp = kurve
	c.local_coords = false
	c.emitting = false
	welt.add_child(c)
	return c

func _gischt(st: Dictionary) -> void:
	var h := welle.hoehe
	var weiss: Color = Color(0.94, 0.97, 1.0).lerp(st.farbe, 0.18)
	g_lippe = _partikel(260, 0.9, h * 0.11, Color(weiss, 0.75), Vector3(0, -9, 0))
	g_lippe.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	g_lippe.emission_box_extents = Vector3(7.0, 0.3, h * 0.12)
	g_lippe.direction = Vector3(0, 1, 0.5)
	g_lippe.spread = 45.0
	g_lippe.initial_velocity_min = 2.0
	g_lippe.initial_velocity_max = 4.0 + h * 0.6
	# ablandiger Wind reißt Gischt vom Kamm
	g_kamm = _partikel(220, 1.6, h * 0.075, Color(weiss, 0.45), Vector3(0, -1.5, -5))
	g_kamm.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	g_kamm.emission_box_extents = Vector3(24.0, 0.15, 0.3)
	g_kamm.direction = Vector3(0, 0.7, -1)
	g_kamm.spread = 20.0
	g_kamm.initial_velocity_min = 2.0
	g_kamm.initial_velocity_max = 5.0
	g_walze = _partikel(220, 1.4, h * 0.26, Color(weiss, 0.8), Vector3(0, -4, 0))
	g_walze.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	g_walze.emission_box_extents = Vector3(7.0, 0.4, h * 0.5)
	g_walze.direction = Vector3(0, 1, 0.3)
	g_walze.spread = 40.0
	g_walze.initial_velocity_min = 2.0
	g_walze.initial_velocity_max = 3.0 + h * 0.4
	g_brett = _partikel(150, 0.6, 0.2, Color(weiss, 0.85), Vector3(0, -10, 0))
	g_brett.spread = 22.0
	g_brett.initial_velocity_min = 3.0
	g_brett.initial_velocity_max = 8.0
	g_platsch = _partikel(140, 1.0, 0.38, Color(weiss, 0.9), Vector3(0, -11, 0))
	g_platsch.preprocess = 0.0
	g_platsch.spread = 65.0
	g_platsch.direction = Vector3(0, 1, 0)
	g_platsch.initial_velocity_min = 3.0
	g_platsch.initial_velocity_max = 10.0
	regen = null
	if welle.d.id == "sturm":
		regen = _regen()

func _regen() -> CPUParticles3D:
		var regen := _partikel(500, 0.9, 0.035, Color(0.8, 0.86, 0.95, 0.6), Vector3(0, -30, 0))
		(regen.mesh as QuadMesh).size = Vector2(0.025, 0.55)
		regen.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		regen.emission_box_extents = Vector3(20, 3, 20)
		regen.direction = Vector3(-0.2, -1, 0)
		regen.spread = 3.0
		regen.initial_velocity_min = 10.0
		regen.initial_velocity_max = 14.0
		regen.emitting = true
		return regen

## Möwen, Delfine und ein Schiff am Horizont
func _leben_am_meer() -> void:
	moewen.clear()
	delfine.clear()
	var weiss := Bau.lack(Color(0.95, 0.95, 0.96))
	for i in 7:
		var m := Bau.knoten(welt)
		Bau.ball(m, 0.16, weiss, Vector3.ZERO, Vector3(0.8, 0.7, 2.2))
		var fluegel := []
		for s in [-1.0, 1.0]:
			var fl := Bau.knoten(m)
			Bau.kiste(fl, Vector3(0.85, 0.03, 0.22), weiss, Vector3(s * 0.45, 0, 0), Vector3(0, -s * 0.25, 0), 0.01)
			fluegel.append(fl)
		moewen.append({"knoten": m, "fluegel": fluegel, "ort": Vector3(randf_range(5, 40), welle.hoehe + randf_range(3, 10), randf_range(-10, 25)), "phase": randf() * TAU})
	var haut := Bau.lack(Color(0.32, 0.42, 0.55))
	for i in 3:
		var d := Bau.knoten(welt)
		Bau.ball(d, 0.4, haut, Vector3.ZERO, Vector3(0.75, 0.85, 2.4))
		Bau.ball(d, 0.12, haut, Vector3(0, 0, -1.0), Vector3(0.7, 0.7, 2.0))
		Bau.kiste(d, Vector3(0.06, 0.45, 0.3), haut, Vector3(0, 0.4, 0.1), Vector3(-0.5, 0, 0), 0.02)
		Bau.kiste(d, Vector3(0.8, 0.06, 0.28), haut, Vector3(0, 0, 1.05), Vector3.ZERO, 0.02)
		delfine.append({"knoten": d, "versatz": i * 2.3})
	var schiff := Bau.knoten(welt, Vector3(180, 0, 300))
	Bau.kiste(schiff, Vector3(36, 5, 9), Bau.lack(Color(0.14, 0.16, 0.22)), Vector3(0, 1.5, 0), Vector3.ZERO, 1.2)
	Bau.kiste(schiff, Vector3(8, 6, 7), Bau.lack(Color(0.9, 0.9, 0.92)), Vector3(12, 6.5, 0), Vector3.ZERO, 0.5)
	Bau.kiste(schiff, Vector3(2, 4, 2), Bau.lack(Color(0.85, 0.2, 0.1)), Vector3(13, 11, 0), Vector3.ZERO, 0.3)
	schiff.name = "Schiff"

func _ding(o: Dictionary) -> Node3D:
	var n := Bau.knoten(welt)
	match o.art:
		"boje":
			var rot := Bau.lack(Color(0.9, 0.12, 0.08))
			Bau.teil(n, Bau.zylinder(0.55, 0.7, 14, 0.4), rot, Vector3(0, 0.25, 0))
			Bau.teil(n, Bau.zylinder(0.4, 0.45, 14, 0.3), Bau.lack(Color(0.95, 0.95, 0.95)), Vector3(0, 0.8, 0))
			Bau.teil(n, Bau.zylinder(0.3, 0.45, 14, 0.15), rot, Vector3(0, 1.25, 0))
			Bau.ball(n, 0.15, Modelle.leuchtend(Color(1.0, 0.8, 0.2), 4.0), Vector3(0, 1.65, 0))
		"holz":
			Bau.stamm(n, 2.4, 0.32, Vector3(0, 0.1, 0)).rotation.y = 0.9
		"hai":
			var grau := Bau.lack(Color(0.24, 0.28, 0.34))
			var flosse := PrismMesh.new()
			flosse.size = Vector3(0.9, 0.95, 0.09)
			flosse.left_to_right = 0.85
			Bau.teil(n, flosse, grau, Vector3(0, 0.45, 0))
			Bau.ball(n, 0.5, grau, Vector3(0, -0.45, 0), Vector3(2.4, 0.7, 0.8))
		"muschel":
			Bau.ball(n, 0.3, Modelle.leuchtend(Color(1.0, 0.82, 0.35), 2.2), Vector3(0, 0.9, 0))
	return n

func starte(i: int) -> void:
	zustand = "fahrt"
	lade(i)
	hud.loslassen()
	hud.meldungen.clear()
	hud.melde(welle.d.name.to_upper(), 2.0)
	hud.melde("Bleib vor der brechenden Welle!", 3.0)
	ton.spiele("tor")

func starte_kite(i: int) -> void:
	zustand = "kite"
	lade_kite(i)
	_kite_stick = 0.6
	hud.loslassen()
	hud.meldungen.clear()
	hud.melde("%s · %d Knoten" % [kw.k.m.d.name.to_upper(), kw.k.m.d.knoten], 2.5)
	hud.melde("Handy neigen = Kite fliegen" if neigen else "Stick = Kite fliegen", 3.5)
	zentriere()
	_ohne_sensor = 0.0
	ton.spiele("tor")

## so wie das Handy gerade gehalten wird, steht der Kite senkrecht
func zentriere() -> void:
	var w := Neigung.winkel()
	neig_mitte = 0.0 if is_nan(w) else clampf(w, -0.35, 0.35)

## Kite-Lenkung: Handy-Neigung, sonst Stick
func kite_eingabe(e: Eingabe, dt: float) -> Eingabe:
	var w := Neigung.winkel() if neigen else NAN
	if not is_nan(w):
		_ohne_sensor = 0.0
		var a := w - neig_mitte
		# kleine Ruhezone, voller Ausschlag bei etwa 30 Grad
		e.kite = signf(a) * clampf((absf(a) - 0.03) / 0.5, 0.0, 1.0)
	else:
		if neigen and OS.has_feature("web"):
			if _ohne_sensor < 2.5 and _ohne_sensor + dt >= 2.5:
				hud.melde("Kein Neigungssensor – Stick lenkt den Kite", 3.0)
			_ohne_sensor += dt
		if absf(e.stick.x) > 0.05:
			_kite_stick = clampf(_kite_stick + e.stick.x * dt * 2.2, -1.0, 1.0)
		e.kite = _kite_stick
		e.stick.x = 0.0 if not kw.k.luft else e.stick.x
	return e

var _kite_stick := 0.6

func level_offen(i: int) -> bool:
	return i == 0 or sterne[i - 1] > 0

func starte_level(i: int) -> void:
	level = i
	starte_kite(Level.LISTE[i].revier)
	hud.meldungen.clear()
	hud.melde("LEVEL %d · %s" % [i + 1, Level.LISTE[i].name.to_upper()], 3.0)
	for z in Level.LISTE[i].ziele:
		hud.melde(Level.zeile(null, z), 3.5)

func level_rest() -> float:
	return maxf(0.0, Level.LISTE[level].zeit - kw.k.zeit)

func _level_pruefen() -> void:
	level_ok = Level.geschafft(kw.k, level)
	if not level_ok and level_rest() > 0.0:
		return
	level_sterne = Level.sterne(level, level_rest()) if level_ok else 0
	sterne[level] = maxi(sterne[level], level_sterne)
	zustand = "level_ende"
	hud.loslassen()
	ton.spiele("trick" if level_ok else "sturz")
	_speichere()

func _kite_abschluss() -> void:
	neu_rekord = kw.k.punkte > kite_bester[kite_nr]
	kite_bester[kite_nr] = maxi(kite_bester[kite_nr], kw.k.punkte)
	kite_hoch[kite_nr] = maxf(kite_hoch[kite_nr], kw.k.st.max_hoehe)
	zustand = "kite_ende"
	hud.loslassen()
	_speichere()

func _speichere() -> void:
	if testlauf:
		return
	var c := ConfigFile.new()
	for k in ["bester", "medaillen", "geschafft", "hoch", "kite_bester", "kite_hoch", "neigen", "sterne"]:
		c.set_value("s", k, get(k))
	c.set_value("s", "ton", ton.an)
	c.save(DATEI)

func _knopf(n: String) -> void:
	ton.spiele("piep", -8.0)
	if n.begins_with("welle:"):
		starte(int(n.substr(6)))
		return
	if n.begins_with("level:"):
		starte_level(int(n.substr(6)))
		return
	if n.begins_with("kite:"):
		level = -1
		starte_kite(int(n.substr(5)))
		return
	match n:
		"wahl", "titel", "hilfe", "kite_wahl", "kite_hilfe", "level_wahl":
			zustand = n
			# zurück aus dem Kite-Modus: wieder die Riesenwelle zeigen
			if n != "kite_hilfe":
				level = -1
			if kw and n in ["wahl", "titel"]:
				lade(nr)
		"kite_pause":
			zustand = n
			hud.loslassen()
		"kite_weiter":
			zustand = "kite"
		"neigen":
			neigen = not neigen
			if neigen:
				Neigung.start()
		"zentrieren":
			zentriere()
			zustand = "kite"
		"kite_neu":
			if level >= 0:
				starte_level(level)
			else:
				starte_kite(kite_nr)
			return
		"kite_ende":
			_kite_abschluss()
		"pause":
			zustand = "pause"
			hud.loslassen()
		"weiter":
			zustand = "fahrt"
		"nochmal":
			starte(nr)
			return
		"ton":
			ton.an = not ton.an
		"grafik":
			hoch = not hoch
			if kw:
				lade_kite(kite_nr)
			else:
				lade(nr)
	_speichere()

func _ereignisse() -> void:
	for ev in f.ereignisse:
		match ev[0]:
			"trick", "kombo":
				hud.melde(ev[1], 1.6)
				ton.spiele("trick", -5.0)
			"sektion":
				hud.melde(ev[1], 2.0)
				ton.spiele("piep")
			"pump":
				if ev[1] != "":
					hud.melde(ev[1], 0.5)
					ton.spiele("sprung", -8.0)
			"tube":
				hud.melde(ev[1], 1.2)
				ton.spiele("tor")
			"sprung":
				ton.spiele("sprung", -4.0)
				_platsch()
			"landung":
				ton.spiele("landung", -2.0)
				wackel = maxf(wackel, 0.3)
				_platsch()
			"gischt":
				ton.spiele("landung", -7.0)
				_platsch()
			"muschel":
				ton.spiele("piep", -8.0)
			"sturz":
				hud.melde(ev[1], 2.2)
				ton.spiele("sturz")
				wackel = 1.2
				_platsch()
				if OS.has_feature("web") and not testlauf:
					Input.vibrate_handheld(250)
			"ende":
				_abschluss()
	f.ereignisse.clear()

func _platsch() -> void:
	g_platsch.position = Vector3(f.x, f.y + 0.2, f.ab)
	g_platsch.restart()
	g_platsch.emitting = true
	_platsch_zeit = 0.25

func _abschluss() -> void:
	var ueberlebt := f.leben > 0
	neu_rekord = f.punkte > bester[nr]
	bester[nr] = maxi(bester[nr], f.punkte)
	medaillen[nr] = maxi(medaillen[nr], f.medaille())
	if ueberlebt:
		geschafft[nr] = true
	_speichere()
	_ende_t = 1.2

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	if kw:
		if zustand == "kite":
			_messe_leistung(dt)
		if zustand != "kite_pause":
			kw.update(dt, zustand == "kite")
		if zustand == "kite" and level >= 0:
			_level_pruefen()
		_toene()
		return
	var e := Eingabe.new()
	if zustand == "fahrt":
		_messe_leistung(dt)
		var gross: bool = f.luft and f.y - welle.flaeche(f.x, f.ab) > 2.0 and (absf(f.dreh) > 2.0 or f.grab)
		zeitlupe = move_toward(zeitlupe, 0.6 if gross else 1.0, dt * 3.0)
		var spiel_dt := dt * zeitlupe
		zeit += spiel_dt
		e = hud.eingabe()
		var n := ceili(spiel_dt / (1.0 / 90.0))
		for i in n:
			if testlauf:
				e = f.auto()
			f.schritt(spiel_dt / n, e)
			_ereignisse()
		if _ende_t > 0.0:
			_ende_t -= dt
			if _ende_t <= 0.0:
				zustand = "ergebnis"
				hud.loslassen()
	elif zustand != "pause":
		# das Meer lebt auch in den Menüs: der Autopilot surft im Hintergrund
		zeit += dt
		if not testlauf:
			f.schritt(dt, f.auto())
			f.rest = Surfer.DAUER
			f.leben = Surfer.LEBEN
			f.ereignisse.clear()
	if zustand != "pause":
		_bild_update(dt)
	_toene()

## Ruckelt es, wird automatisch auf "Schnell" geschaltet
func _messe_leistung(dt: float) -> void:
	if not hoch or testlauf:
		return
	_fps_zeit += dt
	_fps_bilder += 1
	if _fps_zeit >= 4.0:
		if _fps_bilder / _fps_zeit < 27.0:
			hoch = false
			if kw:
				kw.grob()
			else:
				meer.mesh = _meernetz()
			umgebung.glow_enabled = false
			sonnenlicht.shadow_enabled = false
			get_viewport().scaling_3d_scale = 0.65
			get_viewport().msaa_3d = Viewport.MSAA_DISABLED
			hud.melde("Grafik auf Schnell gestellt", 2.0)
		_fps_zeit = 0.0
		_fps_bilder = 0

func _toene() -> void:
	var laut := {}
	if kw:
		if zustand != "kite_pause":
			var k := kw.k
			laut.musik = [0.25, 1.0]
			laut.grollen = [0.18, 1.1]
			var boe := k.m.boe(k.x, k.z)
			laut.wind = [clampf(k.v / 45.0 + k.knoten() / 60.0 * boe - 0.1 + (0.2 if k.luft else 0.0), 0.1, 0.95), 0.55 + boe * 0.3 + k.v / 80.0]
			if zustand == "kite" and not k.luft and k.sturz <= 0.0:
				laut.kante = [clampf(k.v / 28.0, 0.0, 0.6), 0.9 + k.v / 60.0]
	elif zustand == "fahrt" and not f.fertig:
		var rx := f.x - welle.xp
		laut.musik = [0.28, 1.0]
		laut.grollen = [clampf(1.0 - rx / 45.0, 0.15, 0.9), 1.0]
		laut.wind = [clampf(f.v / 45.0 + (0.3 if f.luft else 0.0), 0.05, 0.8), 0.8 + f.v / 60.0]
		if not f.luft and f.sturz <= 0.0:
			laut.kante = [clampf(f.v / 40.0 + absf(f.kante) * 0.25, 0.0, 0.7), 0.85 + f.v / 80.0]
		if f.tube:
			laut.grind = [0.9, 1.0]
			laut.musik = [0.1, 1.0]
	elif zustand != "pause":
		laut.grollen = [0.35, 1.0]
		laut.musik = [0.22, 1.0]
	ton.schleifen(laut)

func _bild_update(dt: float) -> void:
	var w := 1.0 if dt >= 1.0 else 1.0 - exp(-7.0 * dt)
	for m in stoffe:
		m.set_shader_parameter("hoehe", welle.hoehe)
		m.set_shader_parameter("xp", welle.xp)
		m.set_shader_parameter("uhr", welle.t)
		m.set_shader_parameter("tempo", welle.d.tempo)
		m.set_shader_parameter("duenung", welle.d.duenung)
		m.set_shader_parameter("blitzlicht", blitz)
		m.set_shader_parameter("fein", 1.0 if hoch else 0.0)
	var schritt := maxf(1.0, welle.hoehe / 8.0) * (1.0 if hoch else 1.5)
	meer.position.x = floorf(f.x / schritt) * schritt
	lippe.position.x = welle.xp
	var h := welle.hoehe_bei(f.x)
	var ort := Vector3(f.x, f.y, f.ab)
	var rx := f.x - welle.xp

	# Surfer aufs Wasser stellen
	var grad := welle.neigung(f.x, f.ab)
	var oben := Vector3(-grad.x, 1.0, -grad.y).normalized()
	var vor := Vector3(cos(f.phi), 0, sin(f.phi))
	var b: Basis
	if f.luft:
		b = Basis.looking_at(vor, Vector3.UP)
		b = b * Basis(Vector3.RIGHT, clampf(f.vy * 0.06, -0.5, 0.5))
	else:
		vor = (vor - oben * vor.dot(oben)).normalized()
		b = Basis.looking_at(vor, oben) * Basis(Vector3.BACK, -f.kante * 0.6)
	if f.sturz > 0.0:
		b = b * Basis(Vector3.BACK, f.sturz * 7.0) * Basis(Vector3.RIGHT, f.sturz * 5.0)
	var n: Node3D = modell.knoten
	n.transform = Transform3D(b.orthonormalized(), ort + Vector3(0, 0.02 - (1.0 if f.sturz > 0.0 and f.sturz < 1.8 else 0.0), 0))
	n.visible = f.unverwundbar <= 0.0 or f.sturz > 0.0 or f.fertig or int(zeit * 12.0) % 2 == 0 or zustand != "fahrt"
	grab_anteil = move_toward(grab_anteil, 1.0 if f.grab else 0.0, dt * 6.0)
	var hocke := 0.25 + maxf(0.0, hud.stick.y) * 0.6 + (0.45 if f.tube else 0.0) + (0.25 if f.luft else 0.0) + (0.3 if f.pump_pause > 0.3 else 0.0)
	var balance := sin(zeit * 2.3) * 0.12 - f.kante * 0.25
	Modelle.pose(modell, clampf(hocke, 0.0, 1.0), grab_anteil, balance, zeit)

	# Schatten, Spiegelbild und Verdeckung im Wasser folgen dem Surfer
	var bt: Transform3D = n.transform
	var kugeln := PackedVector4Array()
	for k in [[Vector3(0, 0.05, -0.7), 0.3], [Vector3(0, 0.05, 0.7), 0.3], [Vector3(0, 0.05, 0.0), 0.42], [Vector3(0, 0.75, 0.0), 0.38], [Vector3(0, 1.35, 0.0), 0.24]]:
		var pos: Vector3 = bt * (k[0] as Vector3)
		kugeln.append(Vector4(pos.x, pos.y, pos.z, k[1]))
	meerstoff_.set_shader_parameter("figur", kugeln)
	meerstoff_.set_shader_parameter("brett_ort", ort)
	meerstoff_.set_shader_parameter("kontakt", 0.0 if f.luft or f.sturz > 0.0 else 1.0)
	_gischt_update(h, ort, rx, vor, dt)
	_spur_update(dt, ort, vor)
	_dinge_update()
	_leben_update()
	_kamera_update(w, dt, h, ort, rx)

	# Bildeffekte
	wackel = maxf(0.0, wackel - dt * 2.0)
	unter = move_toward(unter, 1.0 if f.sturz > 0.0 and f.sturz < 1.9 and zustand == "fahrt" else 0.0, dt * 5.0)
	if welle.d.id == "sturm":
		_blitz_in -= dt
		if _blitz_in <= 0.0:
			_blitz_in = randf_range(3.0, 9.0)
			blitz = 1.0
			ton.spiele("sturz", -9.0)
		blitz = maxf(0.0, blitz - dt * 3.5)
	else:
		blitz = 0.0
	var faehrt := zustand == "fahrt"
	bild.set_shader_parameter("tempo", clampf((f.v - 17.0) / 20.0, 0.0, 0.7) if faehrt else 0.0)
	bild.set_shader_parameter("linien", clampf((f.v - 23.0) / 10.0, 0.0, 0.6) if faehrt else 0.0)
	bild.set_shader_parameter("unterwasser", unter)
	var sr: Vector3 = (STIMMUNG[welle.d.id].sonne as Vector3).normalized()
	var dahinter := kamera.is_position_behind(kamera.position + sr * 100.0)
	bild.set_shader_parameter("sonne_uv", kamera.unproject_position(kamera.position + sr * 100.0) / get_viewport().get_visible_rect().size)
	bild.set_shader_parameter("strahlen", 0.0 if dahinter or not hoch or welle.d.id == "sturm" else 0.8)

func _gischt_update(h: float, _ort: Vector3, rx: float, vor: Vector3, dt: float) -> void:
	var xp := welle.xp
	var hb := welle.hoehe_bei(xp - 4.0)
	g_lippe.position = Vector3(xp - 6.0, welle.flaeche(xp - 6.0, hb * 1.25) + 0.3, hb * 1.25)
	g_lippe.emitting = true
	g_kamm.position = Vector3(xp + 26.0, welle.flaeche(xp + 26.0, 0.0), -0.2)
	g_kamm.emitting = true
	g_walze.position = Vector3(xp - 17.0, welle.flaeche(xp - 17.0, h * 0.8), h * 0.8)
	g_walze.emitting = true
	_platsch_zeit -= dt
	if _platsch_zeit <= 0.0:
		g_platsch.emitting = false
	var seite := Vector3(-vor.z, 0, vor.x)
	g_brett.position = Vector3(f.x, f.y + 0.1, f.ab) - vor * 0.8
	g_brett.direction = (-vor * 0.6 - seite * f.kante * 1.2 + Vector3(0, 0.8, 0)).normalized()
	g_brett.scale_amount_max = 0.8 + absf(f.kante) * 2.0
	g_brett.initial_velocity_max = 4.0 + absf(f.kante) * 8.0 + f.v * 0.15
	g_brett.emitting = not f.tube and not f.luft and f.sturz <= 0.0 and f.v > 6.0 and rx > -10.0
	if regen:
		regen.position = kamera.position + Vector3(6, 8, 0)

## Weiße Fahrspur auf dem Wasser
func _spur_update(dt: float, ort: Vector3, vor: Vector3) -> void:
	for p in spur_punkte:
		p[1] -= 2.0 * dt
		p[2] += dt
	if not f.luft and f.sturz <= 0.0 and dt < 1.0:
		spur_punkte.append([ort.x - vor.x * 0.9, ort.z - vor.z * 0.9, 0.0, Vector2(-vor.z, vor.x), false])
	elif not spur_punkte.is_empty():
		spur_punkte[-1][4] = true
	while not spur_punkte.is_empty() and (spur_punkte[0][2] > 1.4 or spur_punkte.size() > 90):
		spur_punkte.pop_front()
	spur.clear_surfaces()
	if spur_punkte.size() < 3 or spur_punkte.all(func(p): return p[4]):
		return
	spur.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in spur_punkte.size() - 1:
		var a: Array = spur_punkte[i]
		var b: Array = spur_punkte[i + 1]
		if a[4]:
			continue
		var ecken := []
		for p in [a, b]:
			var breit: float = 0.12 + p[2] * 0.4
			var s: Vector2 = p[3]
			for k in [-1.0, 1.0]:
				var x: float = p[0] + s.x * breit * k
				var z: float = p[1] + s.y * breit * k
				ecken.append([Vector3(x, welle.flaeche(x, z) + 0.06, z), clampf(1.0 - p[2] / 1.4, 0.0, 1.0) * 0.45])
		for k in [0, 1, 2, 2, 1, 3]:
			spur.surface_set_color(Color(0.95, 0.98, 1.0, ecken[k][1]))
			spur.surface_add_vertex(ecken[k][0])
	spur.surface_end()

func _dinge_update() -> void:
	var da := {}
	for o in f.dinge:
		if o.weg:
			continue
		var k: int = o.get("nr", 0)
		if k == 0:
			k = randi() | 1
			o.nr = k
		da[k] = true
		if not dinge_knoten.has(k):
			dinge_knoten[k] = _ding(o)
		var n: Node3D = dinge_knoten[k]
		n.position = Vector3(o.x, welle.flaeche(o.x, o.ab), o.ab)
		if o.art == "boje":
			n.rotation = Vector3(sin(zeit * 2.0 + k) * 0.2, 0, cos(zeit * 1.7 + k) * 0.2)
		elif o.art == "hai":
			n.position.y += sin(zeit * 3.0) * 0.1 - 0.1
	for k in dinge_knoten.keys():
		if not da.has(k):
			dinge_knoten[k].queue_free()
			dinge_knoten.erase(k)

func _leben_update() -> void:
	for m in moewen:
		var o: Vector3 = m.ort
		var ph: float = m.phase + zeit * 0.5
		m.knoten.position = Vector3(f.x + o.x + sin(ph) * 9.0, o.y + sin(ph * 2.3), o.z + cos(ph) * 6.0)
		m.knoten.rotation.y = -ph - PI / 2.0
		var schlag := sin(zeit * 7.0 + m.phase) * 0.55
		m.fluegel[0].rotation.z = -schlag
		m.fluegel[1].rotation.z = schlag
	for d in delfine:
		var t: float = fposmod(zeit + d.versatz, 7.0)
		var n: Node3D = d.knoten
		n.visible = t < 1.5
		if n.visible:
			var x: float = f.x + 14.0 + d.versatz * 3.0 + t * 5.0
			var z: float = welle.hoehe * 2.6 + d.versatz
			n.position = Vector3(x, welle.flaeche(x, z) - 0.8 + sin(t / 1.5 * PI) * 2.8, z)
			n.rotation = Vector3(cos(t / 1.5 * PI) * 0.9, -PI / 2.0, 0)
	welt.get_node("Schiff").position = Vector3(f.x + 190.0, sin(zeit * 0.6) * 1.2, 330.0)

func _kamera_update(w: float, dt: float, h: float, ort: Vector3, rx: float) -> void:
	var weit := 1.0 + (welle.hoehe - 5.0) * 0.07
	var soll := ort + Vector3(-6.8 * weit, 2.7 * weit, 4.6 * weit)
	var ziel := ort + Vector3(5.0, 0.9, -1.2 * weit)
	if f.tube:
		soll = ort + Vector3(-4.2, 1.25, 0.8)
		ziel = ort + Vector3(6.0, 0.7, 0.7)
	elif f.luft:
		soll = ort + Vector3(-7.5 * weit, 1.6, 6.5 * weit)
		ziel = ort + Vector3(2.0, 0.0, -0.5)
	if zustand in ["titel", "hilfe", "wahl"]:
		soll = ort + Vector3(-9.0 + sin(zeit * 0.13) * 4.0, 4.5 * weit, 13.0 * weit)
		ziel = ort + Vector3(3.0, h * 0.2, -h * 0.5)
	if f.sturz > 0.0 and zustand == "fahrt":
		soll = ort + Vector3(-4.0, 3.0, 6.0)
		ziel = ort
	var neu := soll if dt >= 1.0 else kamera.position.lerp(soll, w)
	if dt < 1.0:
		neu.x = lerpf(kamera.position.x + f.v * cos(f.phi) * dt * (0.0 if f.sturz > 0.0 else 1.0), soll.x, w)
	# nicht ins Wasser und nicht in die Lippe
	neu.y = maxf(neu.y, welle.flaeche(neu.x, neu.z) + 0.9)
	var decke := welle.decke(neu.x, neu.z)
	if neu.y > decke - 0.5 and rx < 6.0:
		neu.y = maxf(welle.flaeche(neu.x, neu.z) + 0.5, decke - 0.6)
	kamera.position = neu
	var zittern := wackel * 0.22 + clampf((14.0 - rx) / 90.0, 0.0, 0.1)
	ziel += Vector3(sin(zeit * 47.0), sin(zeit * 61.0), 0) * zittern
	kamera.look_at_from_position(neu, ziel, Vector3.UP)
	kamera.rotate_object_local(Vector3.BACK, -f.kante * 0.05)
	kamera.fov = lerpf(kamera.fov, 66.0 + f.v * 0.55 + (8.0 if f.tube else 0.0), w * 0.5)

func _notification(n: int) -> void:
	if n == NOTIFICATION_APPLICATION_FOCUS_OUT and zustand in ["fahrt", "kite"] and not testlauf:
		zustand = "pause" if zustand == "fahrt" else "kite_pause"
		hud.loslassen()
