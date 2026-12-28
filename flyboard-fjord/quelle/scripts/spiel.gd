extends Node3D
## Spielablauf: Menü, Rennen gegen drei Gegner, Freestyle, Kamera und Effekte.

const DATEI := "user://flyboard-fjord-stand.cfg"
const SONNE := Vector3(0.34, 0.27, -0.90)

var zustand := "menue"      # menue, hilfe, start, fahrt, pause, ende
var vor_pause := "fahrt"
var modus := "rennen"
var physik: Physik
var welt: Welt
var hud: Hud
var ton: Ton
var felsen: Array
var uhr := 0.0
var countdown := 0.0
var platz := 4
var punkte := 0
var serie := 0
var beste_serie := 0
var serie_t := 0.0
var letzter_trick := ""
var sterne := 0
var neu_rekord := false
var naechstes_tor := 0
var tor_zahl := 0
var getroffen: Array[bool] = []
var bestzeit := 0.0
var bestpunkte := 0
var hoch := true
var test_steuerung = null   # nur für die Tests: Callable -> [Vector2, hebel]

var kamera: Camera3D
var spiegel_kamera: Camera3D
var spiegel: SubViewport
var wasser_stoff: ShaderMaterial
var wasser: MeshInstance3D
var bild_stoff: ShaderMaterial
var sonne: DirectionalLight3D
var figur: Dictionary
var gegner: Array = []
var platsch: CPUParticles3D
var schuettel := 0.0
var unterwasser := 0.0
var ufer_t := 0.0

func _ready() -> void:
	DisplayServer.window_set_title("Flyboard Fjord")
	_lade()
	felsen = Strecke.felsen()
	_licht()
	welt = Welt.new()
	add_child(welt)
	_wasser()
	_spiegel()
	var tropfen := Modelle.tropfen_bild()
	figur = _figur(Color(1.0, 0.36, 0.04), 56, tropfen, true)
	var farben := [Color(0.05, 0.25, 0.85), Color(0.92, 0.92, 0.95), Color(0.02, 0.55, 0.32)]
	for i in 3:
		var g := _figur(farben[i], [7, 23, 88][i], tropfen, false)
		g.merge({"s": 0.0, "x": 0.0, "y": 3.0, "v": 0.0, "zeit": 0.0, "tempo": [14.7, 13.8, 12.9][i], "versatz": [-7.0, 7.0, -13.0][i]})
		gegner.append(g)
	platsch = Modelle.gischt(tropfen, 130, 1.1, 0.5, 9.0, 50.0, Vector3.UP)
	platsch.one_shot = true
	platsch.explosiveness = 0.95
	platsch.emitting = false
	add_child(platsch)
	kamera = Camera3D.new()
	kamera.keep_aspect = Camera3D.KEEP_HEIGHT
	kamera.fov = 68.0
	kamera.far = 900.0
	add_child(kamera)
	var ebene := CanvasLayer.new()
	ebene.layer = 1
	add_child(ebene)
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bild_stoff = ShaderMaterial.new()
	bild_stoff.shader = preload("res://shader/bild.gdshader")
	rect.material = bild_stoff
	ebene.add_child(rect)
	var vorn := CanvasLayer.new()
	vorn.layer = 2
	add_child(vorn)
	ton = Ton.new()
	add_child(ton)
	ton.an = _ton_an
	hud = Hud.new()
	hud.spiel = self
	hud.knopf.connect(_knopf)
	vorn.add_child(hud)
	_grafik()
	neustart("menue")

