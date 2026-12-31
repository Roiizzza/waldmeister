extends Node3D
# Anzeige und Bedienung. Regeln, Rückgängig, Online und Löser stecken in ../spiel.js und ../kern.js.
const TINTE := Color("2b2d45")
const CREME := Color("fbf6ec")
const GOLD := Color("ffd25e")
const KAPITEL := [
	[["Güterhof", "Schub schiebt, Zug zieht. Über Schienen übergebt ihr euch die Kisten."],
	["Torwache", "Tore sind nur offen, solange auf jeder Platte jemand steht oder etwas liegt."],
	["Uferkai", "Kisten im Wasser werden zu Boden. Aber welche opferst du?"],
	["Meisterhof", "Zwei Sorten Kisten, jede hat ihr eigenes Ziel."]],
	[["Labor", "Blöcke rutschen, bis etwas im Weg steht. Auch ihr seid ein Hindernis."],
	["Abgrund", "Blöcke im Loch werden zu Boden. Magnetkraft reicht hinüber."],
	["Reaktor", "Tore sind nur offen, solange auf jeder Platte jemand steht oder etwas liegt."],
	["Kern", "Zwei Sorten Blöcke, jede hat ihr eigenes Ziel."]]]
const KANN := [
	["schiebt Kisten vor sich her. Ziehen kann er nicht.", "zieht Kisten im Rückwärtsgang. Schieben kann er nicht."],
	["stößt Blöcke in gerader Linie von sich weg, auch aus der Ferne.", "zieht Blöcke in gerader Linie zu sich heran, auch aus der Ferne."]]
const NAMEN := [["Schub", "Zug"], ["Plus", "Minus"]]
var sp: JavaScriptObject
var fz: JavaScriptObject
var info: Dictionary
var g := 0
var stand := {"best": {}, "ton": true, "rolle": 0, "gesehen": {}}
var brett: Brett
var kamera := Camera3D.new()
var umgebung: Environment
var modus := ""
var n := 0
var rolle := 0            # Figur, die ich gerade steuere
var gewaehlt := -1
var moegl: Array = []
var im_spiel := false
var hoch := true
var ui := CanvasLayer.new()
var spiel := Control.new()
var menue := Control.new()
var karte := Control.new()
var th := Theme.new()
var titel: Label
var zaehler: Label
var kasten: PanelContainer
var text: Label
var text_zeit := 0.0
var figuren_reihe: HBoxContainer
var figur_knopf: Array[Button] = []
var leiste: HBoxContainer
var knopf_zurueck: Button
var knopf_ki: Button
var knopf_tipp: Button
var banner: PanelContainer
var zeigen := false
var jetzt := Callable()
var toene := {}
var spieler: Array[AudioStreamPlayer] = []
var musik := AudioStreamPlayer.new()
var musik_nr := -1
var tipp_ort := Vector2.INF
var sieg_daten: Dictionary = {}
var letzter: Dictionary = {}

func _ready() -> void:
	fz = JavaScriptBridge.get_interface("FZ")
	sp = JavaScriptBridge.get_interface("SP")
	info = JSON.parse_string(str(sp.info()))
	g = int(info.g)
	var d = JSON.parse_string(str(fz.laden()))
	if d is Dictionary:
		if d.get("best") is Dictionary: stand.best = d.best
		if d.get("gesehen") is Dictionary: stand.gesehen = d.gesehen
		stand.ton = bool(d.get("ton", true))
		stand.rolle = clampi(int(d.get("rolle", 0)), 0, 1)
	var li := Spiellicht.setze(self, Color.BLACK, false)
	umgebung = li[0]
	(li[1] as DirectionalLight3D).rotation_degrees = Vector3(-60, 32, 0)
	kamera.fov = 28
	add_child(kamera)
	add_child(musik)
	musik.volume_db = -17
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		spieler.append(p)
	for t in ["an", "knopf", "sieg", "aua", "funk", "wachs", "klick", "schub", "schritt"]: toene[t] = load("res://ton/%s.wav" % t)
	_ui()
	get_viewport().size_changed.connect(_groesse)
	_groesse()
	_schaustueck()
	start_menue()
	if str(fz.raum()) != "":
		modus = "gast"
		sp.modus("gast", 1)
		fz.beitreten(str(fz.raum()))
	elif str(fz.param("level")) != "":
		allein()
		_befehl({"t": "level", "n": clampi(int(str(fz.param("level"))), 0, int(sp.anzahl()) - 1)})

