class_name Einsatz
extends Node3D
## Basis aller Einsätze: Licht, Gelände, Kamera, Eingaben, Ergebnis.

signal fertig(erg: Dictionary)

var spiel
var kamera: Camera3D
var wetter := "klar"          # klar, regen, wind
var stufe := 0                # Ausbaustufe der Ausrüstung 0..3
var zeit := 0.0
var rest := 120.0             # Restzeit in Sekunden
var holz := 0.0               # geborgene Festmeter
var schaden := 0.0            # Maschinenschaden 0..1
var hinweis := ""
var meldung := ""
var meldung_t := 0.0
var vorbei := false
var zufall := RandomNumberGenerator.new()

func _ready() -> void:
	zufall.seed = 1000 + wetter.hash() % 97
	kamera = Camera3D.new()
	kamera.fov = 55.0
	kamera.far = 900.0
	add_child(kamera)
	baue()
	aktualisiere(10.0)

# ---- von den Einsätzen überschrieben
func baue() -> void:
	pass
func schritt(_dt: float, _e: Eingabe) -> void:
	pass
func aktualisiere(_dt: float) -> void:
	pass
## {tasten: [A, B, C], balken: [[Name, 0..1, Farbe, Zielbereich?]], ziel: Text}
func anzeige() -> Dictionary:
	return {"tasten": ["", "", ""], "balken": [], "ziel": ""}
## Autopilot für die Tests
func auto() -> Eingabe:
	return Eingabe.new()

func lauf(dt: float, e: Eingabe) -> void:
	if vorbei:
		return
	zeit += dt
	rest -= dt
	meldung_t -= dt
	schritt(dt, e)
	if rest <= 0.0 and not vorbei:
		ende("Feierabend!")

func melde(t: String, dauer := 1.8) -> void:
	meldung = t
	meldung_t = dauer

func ton(n: String, db := 0.0) -> void:
	if spiel:
		spiel.ton.spiele(n, db)

func ende(grund: String) -> void:
	if vorbei:
		return
	vorbei = true
	fertig.emit({"holz": holz, "schaden": clampf(schaden, 0.0, 1.0), "grund": grund, "sterne": sterne()})

func sterne() -> int:
	return 0

func schaden_nehmen(x: float) -> void:
	schaden = minf(1.0, schaden + x)

# ---- Kulisse
func licht(dunst := Color(0.66, 0.70, 0.76), nebel_ab := 60.0, nebel_bis := 420.0) -> void:
	var regen := wetter == "regen"
	var sonne := DirectionalLight3D.new()
	sonne.light_color = Color(0.75, 0.8, 0.9) if regen else Color(1.0, 0.88, 0.70)
	sonne.light_energy = 0.55 if regen else 1.15
	sonne.shadow_enabled = spiel == null or spiel.hoch
	sonne.directional_shadow_max_distance = 80.0
	add_child(sonne)
	sonne.look_at_from_position(Vector3.ZERO, -Vector3(0.45, 0.6, 0.55).normalized(), Vector3.UP)
	var himmel := ShaderMaterial.new()
	himmel.shader = preload("res://shader/himmel.gdshader")
	himmel.set_shader_parameter("sonne", Vector3(0.3, 0.3, -0.9).normalized())
	himmel.set_shader_parameter("wolken", Bau.rausch(0.014, false, 21))
	var sky := Sky.new()
	sky.sky_material = himmel
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var u := Environment.new()
	u.background_mode = Environment.BG_SKY
	u.sky = sky
	u.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	u.ambient_light_color = Color(0.55, 0.62, 0.78)
	u.ambient_light_energy = 0.7
	u.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	u.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	u.tonemap_exposure = 0.9
	u.tonemap_white = 1.6
	u.fog_enabled = true
	u.fog_mode = Environment.FOG_MODE_DEPTH
	u.fog_light_color = Color(0.55, 0.58, 0.62) if regen else dunst
	u.fog_depth_begin = nebel_ab * (0.5 if regen else 1.0)
	u.fog_depth_end = nebel_bis * (0.55 if regen else 1.0)
	u.fog_sky_affect = 0.6 if regen else 0.0
	var we := WorldEnvironment.new()
	we.environment = u
	add_child(we)
	if regen:
		var p := CPUParticles3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.025, 0.7)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		m.albedo_color = Color(0.75, 0.82, 0.95, 0.4)
		q.material = m
		p.mesh = q
		p.amount = 500
		p.lifetime = 0.8
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(25, 1, 25)
		p.direction = Vector3.DOWN
		p.spread = 2.0
		p.initial_velocity_min = 24.0
		p.initial_velocity_max = 28.0
		p.position = Vector3(0, 14, -18)
		kamera.add_child(p)

