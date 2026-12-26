extends Node3D

const Welt := preload("res://welt.gd")
const Spieler := preload("res://spieler.gd")
const Spiel := preload("res://spiel.gd")
const Grafik := preload("res://grafik.gd")
const SPEICHER := "user://grand-canyon-save.cfg"
const ZONEN := [[0.0, "Zone 1: Lagergebiet"], [400.0, "Zone 2: Rote Wände"], [1000.0, "Zone 3: Flussschlucht"], [1800.0, "Zone 4: Tiefe"]]

var welt
var spiel
var grafik
var werkbank: Control
var _werkliste: VBoxContainer
var beutel: Label
var spieler
var sonne: DirectionalLight3D
var ui: CanvasLayer
var hud: Control
var hauptmenue: Control
var pausemenue: Control
var optionen: Control
var admin: Control
var balken := {}
var zonenlabel: Label
var hinweis: Label
var debug: Label
var touch: Control
var mobil := false
var admin_erlaubt := false
var im_spiel := false
var _zurueck: Control
var _hinweiszeit := 0.0

func _ready() -> void:
	_licht()
	welt = Welt.new()
	add_child(welt)
	welt.erzeuge()
	spieler = Spieler.new()
	spieler.welt = welt
	add_child(spieler)
	spieler.gestorben.connect(_tod)
	spieler.setze(welt.lager + Vector3(0, 0.2, 0))
	spieler.kamera.make_current()
	spiel = Spiel.new()
	spiel.main = self
	spiel.welt = welt
	spiel.spieler = spieler
	add_child(spiel)
	spiel.starte()
	grafik = Grafik.new()
	grafik.welt = welt
	grafik.spieler = spieler
	grafik.sonne = sonne
	grafik.hoch = not DisplayServer.is_touchscreen_available()
	add_child(grafik)
	grafik.starte()
	if OS.has_feature("web"):
		admin_erlaubt = str(JavaScriptBridge.eval("window.location.search")).contains("admin=1")
	else:
		admin_erlaubt = "--admin" in OS.get_cmdline_user_args()
	mobil = DisplayServer.is_touchscreen_available()
	_baue_ui()
	if mobil:
		touch = preload("res://touch.gd").new()
		touch.spiel = self
		touch.spieler = spieler
		touch.set_anchors_preset(Control.PRESET_FULL_RECT)
		touch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spieler.touch = touch
		ui.add_child(touch)
	_zeige(hauptmenue)

func _licht() -> void:
	sonne = DirectionalLight3D.new()
	sonne.rotation_degrees = Vector3(-34, 55, 0)
	sonne.light_energy = 1.15
	sonne.light_color = Color("fff0dc")
	sonne.shadow_enabled = true
	sonne.directional_shadow_max_distance = 150.0
	add_child(sonne)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var himmel := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color("3f74b8")
	mat.sky_horizon_color = Color("e8c49a")
	mat.sun_angle_max = 12.0
	mat.ground_horizon_color = Color("d9c3a5")
	himmel.sky_material = mat
	env.sky = himmel
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.15
	env.ambient_light_color = Color("c4bcc0")
	env.ambient_light_sky_contribution = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.4
	# Staub: Entfernungs- und Bodennebel, leuchtet zur Sonne hin
	env.fog_sun_scatter = 0.35
	env.fog_height = 8.0
	env.fog_height_density = 0.025
	env.fog_aerial_perspective = 0.35
	env.fog_enabled = true
	env.fog_light_color = Color("e0b48a")
	env.fog_density = 0.00045
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

# ---------- Oberfläche ----------
func _knopf(box: Node, text: String, tat: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 40)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(tat)
	box.add_child(b)
	return b

func _text(box: Node, t: String, groesse := 18) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", groesse)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	return l

func _fenster(titel: String) -> Array:
	var mitte := CenterContainer.new()
	mitte.set_anchors_preset(Control.PRESET_FULL_RECT)
	var feld := PanelContainer.new()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_text(box, titel, 28)
	feld.add_child(box)
	mitte.add_child(feld)
	ui.add_child(mitte)
	return [mitte, box]