func sichere() -> void: fz.sichern(JSON.stringify(stand))

# --- Ton ---
func ton(t: String) -> void:
	if not stand.ton: return
	for p in spieler:
		if not p.playing:
			p.stream = toene[t]
			p.volume_db = -20.0 if t == "schritt" else -8.0
			p.play()
			return

func _musik(k: int) -> void:
	if k == musik_nr: return
	musik_nr = k
	var s: AudioStreamOggVorbis = load("res://ton/ruhe%d.ogg" % ((k + g) % 3))
	s.loop = true
	musik.stream = s
	if stand.ton: musik.play()

func _ton_um() -> void:
	stand.ton = not stand.ton
	musik.stream_paused = not stand.ton
	if stand.ton and not musik.playing: musik.play()
	sichere()

# --- Bausteine ---
func _stil(farbe: Color, rad: int, rand := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = farbe
	s.set_corner_radius_all(rad)
	s.set_content_margin_all(rand)
	return s

func _kasten(farbe: Color, rad: int, rand: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _stil(farbe, rad, rand))
	return p

func _label(t: String, gr: int, farbe: Color, breit := 0.0, mitte := true) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", gr)
	l.add_theme_color_override("font_color", farbe)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mitte: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if breit > 0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = breit
		l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l

func knopf(t: String, farbe: Color, schrift: Color, gr := 30) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	_faerbe(b, farbe, schrift)
	b.add_theme_font_size_override("font_size", gr)
	b.pressed.connect(func(): ton("klick"))
	return b

func _faerbe(b: Button, farbe: Color, schrift: Color) -> void:
	for z in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: b.add_theme_color_override(z, schrift)
	b.add_theme_color_override("font_disabled_color", Color(schrift, 0.4))
	for z in [["normal", farbe], ["hover", farbe.lightened(0.08)], ["pressed", farbe.darkened(0.15)], ["disabled", Color(farbe, 0.55)]]:
		var s := _stil(z[1], 22, 10)
		s.border_color = farbe.darkened(0.28)
		s.border_width_bottom = 6 if z[0] in ["normal", "hover"] else 0
		b.add_theme_stylebox_override(z[0], s)

func _leeren(k: Control) -> void:
	for x in k.get_children():
		k.remove_child(x)
		x.queue_free()

func _saeule(k: Control, dunkel: float) -> VBoxContainer:
	_leeren(k)
	k.visible = true
	k.mouse_filter = Control.MOUSE_FILTER_STOP
	var f := ColorRect.new()
	f.color = Color(0.08, 0.09, 0.17, dunkel)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	k.add_child(f)
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := CenterContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	k.add_child(m)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18 if hoch else 10)
	m.add_child(v)
	return v

func _breit(v: Control, t: String, farbe: Color, schrift: Color, was: Callable, gross := true) -> Button:
	var b := knopf(t, farbe, schrift, 32 if gross else 27)
	b.custom_minimum_size = Vector2(590 if hoch else 480, (102 if gross else 82) if hoch else (72 if gross else 58))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(was)
	v.add_child(b)
	return b