func _licht() -> void:
	var richtung := SONNE.normalized()
	sonne = DirectionalLight3D.new()
	sonne.light_color = Color(1.0, 0.80, 0.58)
	sonne.light_energy = 1.1
	sonne.shadow_enabled = true
	sonne.directional_shadow_max_distance = 90.0
	sonne.shadow_blur = 1.6
	add_child(sonne)
	# Licht kommt schräg von hinten-seitlich, damit die Figuren lesbar bleiben
	sonne.look_at_from_position(Vector3.ZERO, -Vector3(0.55, 0.55, 0.45).normalized(), Vector3.UP)
	var himmel := ShaderMaterial.new()
	himmel.shader = preload("res://shader/himmel.gdshader")
	himmel.set_shader_parameter("sonne", richtung)
	himmel.set_shader_parameter("wolken", Welt.rausch_bild(0.014, false, 21))
	var sky := Sky.new()
	sky.sky_material = himmel
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.52, 0.60, 0.82)
	e.ambient_light_energy = 0.6
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.82
	e.tonemap_white = 1.6
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = Color(0.68, 0.62, 0.70)
	e.fog_depth_begin = 60.0
	e.fog_depth_end = 520.0
	e.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)

func _wasser() -> void:
	# Gitter, das in der Mitte fein und außen grob ist
	const N := 130
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lage := func(i: int) -> float:
		var t := float(i) / N * 2.0 - 1.0
		return signf(t) * (absf(t) * 60.0 + pow(absf(t), 4.0) * 540.0)
	for j in N + 1:
		for i in N + 1:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(lage.call(i), 0, lage.call(j)))
	for j in N:
		for i in N:
			var a := j * (N + 1) + i
			for k in [a, a + 1, a + N + 1, a + 1, a + N + 2, a + N + 1]:
				st.add_index(k)
	wasser_stoff = ShaderMaterial.new()
	wasser_stoff.shader = preload("res://shader/wasser.gdshader")
	wasser_stoff.set_shader_parameter("wellen_normal", Welt.rausch_bild(0.022, true, 31, 7.0))
	wasser_stoff.set_shader_parameter("sonne", SONNE.normalized())
	wasser = MeshInstance3D.new()
	wasser.mesh = st.commit()
	wasser.material_override = wasser_stoff
	wasser.layers = 2
	wasser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wasser.extra_cull_margin = 10.0
	add_child(wasser)

func _spiegel() -> void:
	spiegel = SubViewport.new()
	spiegel.size = Vector2i(270, 585)
	spiegel.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(spiegel)
	spiegel_kamera = Camera3D.new()
	spiegel_kamera.cull_mask = 1
	spiegel_kamera.far = 700.0
	spiegel.add_child(spiegel_kamera)
	wasser_stoff.set_shader_parameter("spiegel", spiegel.get_texture())

func _grafik() -> void:
	wasser_stoff.set_shader_parameter("spiegel_an", 1.0 if hoch else 0.0)
	spiegel.render_target_update_mode = SubViewport.UPDATE_ALWAYS if hoch else SubViewport.UPDATE_DISABLED
	sonne.shadow_enabled = hoch
	get_viewport().scaling_3d_scale = 1.0 if hoch else 0.7
	get_viewport().msaa_3d = Viewport.MSAA_2X if hoch else Viewport.MSAA_DISABLED

func _figur(farbe: Color, nummer: int, tropfen: Texture2D, spieler: bool) -> Dictionary:
	var f := {}
	f.koerper = Node3D.new()   # Brett + Fahrer, Drehpunkt an den Füßen
	f.koerper.add_child(Modelle.brett(farbe))
	f.mensch = Modelle.fahrer(farbe)
	f.koerper.add_child(f.mensch)
	add_child(f.koerper)
	f.jetski = Modelle.jetski(farbe, nummer)
	add_child(f.jetski)
	f.netz = ImmediateMesh.new()
	var s := MeshInstance3D.new()
	s.mesh = f.netz
	s.material_override = Modelle.schlauch_stoff()
	add_child(s)
	f.duesen = []
	for x in [-0.36, 0.36]:
		var d := Modelle.gischt(tropfen, 150 if spieler else 50, 0.55, 0.2, 14.0, 5.0, Vector3.DOWN)
		d.position = Vector3(x, -0.36, 0)
		f.koerper.add_child(d)
		f.duesen.append(d)
	f.sprueh = Modelle.gischt(tropfen, 90 if spieler else 30, 0.9, 0.55, 5.0, 75.0, Vector3.UP)
	add_child(f.sprueh)
	f.kiel = Modelle.gischt(tropfen, 70 if spieler else 24, 0.8, 0.45, 3.5, 40.0, Vector3(0, 1, 0.6))
	f.jetski.add_child(f.kiel)
	f.kiel.position = Vector3(0, 0.05, 1.6)
	return f