## Höhenfeld: hoehe.call(x, z) -> y
func gelaende(hoehe: Callable, x0: float, x1: float, z0: float, z1: float, schritt_: float) -> ShaderMaterial:
	var nx := int((x1 - x0) / schritt_) + 1
	var nz := int((z1 - z0) / schritt_) + 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nz:
		for i in nx:
			var x := x0 + i * schritt_
			var z := z0 + j * schritt_
			var y: float = hoehe.call(x, z)
			var mulde := clampf(0.88 + (y - float(hoehe.call(x + 3.0, z + 3.0))) * 0.05, 0.62, 1.05)
			st.set_color(Color(mulde, 0, 0))
			st.set_uv(Vector2(x, z) * 0.1)
			st.add_vertex(Vector3(x, y, z))
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			for k in [a, a + 1, a + nx, a + 1, a + nx + 1, a + nx]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	var m := gelaende_stoff()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	add_child(mi)
	return m

func gelaende_stoff() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shader/gelaende.gdshader")
	for n in ["boden", "boden_n", "gras", "fels", "fels_n"]:
		m.set_shader_parameter(n, Bau.tex(n))
	m.set_shader_parameter("naesse", 1.0 if wetter == "regen" else 0.0)
	return m

## Grasbueschel, Farne und Felsbrocken auf dem Gelaende verteilen
func bewuchs(hoehe: Callable, flaeche: Rect2, frei: Callable, gras := 500, farn := 200, fels := 60, saat := 5) -> void:
	var z := RandomNumberGenerator.new()
	z.seed = saat
	var anteil := 1.0 if spiel == null or spiel.hoch else 0.4
	var listen := []
	for anzahl in [int(gras * anteil), int(farn * anteil), int(fels * anteil)]:
		var orte := []
		for i in anzahl:
			var x := z.randf_range(flaeche.position.x, flaeche.end.x)
			var zz := z.randf_range(flaeche.position.y, flaeche.end.y)
			if frei.is_valid() and not frei.call(x, zz):
				continue
			var y: float = hoehe.call(x, zz)
			# Buesche wachsen in Gruppen
			orte.append(Vector3(x, y - 0.06, zz))
			if listen.size() < 2 and i % 3 == 0:
				var x2 := x + z.randf_range(-0.9, 0.9)
				var z2 := zz + z.randf_range(-0.9, 0.9)
				if not frei.is_valid() or frei.call(x2, z2):
					orte.append(Vector3(x2, float(hoehe.call(x2, z2)) - 0.06, z2))
		listen.append(orte)
	Bau.pflanzen(self, "buschel", listen[0], 0.9, 0.65, saat + 1)
	Bau.pflanzen(self, "farn", listen[1], 1.5, 1.0, saat + 2)
	Bau.felsen(self, listen[2], 0.18, 0.95, saat + 3)

## Berge am Horizont
func fernberge(mitte: Vector3, radius := 480.0, hoch_ := 90.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := FastNoiseLite.new()
	r.seed = 8
	r.frequency = 0.018
	const N := 160
	for i in N:
		var p := []
		for k in [i, i + 1]:
			var w: float = TAU * (k % N) / N
			var h: float = 25.0 + hoch_ * clampf(0.5 + r.get_noise_2d(cos(w) * 160.0, sin(w) * 160.0), 0.0, 1.0)
			var f := Vector3(cos(w), 0, sin(w)) * radius
			p.append([mitte + f + Vector3(0, -40, 0), mitte + f + Vector3(0, h, 0)])
		var unten := Color(0.50, 0.57, 0.66)
		var oben := Color(0.27, 0.35, 0.47)
		for q in [[p[0][0], unten], [p[1][0], unten], [p[0][1], oben], [p[0][1], oben], [p[1][0], unten], [p[1][1], oben]]:
			st.set_color(q[1])
			st.add_vertex(q[0])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	add_child(mi)

## Kamera weich nachführen
func folge(ort: Vector3, ziel: Vector3, dt: float, tempo := 4.0) -> void:
	var w := 1.0 if dt >= 1.0 else 1.0 - exp(-tempo * dt)
	kamera.position = kamera.position.lerp(ort, w)
	var alt: Vector3 = kamera.get_meta("ziel", ziel)
	alt = alt.lerp(ziel, w)
	kamera.set_meta("ziel", alt)
	kamera.look_at_from_position(kamera.position, alt, Vector3.UP)