func _zu(k: Control) -> void:
	_leeren(k)
	k.visible = false
	k.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ui() -> void:
	add_child(ui)
	th.default_font = load("res://fredoka.woff2")
	th.default_font_size = 28
	for c in [spiel, menue, karte]:
		ui.add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c.theme = th
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	titel = _label("", 32, CREME, 0, false)
	zaehler = _label("", 26, GOLD, 0, false)
	for l in [titel, zaehler]:
		l.add_theme_constant_override("outline_size", 10)
		l.add_theme_color_override("font_outline_color", TINTE)
		spiel.add_child(l)
	var m := knopf("Menü", CREME, TINTE, 27)
	m.name = "M"
	m.pressed.connect(pause)
	spiel.add_child(m)
	kasten = _kasten(CREME, 24, 16)
	kasten.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text = _label("", 27, TINTE, 600)
	kasten.add_child(text)
	spiel.add_child(kasten)
	figuren_reihe = HBoxContainer.new()
	figuren_reihe.add_theme_constant_override("separation", 12)
	spiel.add_child(figuren_reihe)
	for r in 2:
		var b := knopf(NAMEN[g][r], Bot.FARBE[g][r], Color.WHITE, 30)
		b.pressed.connect(func(): if modus == "solo": waehle_figur(r))
		figuren_reihe.add_child(b)
		figur_knopf.append(b)
	leiste = HBoxContainer.new()
	leiste.add_theme_constant_override("separation", 12)
	spiel.add_child(leiste)
	knopf_zurueck = knopf("Zurück", CREME, TINTE, 27)
	knopf_zurueck.pressed.connect(func(): _befehl({"t": "undo"}))
	leiste.add_child(knopf_zurueck)
	var ne := knopf("Neu", CREME, TINTE, 27)
	ne.pressed.connect(func(): _befehl({"t": "neu"}))
	leiste.add_child(ne)
	knopf_tipp = knopf("Tipp", CREME, TINTE, 27)
	knopf_tipp.pressed.connect(func(): sp.hilfe(rolle))
	leiste.add_child(knopf_tipp)
	knopf_ki = knopf("KI-Zug", CREME, TINTE, 27)
	knopf_ki.pressed.connect(func():
		if modus == "solo": sp.kiZug(1 - rolle)
		else:
			zeigen = true
			sag("Tippe auf ein Feld, um es deinem Freund zu zeigen.", 5))
	leiste.add_child(knopf_ki)
	banner = _kasten(CREME, 26, 24)
	banner.add_child(_label("Dein Freund ist gerade weg.\nIch verbinde euch neu …", 28, TINTE))
	spiel.add_child(banner)
	spiel.visible = false
	karte.visible = false
	menue.visible = false

func _groesse() -> void:
	var gr := Vector2(get_window().size)
	hoch = gr.y >= gr.x
	var soll := Vector2i(720, 1280) if hoch else Vector2i(1280, 720)
	if get_window().content_scale_size != soll: get_window().content_scale_size = soll
	_ordne.call_deferred()

func _ordne() -> void:
	var s := get_viewport().get_visible_rect().size
	titel.position = Vector2(24, 16)
	zaehler.position = Vector2(24, 58)
	var m: Button = spiel.get_node("M")
	m.size = Vector2(130, 80)
	m.position = Vector2(s.x - 150, 16)
	var b := minf(s.x - 40, 680) if hoch else 330.0
	for k in leiste.get_children(): k.custom_minimum_size = Vector2((b - 36) / 4, 92) if hoch else Vector2(112, 76)
	for k in figur_knopf: k.custom_minimum_size = Vector2((b - 12) / 2, 84) if hoch else Vector2(170, 76)
	leiste.reset_size()
	figuren_reihe.reset_size()
	if hoch:
		leiste.position = Vector2((s.x - b) / 2, s.y - 124)
		figuren_reihe.position = Vector2((s.x - b) / 2, s.y - 222)
	else:
		leiste.position = Vector2(s.x - 24 - 484, s.y - 96)
		figuren_reihe.position = Vector2(24, s.y - 96)
	banner.reset_size()
	banner.position = (s - banner.size) / 2
	if menue.visible and jetzt.is_valid(): jetzt.call()
	_kamera()