func _baue_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hud)
	var werte := VBoxContainer.new()
	werte.position = Vector2(20, 20)
	hud.add_child(werte)
	for eintrag in [["leben", "Leben", Color("c0392b")], ["ausdauer", "Ausdauer", Color("d9a520")], ["durst", "Wasser", Color("2e86c1")]]:
		var zeile := HBoxContainer.new()
		var name_l := _text(zeile, eintrag[1])
		name_l.custom_minimum_size.x = 90
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var p := ProgressBar.new()
		p.custom_minimum_size = Vector2(220, 18)
		p.show_percentage = false
		var fuell := StyleBoxFlat.new()
		fuell.bg_color = eintrag[2]
		p.add_theme_stylebox_override("fill", fuell)
		zeile.add_child(p)
		werte.add_child(zeile)
		balken[eintrag[0]] = p
	zonenlabel = _text(werte, "")
	zonenlabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	beutel = _text(werte, "", 16)
	beutel.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	debug = _text(werte, "", 14)
	debug.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	debug.visible = false
	hinweis = _text(hud, "", 22)
	hinweis.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hinweis.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hinweis.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hinweis.offset_bottom = -40

	var h := _fenster("Grand Canyon Survival")
	hauptmenue = h[0]
	_knopf(h[1], "Neues Spiel", _neu)
	_knopf(h[1], "Fortsetzen", _laden).disabled = not FileAccess.file_exists(SPEICHER)
	_knopf(h[1], "Einstellungen", func(): _oeffne_optionen(hauptmenue))
	_text(h[1], "Handy: links laufen, rechts wischen zum Umsehen" if DisplayServer.is_touchscreen_available() else "WASD laufen · Shift sprinten · Leertaste springen\nE halten: klettern · Klick: Angriff\nF: nutzen · R: essen · Esc: Pause" + ("\nF10: Adminbereich" if admin_erlaubt else ""), 15)

	var p := _fenster("Pause")
	pausemenue = p[0]
	_knopf(p[1], "Weiter", _weiter)
	_knopf(p[1], "Speichern", _speichern)
	_knopf(p[1], "Einstellungen", func(): _oeffne_optionen(pausemenue))
	_knopf(p[1], "Zum Hauptmenü", func(): im_spiel = false; _zeige(hauptmenue))

	var wb := _fenster("Werkbank")
	werkbank = wb[0]
	_werkliste = VBoxContainer.new()
	wb[1].add_child(_werkliste)
	_knopf(wb[1], "Schließen", _weiter)

	var o := _fenster("Einstellungen")
	optionen = o[0]
	_text(o[1], "Mausempfindlichkeit")
	var s := HSlider.new()
	s.min_value = 0.001
	s.max_value = 0.006
	s.step = 0.0005
	s.value = spieler.maus
	s.value_changed.connect(func(v): spieler.maus = v)
	o[1].add_child(s)
	var sch := CheckButton.new()
	sch.text = "Schatten"
	sch.button_pressed = true
	sch.toggled.connect(func(an): sonne.shadow_enabled = an)
	o[1].add_child(sch)
	var gr := CheckButton.new()
	gr.text = "Wasserspiegelung"
	gr.button_pressed = grafik.hoch
	gr.toggled.connect(func(an): grafik.hoch = an)
	o[1].add_child(gr)
	_knopf(o[1], "Zurück", func(): _zeige(_zurueck))

	var a := _fenster("Admin (Test)")
	admin = a[0]
	var raster := GridContainer.new()
	raster.columns = 2
	a[1].add_child(raster)
	_schalter(raster, "Unverwundbar", func(an): spieler.unverwundbar = an)
	_schalter(raster, "Fliegen (Leer/Strg)", func(an): spieler.fliegen = an)
	_schalter(raster, "Infos anzeigen", func(an): debug.visible = an)
	_schalter(raster, "Doppeltes Tempo", func(an): spieler.tempo = 2.0 if an else 1.0)
	_knopf(raster, "Werte auffüllen", func(): spieler.leben = 100.0; spieler.ausdauer = 100.0; spieler.durst = 100.0)
	_knopf(raster, "Zum Lager", func(): spiel.verlasse_mine(); spieler.setze(welt.lager + Vector3(0, 0.5, 0)))
	_knopf(raster, "Teleport Zone 2", func(): _teleport(600.0))
	_knopf(raster, "Teleport Zone 3", func(): _teleport(1300.0))
	_knopf(raster, "Teleport Zone 4", func(): _teleport(1900.0))
	_knopf(raster, "Spielstand löschen", func(): DirAccess.remove_absolute(SPEICHER); _melde("Spielstand gelöscht"))
	_schalter(raster, "Gegner ignorieren mich", func(an): spieler.unsichtbar = an)
	_knopf(raster, "Material +20", func(): for k in ["Holz", "Stein", "Leder", "Erz", "Kristall", "Fleisch"]: spiel.gib(k, 20))
	_knopf(raster, "Wolf spawnen", func(): spiel.spawne_vor_spieler("wolf"); _weiter())
	_knopf(raster, "Echse spawnen", func(): spiel.spawne_vor_spieler("echse"); _weiter())
	_knopf(raster, "Zum Fluss", func(): _zum_fluss())
	_knopf(raster, "Zur Alten Mine", func(): spiel.zum_eingang(); _weiter())
	_text(a[1], "Tageszeit")
	var t := HSlider.new()
	t.min_value = 5
	t.max_value = 175
	t.value = 42
	t.value_changed.connect(func(v): sonne.rotation_degrees.x = -v)
	a[1].add_child(t)
	_knopf(a[1], "Schließen (F10)", _weiter)