func _zeige_figur(f: Dictionary, ort: Vector3, basis_: Basis, jet: Vector3, jet_gier: float, gas: float, zeit: float, tempo: float) -> void:
	f.koerper.transform = Transform3D(basis_, ort + Vector3(0, 0.3, 0))
	var vor := Vector3(-sin(jet_gier), 0, -cos(jet_gier))
	var quer := Vector3(cos(jet_gier), 0, -sin(jet_gier))
	var hv := Strecke.welle(jet.x + vor.x * 1.4, jet.z + vor.z * 1.4, zeit)
	var hh := Strecke.welle(jet.x - vor.x * 1.4, jet.z - vor.z * 1.4, zeit)
	var hr := Strecke.welle(jet.x + quer.x * 0.7, jet.z + quer.z * 0.7, zeit)
	var hl := Strecke.welle(jet.x - quer.x * 0.7, jet.z - quer.z * 0.7, zeit)
	f.jetski.position = Vector3(jet.x, (hv + hh) / 2.0 + 0.04, jet.z)
	f.jetski.rotation = Vector3(atan2(hv - hh, 2.8), jet_gier, atan2(hr - hl, 1.4))
	var heck: Vector3 = f.jetski.position - vor * 1.7 + Vector3(0, 0.25, 0)
	Modelle.schlauch(f.netz, heck, f.koerper.transform * Vector3(0, -0.24, 0.04), -vor, zeit)
	for d in f.duesen:
		d.emitting = gas > 0.12
		d.direction = -basis_.y
		d.initial_velocity_max = 6.0 + 16.0 * gas
		d.initial_velocity_min = d.initial_velocity_max * 0.7
	# Gischt dort, wo die Strahlen aufs Wasser treffen
	var unten := -basis_.y
	var w := Strecke.welle(ort.x, ort.z, zeit)
	var treff := ort
	if unten.y < -0.2:
		treff = ort + unten * minf(20.0, maxf(0.0, ort.y - w) / -unten.y)
	treff.y = Strecke.welle(treff.x, treff.z, zeit)
	f.sprueh.position = treff
	f.sprueh.emitting = gas > 0.15 and ort.y - w < 9.0 and unten.y < -0.2 and ort.y > w - 1.0
	f.sprueh.initial_velocity_max = 2.0 + 7.0 * gas * clampf(1.0 - (ort.y - w) / 10.0, 0.2, 1.0)
	f.sprueh.initial_velocity_min = f.sprueh.initial_velocity_max * 0.5
	f.kiel.emitting = tempo > 2.5

func neustart(ziel: String) -> void:
	physik = Physik.new()
	physik.ereignis.connect(_ereignis)
	physik.pos = Vector3(Strecke.mitte(0.0), 3.0, 0)
	physik.jet_pos = Vector3(Strecke.mitte(0.0) - 2.4, 0, -0.5)
	uhr = 0.0
	countdown = 3.0
	platz = 4 if modus == "rennen" else 1
	punkte = 0
	serie = 0
	beste_serie = 0
	serie_t = 0.0
	letzter_trick = ""
	naechstes_tor = 0
	tor_zahl = 0
	neu_rekord = false
	getroffen.clear()
	getroffen.resize(Strecke.TORE.size())
	for i in gegner.size():
		var g: Dictionary = gegner[i]
		g.s = 7.0 + i * 4.0
		g.x = g.versatz
		g.y = 3.0 + i
		g.v = 0.0
		g.zeit = 0.0
		var sichtbar := modus == "rennen"
		for k in ["koerper", "jetski", "sprueh"]:
			g[k].visible = sichtbar
	for t in welt.tore:
		t.visible = true
		t.scale = Vector3.ONE
	hud.loslassen()
	hud.hebel = 0.52
	hud.meldung_t = 0.0
	zustand = ziel
	_kamera(10.0)