func _kamera() -> void:
	if brett == null: return
	var s := get_viewport().get_visible_rect().size
	var frei := Rect2(10, 205, s.x - 20, s.y - 205 - 250) if hoch else Rect2(20, 95, s.x - 40, s.y - 95 - 112)
	if not im_spiel: frei = Rect2(-40, 0, s.x + 80, s.y)
	var neig := deg_to_rad(66)
	var weg := Vector3(0, sin(neig), cos(neig))
	var m := Vector3(brett.W / 2.0, 0, brett.H / 2.0)
	var dist := 20.0
	for i in 14:
		kamera.look_at_from_position(m + weg * dist, m)
		var r := Rect2()
		var erst := true
		for p in [Vector3(-0.75, 0, -0.75), Vector3(brett.W + 0.75, 0, -0.75), Vector3(-0.75, 0, brett.H + 0.75), Vector3(brett.W + 0.75, 0, brett.H + 0.75), Vector3(brett.W / 2.0, 1.1, 0)]:
			var q := kamera.unproject_position(p)
			if erst: r = Rect2(q, Vector2.ZERO)
			erst = false
			r = r.expand(q)
		dist *= clampf(maxf(r.size.x / frei.size.x, r.size.y / frei.size.y), 0.6, 1.6)
		var jepx := (brett.W + 1.5) / maxf(r.size.x, 1)
		m.z += (r.get_center().y - frei.get_center().y) * jepx / sin(neig)

# --- Menüs ---
func _schaustueck() -> void:
	im_spiel = false
	var d: Dictionary = JSON.parse_string(str(sp.level(mini(12, int(sp.anzahl()) - 1))))
	_neues_brett(d, 2, {"S": {"b": d.bloecke.map(func(b): return b[0]), "f": 0, "p": d.start}, "auf": false})

func _neues_brett(d: Dictionary, kap: int, a: Dictionary) -> void:
	if brett: brett.queue_free()
	brett = Brett.new(g, d, kap, a)
	add_child(brett)
	brett.klang.connect(ton)
	umgebung.background_color = Color(brett.T.tief).darkened(0.4)
	_musik(kap)
	_kamera()

func start_menue() -> void:
	jetzt = start_menue
	spiel.visible = false
	var v := _saeule(menue, 0.42)
	var t := _label(str(info.name).replace(" & ", "\n& ") if hoch else str(info.name), 124 if hoch else 84, GOLD)
	t.add_theme_constant_override("line_spacing", -32)
	t.add_theme_constant_override("outline_size", 24)
	t.add_theme_color_override("font_outline_color", TINTE)
	v.add_child(t)
	v.add_child(_label("Knobeln zu zweit. Ohne Zeitdruck, aber nichts für nebenbei.", 29 if hoch else 25, CREME, 600))
	if hoch: v.add_child(_label(" ", 14, CREME))
	_breit(v, "Allein spielen", Bot.FARBE[g][1], Color.WHITE, allein)
	_breit(v, "Online: Raum öffnen", Bot.FARBE[g][0], Color.WHITE, func():
		modus = "host"
		rolle = stand.rolle
		sp.modus("host", rolle)
		fz.host())
	_breit(v, "Online: Raum betreten", Bot.FARBE[g][0], Color.WHITE, func():
		modus = "gast"
		sp.modus("gast", 1)
		fz.frage())
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	for e in [["So geht’s", func(): erklaere(0, Callable())], ["Ton: an" if stand.ton else "Ton: aus", func():
		_ton_um()
		start_menue()]]:
		var b := knopf(e[0], CREME, TINTE, 27)
		b.custom_minimum_size = Vector2(288 if hoch else 233, 82 if hoch else 58)
		b.pressed.connect(e[1])
		h.add_child(b)
	_breit(v, "Online bin ich " + NAMEN[g][stand.rolle], CREME, TINTE, func():
		stand.rolle = 1 - stand.rolle
		sichere()
		start_menue(), false)