func _schalter(box: Node, text: String, tat: Callable) -> void:
	var c := CheckButton.new()
	c.text = text
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(tat)
	box.add_child(c)

# ---------- Zustände ----------
func _zeige(fenster: Control) -> void:
	for f in [hauptmenue, pausemenue, optionen, admin, werkbank]:
		f.visible = f == fenster
	spieler.aktiv = fenster == null
	hud.visible = im_spiel
	if touch:
		touch.loslassen()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if fenster == null and not mobil else Input.MOUSE_MODE_VISIBLE

func _oeffne_optionen(von: Control) -> void:
	_zurueck = von
	_zeige(optionen)

func _weiter() -> void:
	im_spiel = true
	_zeige(null)

func oeffne_werkbank() -> void:
	for k in _werkliste.get_children():
		k.queue_free()
	for name in spiel.REZEPTE:
		var r: Array = spiel.REZEPTE[name]
		var teile: Array = []
		for k in r[0]:
			teile.append("%d/%d %s" % [spiel.inventar.get(k, 0), r[0][k], k])
		var fertig: bool = spiel.besitz.has(name)
		var b := _knopf(_werkliste, "%s: %s\n%s" % [name, r[1], "vorhanden" if fertig else ", ".join(teile)], func(): spiel.stelle_her(name); oeffne_werkbank())
		b.disabled = not spiel.kann(name)
	_zeige(werkbank)

func _neu() -> void:
	spiel.neu()
	spieler.leben = 100.0
	spieler.ausdauer = 100.0
	spieler.durst = 100.0
	spieler.setze(welt.lager + Vector3(0, 0.2, 0))
	_weiter()
	_melde("Das Wasser am Lager füllt deinen Durst auf.")

func _speichern() -> void:
	var c := ConfigFile.new()
	c.set_value("spieler", "pos", welt.lager + Vector3(0, 0.2, 0) if spiel.in_mine else spieler.position)
	c.set_value("spiel", "inventar", spiel.inventar)
	c.set_value("spiel", "besitz", spiel.besitz)
	c.set_value("spiel", "boss", spiel.boss_tot)
	c.set_value("spieler", "leben", spieler.leben)
	c.set_value("spieler", "durst", spieler.durst)
	c.save(SPEICHER)
	_weiter()
	_melde("Gespeichert")