func _knopf(n: String) -> void:
	match n:
		"rennen", "freestyle":
			modus = n
			neustart("start")
			hud.zeige("RENNEN" if n == "rennen" else "FREESTYLE", "12 Tore, 3 Gegner" if n == "rennen" else "90 Sekunden, viele Punkte", 3.0)
			ton.spiele("piep")
		"hilfe":
			zustand = "hilfe"
		"zurueck":
			zustand = "menue"
		"grafik":
			hoch = not hoch
			_grafik()
			_speichere()
		"ton":
			ton.an = not ton.an
			_ton_an = ton.an
			_speichere()
		"pause":
			vor_pause = zustand
			zustand = "pause"
			hud.loslassen()
		"weiter":
			zustand = vor_pause
		"nochmal":
			neustart("start")
			ton.spiele("piep")
		"menue":
			modus = "rennen"
			neustart("menue")
		"salto", "schraube", "delfin":
			if zustand == "fahrt":
				if not physik.starte_trick(n) and physik.trick == "" and physik.sturz <= 0.0:
					hud.zeige("", "Mehr Höhe!" if n != "delfin" else "Delfin nur unter 9 m", 1.0)

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo:
		return
	match e.physical_keycode:
		KEY_1: _knopf("salto")
		KEY_2: _knopf("schraube")
		KEY_3: _knopf("delfin")
		KEY_ESCAPE, KEY_P:
			if zustand == "fahrt":
				_knopf("pause")
			elif zustand == "pause":
				_knopf("weiter")
		KEY_ENTER:
			if zustand == "menue":
				_knopf("rennen")
			elif zustand == "ende":
				_knopf("nochmal")

func _eingabe(dt: float) -> Array:
	var lenk := hud.lenk
	var k := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)))
	if k != Vector2.ZERO:
		lenk = k
	var g := float(Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_SPACE)) - float(Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_SHIFT))
	hud.hebel = clampf(hud.hebel + g * 0.6 * dt, 0.0, 1.0)
	if test_steuerung != null:
		var r: Array = test_steuerung.call()
		hud.hebel = r[1]
		return r
	return [lenk, hud.hebel]

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	if zustand != "pause":
		var lenk := Vector2.ZERO
		var gas := 0.52
		if zustand == "fahrt":
			var e := _eingabe(dt)
			lenk = e[0]
			gas = e[1]
		var vorher := physik.pos
		if zustand != "ende":
			# feste Teilschritte, damit die Physik auch bei wenig Bildern stabil bleibt
			var teile := ceili(dt / (1.0 / 90.0))
			for i in teile:
				if zustand == "fahrt":
					physik.schritt(dt / teile, lenk, gas)
					physik.pruefe_felsen(felsen)
				else:
					_schwebe(dt / teile)
		else:
			_schwebe(dt)
		if zustand == "start":
			var alt := ceili(countdown)
			countdown -= dt
			if countdown <= 0.0:
				zustand = "fahrt"
				hud.zeige("LOS!", "", 1.0)
				ton.spiele("los")
			elif ceili(countdown) != alt:
				ton.spiele("piep")
		elif zustand == "fahrt":
			_ablauf(dt, vorher)
		_bewege_gegner(dt)
	_darstellen(dt)

## Ruhiges Schweben vor dem Start und im Menü
func _schwebe(dt: float) -> void:
	physik.zeit += dt
	var soll := 3.2 + sin(physik.zeit * 1.3) * 0.35
	physik.vel = physik.vel.lerp(Vector3(0, (soll - physik.pos.y) * 1.5, 0), 1.0 - exp(-3.0 * dt))
	physik.pos += physik.vel * dt
	physik.gas += (0.52 - physik.gas) * minf(1.0, 2.0 * dt)
	physik.nick = lerpf(physik.nick, 0.0, 1.0 - exp(-3.0 * dt))
	physik.roll = lerpf(physik.roll, 0.0, 1.0 - exp(-3.0 * dt))
	physik.schraube = 0.0
	physik._jetski(dt)