func allein() -> void:
	modus = "solo"
	rolle = 0
	sp.modus("solo", 0)
	level_menue()

func _offen(i: int) -> bool: return i < stand.best.size() + 3 or stand.best.has(str(i))

func _sterne(i: int) -> int:
	if not stand.best.has(str(i)): return 0
	var b := int(stand.best[str(i)])
	var p := int(info.par[i])
	return 3 if b <= p else (2 if b <= ceili(p * 1.4) else 1)

func level_menue() -> void:
	jetzt = level_menue
	im_spiel = false
	spiel.visible = false
	var v := _saeule(menue, 0.72)
	v.add_theme_constant_override("separation", 12 if hoch else 7)
	var su := 0
	for i in int(sp.anzahl()): su += _sterne(i)
	v.add_child(_label("Rätsel wählen", 46 if hoch else 32, CREME))
	v.add_child(_label("%d von %d Sternen" % [su, int(sp.anzahl()) * 3], 27 if hoch else 22, GOLD))
	for k in 4:
		v.add_child(_label(KAPITEL[g][k][0], 28 if hoch else 22, CREME, 0, false))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		v.add_child(h)
		for i in range(k * 5, k * 5 + 5):
			var auf := _offen(i)
			var b := knopf(str(i + 1), Color(Brett.THEMEN[g][k].wand2), Color.WHITE, 38 if hoch else 28)
			b.custom_minimum_size = Vector2(122, 118) if hoch else Vector2(150, 74)
			b.disabled = not auf
			b.pressed.connect(func(): _befehl({"t": "level", "n": i}))
			var st := _sterne(i)
			var z := Control.new()
			z.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(z)
			z.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			z.draw.connect(func():
				if auf: for q in 3: _stern(z, Vector2(z.size.x / 2 + (q - 1) * 28, z.size.y - 22), 11, GOLD if q < st else Color(0, 0, 0, 0.25)))
			h.add_child(b)
	v.add_child(_label("Es sind immer drei ungelöste Rätsel offen.", 23 if hoch else 19, Color(CREME, 0.8)))
	_breit(v, "Zurück", CREME, TINTE, raus, false)

func _stern(z: Control, m: Vector2, r: float, f: Color) -> void:
	var p := PackedVector2Array()
	for i in 10: p.append(m + Vector2.from_angle(-PI / 2 + i * PI / 5) * (r if i % 2 == 0 else r * 0.45))
	z.draw_colored_polygon(p, f)

func raus() -> void:
	sp.raus()
	modus = ""
	_schaustueck()
	start_menue()

func pause() -> void:
	jetzt = pause
	var v := _saeule(menue, 0.65)
	v.add_child(_label("Pause", 60, GOLD))
	_breit(v, "Weiterspielen", Bot.FARBE[g][1], Color.WHITE, func(): _zu(menue))
	_breit(v, "Regeln ansehen", CREME, TINTE, func():
		_zu(menue)
		erklaere(n / 5, Callable()))
	_breit(v, "Ton: an" if stand.ton else "Ton: aus", CREME, TINTE, func():
		_ton_um()
		pause())
	_breit(v, "Rätselauswahl" if modus != "gast" else "Verlassen", Bot.FARBE[g][0], Color.WHITE, func():
		if modus == "gast": raus()
		else:
			sp.menue()
			level_menue())

func warte() -> void:
	if jetzt == warte and menue.visible: return
	jetzt = warte
	im_spiel = false
	spiel.visible = false
	var v := _saeule(menue, 0.6)
	v.add_child(_label("Verbunden!\nDein Freund wählt ein Rätsel …", 38, CREME, 600))
	_breit(v, "Verlassen", CREME, TINTE, raus, false)