func _laden() -> void:
	var c := ConfigFile.new()
	if c.load(SPEICHER) != OK:
		_neu()
		return
	spiel.neu()
	spiel.inventar = c.get_value("spiel", "inventar", {})
	spiel.besitz = c.get_value("spiel", "besitz", [])
	spiel.boss_tot = c.get_value("spiel", "boss", false)
	spieler.setze(c.get_value("spieler", "pos", welt.lager))
	spieler.leben = c.get_value("spieler", "leben", 100.0)
	spieler.durst = c.get_value("spieler", "durst", 100.0)
	_weiter()

func _tod() -> void:
	spiel.tod()
	spieler.leben = 100.0
	spieler.ausdauer = 100.0
	spieler.durst = 100.0
	spieler.setze(welt.lager + Vector3(0, 0.2, 0))
	_melde("Du bist gestorben. Dein Rucksack liegt dort, wo es passiert ist.")

func _teleport(abstand: float) -> void:
	spiel.verlasse_mine()
	var x: float = welt.lager.x - abstand * 0.6
	var z: float = welt.lager.z + abstand * 0.8
	spieler.setze(Vector3(x, welt.hoehe(x, z) + 1.0, z))
	_weiter()

func _zum_fluss() -> void:
	spiel.verlasse_mine()
	var z := 0.0
	while z < 900.0 and welt.hoehe(0, z) > 1.6:
		z += 4.0
	spieler.setze(Vector3(0, welt.hoehe(0, z - 8.0) + 1.0, z - 8.0))
	spieler.drehpunkt.rotation.y = PI
	_weiter()

func _melde(t: String) -> void:
	hinweis.text = t
	_hinweiszeit = 4.0

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo:
		return
	if spieler.aktiv and e.physical_keycode == KEY_F:
		spiel.nutze()
	elif spieler.aktiv and e.physical_keycode == KEY_R:
		spiel.iss()
	elif e.physical_keycode == KEY_F10 and admin_erlaubt and im_spiel:
		if admin.visible:
			_weiter()
		else:
			_zeige(admin)
	elif e.physical_keycode == KEY_ESCAPE and im_spiel:
		if spieler.aktiv:
			_zeige(pausemenue)
		else:
			_weiter()

func _unhandled_input(e: InputEvent) -> void:
	# Im Browser gibt Esc die Maus frei: Klick holt sie zurück
	if e is InputEventMouseButton and e.pressed and spieler.aktiv and not mobil:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and e.button_index == MOUSE_BUTTON_LEFT:
			spiel.angriff()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(dt: float) -> void:
	for k in balken:
		balken[k].value = spieler.get(k)
	var abstand := Vector2(spieler.position.x - welt.lager.x, spieler.position.z - welt.lager.z).length()
	for z in ZONEN:
		if abstand >= z[0]:
			zonenlabel.text = "%s  (%d m zum Lager)" % [z[1], int(abstand)]
	if debug.visible:
		debug.text = "FPS %d\nPosition %d / %d / %d\n%s" % [Engine.get_frames_per_second(), spieler.position.x, spieler.position.y, spieler.position.z, "USGS-Gelände" if welt.echt else "erzeugtes Gelände"]
	spieler.schutz = 0.7 if spiel.besitz.has("Lederkleidung") else 1.0
	var teile: Array = []
	for k in spiel.inventar:
		if spiel.inventar[k] > 0:
			teile.append("%s %d" % [k, spiel.inventar[k]])
	beutel.text = "  ".join(teile)
	if spiel.in_mine:
		zonenlabel.text = "Alte Mine"
	_hinweiszeit -= dt
	if _hinweiszeit <= 0.0:
		hinweis.text = spiel.hinweistext() if spieler.aktiv else ""