func _bewege_gegner(dt: float) -> void:
	if modus != "rennen":
		return
	var faehrt := zustand == "fahrt" or zustand == "ende"
	for g in gegner:
		g.zeit += dt
		if faehrt:
			var abstand: float = -physik.pos.z - g.s
			# leichtes Gummiband, damit das Feld zusammenbleibt
			var soll: float = g.tempo * (1.0 + clampf(abstand / 220.0, -0.12, 0.14)) + sin(g.zeit * 0.4 + g.versatz) * 0.8
			g.v = move_toward(g.v, soll, 4.5 * dt)
			g.s = minf(g.s + g.v * dt, Strecke.LAENGE - 80.0)
		var i := 0
		while i < Strecke.TORE.size() - 1 and Strecke.TORE[i][0] < g.s:
			i += 1
		var nah := clampf(1.0 - absf(Strecke.TORE[i][0] - g.s) / 60.0, 0.0, 1.0)
		var x_soll: float = lerpf(g.versatz + sin(g.s * 0.03 + g.versatz) * 3.0, Strecke.TORE[i][1] + signf(g.versatz) * 1.4, nah * 0.7)
		var y_soll: float = lerpf(3.5 + sin(g.zeit * 0.8 + g.versatz) * 1.5, maxf(2.0, Strecke.TORE[i][2] - 0.9), nah)
		g.x = lerpf(g.x, x_soll, 1.0 - exp(-1.2 * dt))
		g.y = lerpf(g.y, y_soll, 1.0 - exp(-1.0 * dt))

func _ablauf(dt: float, vorher: Vector3) -> void:
	uhr += dt
	ufer_t -= dt
	if serie_t > 0.0:
		serie_t -= dt
		if serie_t <= 0.0:
			serie = 0
	var ph := physik
	# Tore: beim Durchqueren der Torebene Abstand zur Ringmitte prüfen
	while naechstes_tor < Strecke.TORE.size() and ph.pos.z <= -Strecke.TORE[naechstes_tor][0]:
		var i := naechstes_tor
		var t := Strecke.tor_ort(i)
		var anteil := clampf(inverse_lerp(vorher.z, ph.pos.z, t.z), 0.0, 1.0)
		var p := vorher.lerp(ph.pos, anteil) + Vector3(0, 1.0, 0)
		var daneben := Vector2(p.x - t.x, p.y - t.y).length()
		naechstes_tor += 1
		if daneben < 3.4 and ph.sturz <= 0.0:
			getroffen[i] = true
			tor_zahl += 1
			ph.boost = 2.2
			var wert := 150 if daneben < 1.2 else 100
			_punkte(wert, "tor")
			hud.zeige("PERFEKT!" if daneben < 1.2 else "TOR %d" % tor_zahl, "+Schub", 1.2)
			ton.spiele("tor")
			var tw := create_tween()
			tw.tween_property(welt.tore[i], "scale", Vector3.ONE * 1.45, 0.2)
			tw.tween_property(welt.tore[i], "scale", Vector3.ZERO, 0.25)
		else:
			hud.zeige("", "Tor verpasst", 1.0)
	if modus == "rennen":
		platz = 1
		for g in gegner:
			if g.s > -ph.pos.z:
				platz += 1
		if -ph.pos.z >= Strecke.ZIEL:
			# jedes verpasste Tor kostet zwei Sekunden
			uhr += 2.0 * (Strecke.TORE.size() - tor_zahl)
			_ende()
	elif uhr >= 90.0:
		_ende()
	elif naechstes_tor >= Strecke.TORE.size() or -ph.pos.z > Strecke.LAENGE - 100.0:
		# Freestyle: zurück an den Anfang, die Tore kommen wieder
		var weg := Vector3(Strecke.mitte(0.0) - ph.pos.x, 0, -ph.pos.z)
		ph.pos += weg
		ph.jet_pos += weg
		naechstes_tor = 0
		for i in welt.tore.size():
			welt.tore[i].visible = true
			welt.tore[i].scale = Vector3.ONE
		kamera.position += weg