func sieg() -> void:
	jetzt = sieg
	var z := int(sieg_daten.zuege)
	var p := int(sieg_daten.par)
	var v := _saeule(menue, 0.55)
	var ende := n == int(sp.anzahl()) - 1
	v.add_child(_label("Meisterhaft!" if z <= p else "Gelöst!", 84 if hoch else 60, GOLD))
	var st := 3 if z <= p else (2 if z <= ceili(p * 1.4) else 1)
	var s := Control.new()
	s.custom_minimum_size = Vector2(360, 110)
	s.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	s.draw.connect(func(): for q in 3: _stern(s, Vector2(180 + (q - 1) * 112, 55), 48, GOLD if q < st else Color(1, 1, 1, 0.18)))
	v.add_child(s)
	v.add_child(_label("%d Züge. %s" % [z, "Besser geht es nicht." if z <= p else "Es geht auch in %d." % p], 32, CREME, 600))
	if not ende: _breit(v, "Nächstes Rätsel", Bot.FARBE[g][0], Color.WHITE, func(): _befehl({"t": "weiter"}))
	_breit(v, "Nochmal", CREME, TINTE, func(): _befehl({"t": "neu"}), false)
	if modus != "gast": _breit(v, "Rätselauswahl", CREME, TINTE, func():
		sp.menue()
		level_menue(), false)

# --- Regeln mit animiertem Beispiel ---
func erklaere(k: int, zu: Callable) -> void:
	var v := _saeule(karte, 0.75)
	var p := _kasten(CREME, 32, 24)
	v.add_child(p)
	var innen: BoxContainer = VBoxContainer.new() if hoch else HBoxContainer.new()
	innen.add_theme_constant_override("separation", 14 if hoch else 24)
	p.add_child(innen)
	var li := VBoxContainer.new()
	li.add_theme_constant_override("separation", 10)
	innen.add_child(li)
	var re := VBoxContainer.new()
	re.add_theme_constant_override("separation", 12)
	re.alignment = BoxContainer.ALIGNMENT_CENTER
	innen.add_child(re)
	li.add_child(_label(KAPITEL[g][k][0], 42 if hoch else 34, TINTE))
	li.add_child(_label(KAPITEL[g][k][1], 27 if hoch else 23, TINTE, 600))
	var schau := Schau.new(g, k, JSON.parse_string(str(sp.demo(k))))
	schau.custom_minimum_size = Vector2(620, 280)
	li.add_child(schau)
	var u := _label("", 26, Color("6a4a9a"), 600)
	u.custom_minimum_size.y = 70
	u.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	li.add_child(u)
	schau.satz.connect(func(t: String): u.text = t)
	var br := 590.0 if hoch else 420.0
	for r in 2:
		var q := _kasten(Bot.FARBE[g][r].lerp(Color.WHITE, 0.8), 20, 14)
		q.add_child(_label("%s %s" % [NAMEN[g][r], KANN[g][r]], 26 if hoch else 23, TINTE, br, false))
		re.add_child(q)
	re.add_child(_label("Farbige Felder darf nur die Figur mit dieser Farbe betreten. Schienen sind nur für %s." % ("Kisten" if g == 0 else "Blöcke"), 23 if hoch else 21, TINTE, br, false))
	re.add_child(_label("Tippe auf %s: Leuchtende Felder zeigen, was deine Figur damit machen kann. Tippe auf den Boden zum Laufen." % ("eine Kiste" if g == 0 else "einen Block"), 23 if hoch else 21, TINTE, br, false))
	var b := knopf("Verstanden", Bot.FARBE[g][0], Color.WHITE, 32)
	b.custom_minimum_size.y = 88 if hoch else 66
	b.pressed.connect(func():
		_zu(karte)
		if zu.is_valid(): zu.call())
	re.add_child(b)

# --- Spiel ---
func _befehl(b: Dictionary) -> void: sp.befehl(JSON.stringify(b))

func sag(t: String, dauer := 6.0) -> void:
	text.text = t
	text_zeit = dauer
	kasten.visible = t != ""

func waehle_figur(r: int) -> void:
	rolle = r
	_waehle_block(-1)
	_knoepfe()

func _knoepfe() -> void:
	if brett == null: return
	brett.aktiv(rolle)
	for r in 2:
		var an := r == rolle
		var f: Color = Bot.FARBE[g][r]
		_faerbe(figur_knopf[r], f if an else f.lerp(Color("5a5c70"), 0.72), Color.WHITE if an else Color(1, 1, 1, 0.75))
		figur_knopf[r].text = NAMEN[g][r] + ("  (du)" if modus != "solo" and an else "")
	knopf_ki.text = "KI-Zug" if modus == "solo" else "Zeigen"

func _waehle_block(b: int) -> void:
	gewaehlt = b
	moegl = []
	if b >= 0: moegl = JSON.parse_string(str(sp.moeglich(rolle, b)))
	brett.zeig_moeglich(b, moegl)

func _starte(e: Dictionary) -> void:
	n = int(e.n)
	im_spiel = true
	_zu(menue)
	spiel.visible = true
	jetzt = Callable()
	gewaehlt = -1
	zeigen = false
	if modus != "solo": rolle = int(sp.ich())
	_neues_brett(JSON.parse_string(str(sp.level(n))), n / 5, e.a)
	titel.text = "%d  %s" % [n + 1, KAPITEL[g][n / 5][0]]
	_zahl(e.a)
	_knoepfe()
	_ordne()
	sag("")
	var k := str(n / 5)
	if n == 0: sag("Tippe auf %s. Leuchtende Felder zeigen, wohin %s kommt." % ["die Kiste" if g == 0 else "einen Block", "sie" if g == 0 else "er"], 12)
	if not stand.gesehen.has(k):
		stand.gesehen[k] = true
		sichere()
		erklaere(n / 5, Callable())

func _zahl(a: Dictionary) -> void:
	letzter = a
	zaehler.text = "Züge %d   Bestlösung %d" % [int(a.zuege), int(info.par[n])]
	knopf_zurueck.disabled = int(a.tief) == 0

func _ereignis(e: Dictionary) -> void:
	match str(e.t):
		"level": _starte(e)
		"geh", "zug":
			if not im_spiel: return
			_waehle_block(-1)
			brett.zeiger_zeit = 0
			brett.spiele(e)
			_zahl(e.a)
			if e.t == "zug" and text_zeit > 0: text_zeit = minf(text_zeit, 0.4)
		"zurueck":
			if not im_spiel: return
			_waehle_block(-1)
			brett.setze(e.a)
			ton("klick")
			_zahl(e.a)
			if menue.visible and jetzt == sieg: _zu(menue)
		"sieg":
			sieg_daten = e
			var k := str(int(e.n))
			if not stand.best.has(k) or int(stand.best[k]) > int(e.zuege): stand.best[k] = int(e.zuege)
			sichere()
			_feier()
		"text": sag(e.s, 7)
		"zeig":
			sag(e.s, 7)
			if modus == "solo" and int(e.r) != rolle: waehle_figur(int(e.r))
			brett.zeig(int(e.c), int(e.ziel))
		"wink":
			if im_spiel:
				brett.zeig(int(e.c), int(e.c))
				ton("funk")
		"nein":
			sag("Da kommt %s nicht hin." % NAMEN[g][rolle], 2.5)
			ton("aua")
		"denkt": knopf_tipp.text = "Denkt …" if e.an else "Tipp"
		"verbunden":
			ton("knopf")
			if modus == "host" and not im_spiel: level_menue()
		"warte": warte()
		"abbruch":
			modus = ""
			_schaustueck()
			start_menue()