func _punkte(wert: int, art: String) -> void:
	# Abwechslung zählt: dieselbe Aktion hintereinander verlängert die Serie nicht
	if art != letzter_trick or art == "tor":
		serie += 1
	letzter_trick = art
	serie_t = 7.0
	beste_serie = maxi(beste_serie, serie)
	punkte += wert * clampi(serie, 1, 5)

func _ereignis(art: String, wert: float) -> void:
	match art:
		"salto", "schraube", "delfin":
			var p: int = {"salto": 500, "schraube": 300, "delfin": 400}[art]
			if art != "delfin":
				p += int(wert * 15.0)
			_punkte(p, art)
			physik.boost = 1.2
			hud.zeige(art.to_upper() + "!", "+%d" % (p * clampi(serie, 1, 5)), 1.6)
			ton.spiele("trick")
		"platsch":
			if wert > 2.0:
				platsch.position = Vector3(physik.pos.x, 0.1, physik.pos.z)
				platsch.initial_velocity_max = clampf(wert, 4.0, 14.0)
				platsch.initial_velocity_min = platsch.initial_velocity_max * 0.4
				platsch.restart()
				ton.spiele("platsch", linear_to_db(clampf(wert / 14.0, 0.15, 1.0)))
		"sturz":
			serie = 0
			schuettel = 1.0
			hud.zeige("PLATSCH!", "Aufrecht oder kopfüber eintauchen", 1.8)
			ton.spiele("sturz")
			platsch.position = Vector3(physik.pos.x, 0.1, physik.pos.z)
			platsch.initial_velocity_max = 13.0
			platsch.restart()
		"ufer":
			if ufer_t <= 0.0:
				ufer_t = 2.0
				hud.zeige("", "Zurück aufs Wasser!", 1.0)

func _ende() -> void:
	zustand = "ende"
	hud.loslassen()
	if modus == "rennen":
		sterne = 0
		if platz <= 3:
			sterne = 1
		if platz <= 2 and tor_zahl >= 7:
			sterne = 2
		if platz == 1 and tor_zahl >= 10:
			sterne = 3
		neu_rekord = bestzeit <= 0.0 or uhr < bestzeit
		if neu_rekord:
			bestzeit = uhr
	else:
		sterne = int(punkte >= 2000) + int(punkte >= 6000) + int(punkte >= 12000)
		neu_rekord = punkte > bestpunkte
		if neu_rekord:
			bestpunkte = punkte
	_speichere()
	ton.spiele("trick")

var _ton_an := true

func _lade() -> void:
	var c := ConfigFile.new()
	if c.load(DATEI) == OK:
		bestzeit = c.get_value("stand", "bestzeit", 0.0)
		bestpunkte = c.get_value("stand", "bestpunkte", 0)
		hoch = c.get_value("stand", "hoch", true)
		_ton_an = c.get_value("stand", "ton", true)

func _speichere() -> void:
	if test_steuerung != null:
		return
	var c := ConfigFile.new()
	c.set_value("stand", "bestzeit", bestzeit)
	c.set_value("stand", "bestpunkte", bestpunkte)
	c.set_value("stand", "hoch", hoch)
	c.set_value("stand", "ton", _ton_an)
	c.save(DATEI)

func _notification(n: int) -> void:
	if n == NOTIFICATION_APPLICATION_FOCUS_OUT and zustand == "fahrt":
		_knopf("pause")

func _darstellen(dt: float) -> void:
	var ph := physik
	var b := Basis(Vector3.UP, ph.gier + ph.schraube) * Basis(Vector3.RIGHT, -ph.nick) * Basis(Vector3.BACK, -ph.roll)
	if ph.sturz > 0.0:
		b = Basis(Vector3.UP, ph.gier) * Basis(Vector3.RIGHT, -1.4)
	var tempo := Vector2(ph.vel.x, ph.vel.z).length()
	_zeige_figur(figur, ph.pos, b, ph.jet_pos, ph.jet_gier, ph.gas if ph.sturz <= 0.0 else 0.0, ph.zeit, ph.jet_vel.length())
	if modus == "rennen":
		for g in gegner:
			var x: float = Strecke.mitte(g.s) + g.x
			var p := Vector3(x, g.y, -g.s)
			var gier := atan2(-(Strecke.mitte(g.s + 5.0) - Strecke.mitte(g.s - 5.0)), 10.0)
			var gb := Basis(Vector3.UP, gier) * Basis(Vector3.RIGHT, -clampf(g.v / 30.0, 0.0, 0.55))
			var js: float = g.s - 6.0
			var jet := Vector3(Strecke.mitte(js) + g.x - 2.0, 0, -js + 1.0)
			_zeige_figur(g, p, gb, jet, gier, 0.55, ph.zeit, g.v)
	_kamera(dt)
	wasser_stoff.set_shader_parameter("zeit", ph.zeit)
	wasser.position = Vector3(snappedf(kamera.position.x, 2.0), 0, snappedf(kamera.position.z - 20.0, 2.0))
	welt.fernberge.position = Vector3(kamera.position.x, 0, kamera.position.z)
	for i in welt.tore.size():
		var m: StandardMaterial3D = welt.tore[i].get_node("Ring").material_override
		m.emission_energy_multiplier = 1.0 + 0.8 * sin(ph.zeit * 6.0) if i == naechstes_tor else 0.35
	# Nachbearbeitung
	var sichtbar := 0.0
	var fern := kamera.position + SONNE.normalized() * 400.0
	if not kamera.is_position_behind(fern):
		var uv := kamera.unproject_position(fern) / get_viewport().get_visible_rect().size
		bild_stoff.set_shader_parameter("sonne_uv", uv)
		sichtbar = 0.5 if hoch else 0.0
	bild_stoff.set_shader_parameter("strahlen", sichtbar)
	var schnell := clampf((tempo - 9.0) / 9.0, 0.0, 1.0) if zustand == "fahrt" else 0.0
	bild_stoff.set_shader_parameter("tempo", schnell)
	ton.schleifen(ph.gas, clampf(1.0 - ph.pos.distance_to(ph.jet_pos) / 25.0, 0.1, 1.0), zustand == "fahrt")

func _kamera(dt: float) -> void:
	var ph := physik
	var vor := ph.vorwaerts()
	var y := maxf(ph.pos.y, 0.6)
	var rechts := Vector3(-vor.z, 0, vor.x)
	var soll := ph.pos - vor * 10.4 + rechts * 1.7
	soll.y = 3.9 + y * 0.8
	var blick := ph.pos + vor * 9.0 + rechts * 0.3
	blick.y = 0.2 + y * 0.5
	if zustand == "menue" or zustand == "hilfe":
		var a := 0.55 + sin(ph.zeit * 0.12) * 0.45
		soll = ph.pos + Vector3(sin(a) * 7.5, 0.4, cos(a) * 7.5)
		blick = ph.pos + Vector3(0, 0.5, 0)
	var weich := 1.0 - exp(-6.0 * dt)
	kamera.position = kamera.position.lerp(soll, weich) if dt < 1.0 else soll
	kamera.position.y = maxf(kamera.position.y, 1.3)
	schuettel = maxf(0.0, schuettel - dt * 1.6)
	var zittern := Vector3(sin(ph.zeit * 47.0), sin(ph.zeit * 61.0), 0) * schuettel * 0.18
	kamera.look_at(blick + zittern, Vector3.UP)
	kamera.fov = lerpf(kamera.fov, 68.0 + clampf(Vector2(ph.vel.x, ph.vel.z).length() - 6.0, 0.0, 14.0), weich)
	# Spiegelbild: Kamera an der Wasserfläche spiegeln
	var t := kamera.global_transform
	var m := func(v: Vector3) -> Vector3: return Vector3(v.x, -v.y, v.z)
	spiegel_kamera.global_transform = Transform3D(Basis(m.call(t.basis.x), -m.call(t.basis.y), m.call(t.basis.z)), m.call(t.origin))
	spiegel_kamera.fov = kamera.fov
	var g := get_viewport().get_visible_rect().size
	var soll_gr := Vector2i(maxi(64, int(420.0 * g.x / maxf(1.0, g.y))), 420)
	if spiegel.size != soll_gr:
		spiegel.size = soll_gr