func _feier() -> void:
	var b := brett
	while is_instance_valid(b) and not b.ruhig(): await get_tree().process_frame
	if not is_instance_valid(b) or b != brett or not letzter.get("fertig", false): return
	b.jubel()
	ton("sieg")
	await get_tree().create_timer(1.1).timeout
	if is_instance_valid(b) and b == brett and letzter.get("fertig", false): sieg()

func _process(dt: float) -> void:
	var roh := str(sp.hol())
	if roh != "":
		var l = JSON.parse_string(roh)
		if l is Array: for e in l: _ereignis(e)
	text_zeit -= dt
	if text_zeit <= 0: kasten.visible = false
	if kasten.visible:
		kasten.size = kasten.get_combined_minimum_size()
		var s := spiel.size
		kasten.position = Vector2((s.x - kasten.size.x) / 2, 108 if hoch else 14)
	banner.visible = im_spiel and modus in ["host", "gast"] and float(fz.stille()) > 4.5

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			tipp_ort = e.position
			if stand.ton and not musik.playing: musik.play()
		elif tipp_ort != Vector2.INF and tipp_ort.distance_to(e.position) < 40:
			_tippe(e.position)
			tipp_ort = Vector2.INF
	elif e is InputEventKey and e.pressed and not e.echo and im_spiel and not menue.visible and not karte.visible:
		match e.physical_keycode:
			KEY_Z, KEY_BACKSPACE, KEY_U: _befehl({"t": "undo"})
			KEY_TAB, KEY_SPACE: if modus == "solo": waehle_figur(1 - rolle)
			KEY_R: _befehl({"t": "neu"})
			KEY_ESCAPE: _waehle_block(-1)

func _feld(o: Vector2, y: float) -> int:
	var a := kamera.project_ray_origin(o)
	var d := kamera.project_ray_normal(o)
	var p := a + d * ((y - a.y) / d.y)
	var x := floori(p.x)
	var z := floori(p.z)
	return z * brett.W + x if x >= 0 and z >= 0 and x < brett.W and z < brett.H else -1

func _tippe(o: Vector2) -> void:
	if not im_spiel or menue.visible or karte.visible or brett == null: return
	for k in [leiste, figuren_reihe, spiel.get_node("M")]: if (k as Control).get_global_rect().grow(6).has_point(o): return
	if not brett.ruhig() or letzter.get("fertig", false): return
	var oben := _feld(o, 0.8)
	var unten := _feld(o, 0.0)
	if zeigen:
		zeigen = false
		sag("")
		if unten >= 0:
			sp.wink(unten)
			brett.zeig(unten, unten)
		return
	var bl: Array = brett.stand.S.b.map(func(x): return int(x))
	if gewaehlt >= 0:
		for c in [unten, _feld(o, 0.4), oben]:
			for m in moegl:
				if int(m.z) == c and c >= 0:
					m.t = "zug"
					_befehl(m)
					_waehle_block(-1)
					return
	for c in [oben, _feld(o, 0.4), unten]:
		var b := bl.find(c) if c >= 0 else -1
		if b >= 0:
			if b == gewaehlt:
				_waehle_block(-1)
				return
			_waehle_block(b)
			ton("klick")
			if moegl.is_empty():
				var ding := "Diese Kiste" if g == 0 else "Diesen Block"
				var andere: Array = JSON.parse_string(str(sp.moeglich(1 - rolle, b)))
				sag("%s kann %s gerade nicht bewegen." % [NAMEN[g][rolle], ding.to_lower().replace("kiste", "Kiste").replace("block", "Block")] + (" %s schon." % NAMEN[g][1 - rolle] if not andere.is_empty() else ""), 3.5)
			return
	_waehle_block(-1)
	if modus == "solo":
		var er := int(brett.stand.S.p[1 - rolle])
		if er in [unten, _feld(o, 0.4), oben] and er != int(brett.stand.S.p[rolle]):
			waehle_figur(1 - rolle)
			ton("klick")
			return
	if unten >= 0 and brett.feld(unten) != "#": _befehl({"t": "geh", "r": rolle, "c": unten})
