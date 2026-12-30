class_name Anzeige
extends CanvasLayer
# Menues, Knoepfe, Touch-Steuerung, Erklärungen, Sprechblasen. Hoch- und Querformat.
var g: Node
var flaeche := Control.new()     # zeichnet Stick, Blasen, Schilder, Zeichenfolge
var spiel := Control.new()
var menue := Control.new()
var karte := Control.new()
var th := Theme.new()
var knopf_tat: Button
var leiste: HBoxContainer
var titel: Label
var aufgabe: PanelContainer
var aufgabe_wer: Label
var aufgabe_text: Label
var aufgabe_stil: StyleBoxFlat
var meldung := ""
var meldung_zeit := 0.0
var banner: PanelContainer
var banner_text: Label
var stick_id := -1
var stick_von := Vector2.ZERO
var stick := Vector2.ZERO
var stick_da := false
var font: Font
var jetzt := Callable()          # aktuelles Menü, für Neuaufbau beim Drehen
var karte_welt := -1
var hoch := true
const TINTE := Color("33304a")
const CREME := Color("fff6e6")
const ROT := Color("ef6b57")
const PETROL := Color("2f8f94")
const GOLD := Color("ffd25e")
const ROLLE := [Color("2f8f94"), Color("e2553f")]

func _init(spielknoten: Node) -> void:
	g = spielknoten

func _ready() -> void:
	font = load("res://fredoka.woff2")
	th.default_font = font
	th.default_font_size = 30
	for c in [spiel, flaeche, menue, karte]:
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c.theme = th
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flaeche.draw.connect(_male)
	titel = _label("", 28, CREME)
	titel.add_theme_constant_override("outline_size", 10)
	titel.add_theme_color_override("font_outline_color", TINTE)
	spiel.add_child(titel)
	leiste = HBoxContainer.new()
	leiste.add_theme_constant_override("separation", 12)
	spiel.add_child(leiste)
	for e in ["tipp", "neu", "menue"]:
		var b := knopf("", CREME, TINTE, 30)
		b.custom_minimum_size = Vector2(84, 80)
		var z := Control.new()
		z.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		z.mouse_filter = Control.MOUSE_FILTER_IGNORE
		z.draw.connect(_sinnbild.bind(z, e))
		b.add_child(z)
		b.pressed.connect({"tipp": g.tipp, "neu": g.neustart, "menue": pause_menue}[e])
		leiste.add_child(b)
	aufgabe = PanelContainer.new()
	aufgabe_stil = _stil(CREME, 26, 16)
	aufgabe_stil.border_width_left = 14
	aufgabe_stil.content_margin_left = 30
	aufgabe.add_theme_stylebox_override("panel", aufgabe_stil)
	aufgabe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aufgabe.add_child(v)
	aufgabe_wer = _label("", 24, TINTE)
	aufgabe_text = _label("", 28, TINTE)
	aufgabe_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(aufgabe_wer)
	v.add_child(aufgabe_text)
	spiel.add_child(aufgabe)
	knopf_tat = knopf("", ROT, Color.WHITE, 32)
	knopf_tat.button_down.connect(func(): g.tat())
	spiel.add_child(knopf_tat)
	banner = _kasten(CREME, 28, 26)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 16)
	banner.add_child(bv)
	banner_text = _label("", 30, TINTE)
	banner_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(banner_text)
	var bk := knopf("Mit KI weiterspielen", PETROL, Color.WHITE)
	bk.pressed.connect(func(): g.ki_uebernimmt())
	bv.add_child(bk)
	spiel.add_child(banner)
	banner.visible = false
	spiel.visible = false

# Anordnung für Hoch- oder Querformat
func ordne(h: bool) -> void:
	var neu := h != hoch
	hoch = h
	titel.position = Vector2(26, 34)
	leiste.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	leiste.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	leiste.offset_left = -20
	leiste.offset_right = -20
	leiste.offset_top = 18
	leiste.offset_bottom = 18
	aufgabe.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	aufgabe_text.custom_minimum_size.x = 612 if hoch else 520
	knopf_tat.custom_minimum_size = Vector2(250, 150) if hoch else Vector2(230, 120)
	knopf_tat.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	knopf_tat.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	knopf_tat.grow_vertical = Control.GROW_DIRECTION_BEGIN
	knopf_tat.offset_left = -28
	knopf_tat.offset_right = -28
	knopf_tat.offset_top = -44 if hoch else -26
	knopf_tat.offset_bottom = -44 if hoch else -26
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	if neu:
		if menue.visible and jetzt.is_valid(): jetzt.call()
		if karte_welt >= 0: erklaere(karte_welt, _karte_zu)

func _sinnbild(z: Control, art: String) -> void:
	var m := z.size / 2 - Vector2(0, 2)
	match art:
		"tipp": z.draw_string(font, m + Vector2(-30, 15), "Tipp", HORIZONTAL_ALIGNMENT_CENTER, 60, 27, TINTE)
		"neu":
			z.draw_arc(m, 19, -1.0, 4.1, 28, TINTE, 7, true)
			var p := m + Vector2.from_angle(-1.0) * 19
			z.draw_colored_polygon(PackedVector2Array([p + Vector2(-16, -8), p + Vector2(10, -13), p + Vector2(4, 14)]), TINTE)
		"menue": for i in 3: z.draw_line(m + Vector2(-20, -14 + i * 14), m + Vector2(20, -14 + i * 14), TINTE, 7, true)

func _label(t: String, gr: int, farbe: Color, mitte := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", gr)
	l.add_theme_color_override("font_color", farbe)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mitte: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _absatz(t: String, gr: int, farbe: Color, breit: float) -> Label:
	var l := _label(t, gr, farbe, true)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = breit
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l

func _stil(farbe: Color, rad: int, rand := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = farbe
	s.set_corner_radius_all(rad)
	s.set_content_margin_all(rand)
	s.anti_aliasing = true
	return s

func _kasten(farbe: Color, rad: int, rand: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _stil(farbe, rad, rand))
	return p

func knopf(t: String, farbe: Color, schrift: Color, gr := 30) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", gr)
	for z in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: b.add_theme_color_override(z, schrift)
	b.add_theme_color_override("font_disabled_color", Color(schrift, 0.65))
	for z in [["normal", farbe], ["hover", farbe.lightened(0.08)], ["pressed", farbe.darkened(0.15)], ["disabled", Color(farbe.lerp(Color("6d6a86"), 0.6), 0.85)]]:
		var s := _stil(z[1], 24, 12)
		s.border_color = farbe.darkened(0.25) if z[0] != "disabled" else Color.TRANSPARENT
		s.border_width_bottom = 7 if z[0] != "pressed" else 0
		b.add_theme_stylebox_override(z[0], s)
	b.pressed.connect(func(): g.ton("klick"))
	return b

func sag(t: String, dauer := 5.0) -> void:
	meldung = t
	meldung_zeit = dauer

# wer: -1 neutral, sonst Rolle, die dran ist
func zeig_aufgabe(wer: int, t: String) -> void:
	if meldung_zeit > 0:
		wer = -1
		t = meldung
	aufgabe.visible = t != ""
	if t == "" or aufgabe_text.text == t and aufgabe_wer.visible == (wer >= 0): return
	aufgabe_wer.visible = wer >= 0
	if wer >= 0:
		aufgabe_wer.text = "Du bist dran" if wer == g.ich else "%s ist dran" % Worte.NAME[wer]
		aufgabe_wer.add_theme_color_override("font_color", ROLLE[wer])
	aufgabe_stil.border_color = ROLLE[wer] if wer >= 0 else GOLD
	aufgabe_text.text = t

func _leeren(k: Control) -> void:
	for x in k.get_children():
		k.remove_child(x)
		x.queue_free()

func leer(dunkel := 0.45) -> VBoxContainer:
	_leeren(menue)
	menue.visible = true
	spiel.visible = false
	return _saeule(menue, dunkel)

func _saeule(eltern: Control, dunkel: float) -> VBoxContainer:
	var f := ColorRect.new()
	f.color = Color(0.1, 0.11, 0.2, dunkel)
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	eltern.add_child(f)
	var mitte := CenterContainer.new()
	mitte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	eltern.add_child(mitte)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18 if hoch else 11)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	mitte.add_child(v)
	return v

func _breit(v: Container, t: String, farbe: Color, schrift: Color, was: Callable, gross := true) -> Button:
	var b := knopf(t, farbe, schrift, 32 if gross else 26)
	b.custom_minimum_size = Vector2(580 if hoch else 480, (100 if gross else 80) if hoch else (72 if gross else 58))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(was)
	v.add_child(b)
	return b

func start_menue() -> void:
	jetzt = start_menue
	var v := leer(0.25)
	var t := _label("Flick\n& Zwirn" if hoch else "Flick & Zwirn", 128 if hoch else 84, GOLD, true)
	t.add_theme_constant_override("line_spacing", -34)
	t.add_theme_constant_override("outline_size", 26)
	t.add_theme_color_override("font_outline_color", TINTE)
	v.add_child(t)
	v.add_child(_absatz("Zwei Stofffiguren, fünf Welten. Keiner schafft es allein.", 30 if hoch else 25, CREME, 580))
	if hoch: v.add_child(_luft(30))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 16)
	v.add_child(h)
	for i in 2:
		var b := knopf(["Ich bin Zwirn", "Ich bin Flick"][i], ROLLE[i] if g.ich == i else CREME, Color.WHITE if g.ich == i else TINTE, 28)
		b.custom_minimum_size = Vector2(282 if hoch else 232, 90 if hoch else 64)
		b.pressed.connect(func():
			g.ich = i
			g.sichere()
			g.schau_level()
			start_menue())
		h.add_child(b)
	_breit(v, "Mit KI-Partner spielen", PETROL, Color.WHITE, func(): g.mit_ki())
	_breit(v, "Online: Raum öffnen", ROT, Color.WHITE, func(): g.raum_oeffnen())
	_breit(v, "Online: Raum betreten", ROT, Color.WHITE, func(): g.raum_betreten())
	var h2 := HBoxContainer.new()
	h2.alignment = BoxContainer.ALIGNMENT_CENTER
	h2.add_theme_constant_override("separation", 16)
	v.add_child(h2)
	var hi := knopf("So geht’s", CREME, TINTE, 26)
	hi.custom_minimum_size = Vector2(282 if hoch else 232, 80 if hoch else 56)
	hi.pressed.connect(func(): grundlagen())
	h2.add_child(hi)
	var a := knopf("Ton: an" if g.ton_an else "Ton: aus", CREME, TINTE, 26)
	a.custom_minimum_size = hi.custom_minimum_size
	a.pressed.connect(func():
		g.ton_um()
		a.text = "Ton: an" if g.ton_an else "Ton: aus")
	h2.add_child(a)

func _luft(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c

func level_menue() -> void:
	jetzt = level_menue
	var v := leer(0.6)
	var knoepfe := 0
	for k in g.stand.knopf: if g.stand.knopf[k]: knoepfe += 1
	v.add_child(_label("Level wählen", 48 if hoch else 34, CREME, true))
	v.add_child(_label("Goldknöpfe: %d von 15" % knoepfe, 28 if hoch else 22, GOLD, true))
	var gr := GridContainer.new()
	gr.columns = 3 if hoch else 5
	gr.add_theme_constant_override("h_separation", 12)
	gr.add_theme_constant_override("v_separation", 10)
	if hoch:
		for welt in 5:
			var z := HBoxContainer.new()
			z.add_theme_constant_override("separation", 12)
			var l := _label(Levels.WELTEN[welt].name, 26, GOLD)
			v.add_child(l)
			for i in 3: z.add_child(_level_knopf(welt * 3 + i, Vector2(214, 124)))
			v.add_child(z)
	else:
		v.add_child(gr)
		for welt in 5: gr.add_child(_label(Levels.WELTEN[welt].name, 22, GOLD, true))
		for z in 3: for welt in 5: gr.add_child(_level_knopf(welt * 3 + z, Vector2(218, 100)))
	_breit(v, "Zurück", CREME, TINTE, func(): g.raus(), false)

func _level_knopf(i: int, gr: Vector2) -> Button:
	var welt := i / 3
	var offen: bool = i <= int(g.stand.weit)
	var b := knopf("%d\n%s" % [i + 1, Levels.ALLE[i].name if offen else "gesperrt"], Color(Ansicht.FARBEN[welt].wand).lerp(Color("4a4a7a"), 0.12), Color.WHITE, 22 if hoch else 19)
	b.custom_minimum_size = gr
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.disabled = not offen
	if g.stand.knopf.get(str(i), false):
		var p := _kasten(Color("ffcc33"), 14, 0)
		p.custom_minimum_size = Vector2(26, 26)
		p.position = Vector2(12, 10)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(p)
	b.pressed.connect(func(): g.waehle(i))
	return b

func warte_menue() -> void:
	jetzt = warte_menue
	var v := leer()
	v.add_child(_absatz("Verbunden!\nDein Freund wählt ein Level …", 38, CREME, 600))
	_breit(v, "Verlassen", CREME, TINTE, func(): g.raus(), false)

func pause_menue() -> void:
	jetzt = pause_menue
	var v := leer(0.6)
	v.add_child(_label("Pause", 60, GOLD, true))
	_breit(v, "Weiterspielen", PETROL, Color.WHITE, func(): zurueck())
	_breit(v, "Diese Welt erklären", CREME, TINTE, func(): erklaere(g.sim.nr / 3, func(): zurueck()))
	_breit(v, "Hilfe: an" if g.stand.hilfe else "Hilfe: aus", CREME, TINTE, func():
		g.stand.hilfe = not g.stand.hilfe
		g.sichere()
		pause_menue())
	_breit(v, "Ton: an" if g.ton_an else "Ton: aus", CREME, TINTE, func():
		g.ton_um()
		pause_menue())
	_breit(v, "Levelauswahl" if g.modus != "gast" else "Verlassen", ROT, Color.WHITE, func(): g.zum_menue())

func zurueck() -> void:
	if g.laeuft: im_spiel(g.sim.nr)

func sieg(num: int, sek: float, stern: bool, darf: bool) -> void:
	jetzt = sieg.bind(num, sek, stern, darf)
	_karte_weg()
	var v := leer()
	var welt := num / 3
	var ende := num == Levels.ALLE.size() - 1
	var t := _absatz("Alle Welten geschafft!" if ende else ("%s geschafft!" % Levels.WELTEN[welt].name if num % 3 == 2 else "Geschafft!"), 68 if hoch else 56, GOLD, 640)
	t.add_theme_constant_override("outline_size", 18)
	t.add_theme_color_override("font_outline_color", TINTE)
	v.add_child(t)
	v.add_child(_label("Zeit %d:%02d" % [int(sek) / 60, int(sek) % 60], 34, CREME, true))
	v.add_child(_label("Goldknopf gefunden!" if stern else "Der Goldknopf fehlt noch.", 30, CREME, true))
	if num % 3 == 2 and not ende: v.add_child(_absatz("Weiter geht es im %s." % Levels.WELTEN[welt + 1].name, 30, CREME, 600))
	if not ende: _breit(v, "Nächstes Level", ROT, Color.WHITE, func(): g.weiter())
	_breit(v, "Nochmal", CREME, TINTE, func(): g.neustart(), false)
	if darf: _breit(v, "Levelauswahl", CREME, TINTE, func(): g.zum_menue(), false)

func im_spiel(num: int) -> void:
	menue.visible = false
	_leeren(menue)
	jetzt = Callable()
	spiel.visible = true
	titel.text = "%d  %s" % [num + 1, Levels.ALLE[num].name]
	stick = Vector2.ZERO
	stick_id = -1
	aufgabe_text.text = ""
	aufgabe.visible = false
	knopf_tat.visible = false

# --- Erklärkarten ---
var _karte_zu := Callable()
func _karte_weg() -> void:
	_leeren(karte)
	karte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	karte_welt = -1

func erklaere(welt: int, zu: Callable) -> void:
	_leeren(karte)
	karte_welt = welt
	_karte_zu = zu
	karte.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := _saeule(karte, 0.62)
	var p := _kasten(CREME, 34, 24)
	v.add_child(p)
	var innen: BoxContainer = VBoxContainer.new() if hoch else HBoxContainer.new()
	innen.add_theme_constant_override("separation", 16 if hoch else 24)
	p.add_child(innen)
	var links := VBoxContainer.new()
	links.add_theme_constant_override("separation", 10)
	innen.add_child(links)
	var rechts := VBoxContainer.new()
	rechts.add_theme_constant_override("separation", 14)
	rechts.alignment = BoxContainer.ALIGNMENT_CENTER
	innen.add_child(rechts)
	var w: Dictionary = Levels.WELTEN[welt]
	links.add_child(_label("Welt %d: %s" % [welt + 1, w.name], 42 if hoch else 34, TINTE, true))
	links.add_child(_label(w.tip, 28 if hoch else 24, PETROL, true))
	var schau := Schaubild.new(welt)
	schau.custom_minimum_size = Vector2(610, 330)
	links.add_child(schau)
	var text := _absatz("", 27, TINTE, 600)
	text.custom_minimum_size.y = 74
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	links.add_child(text)
	schau.satz.connect(func(t: String, r: int):
		text.text = t
		text.add_theme_color_override("font_color", ROLLE[r] if r >= 0 else TINTE))
	for r in 2:
		var k := _kasten(ROLLE[r].lerp(Color.WHITE, 0.82), 22, 16)
		var kv := VBoxContainer.new()
		kv.add_theme_constant_override("separation", 0)
		k.add_child(kv)
		kv.add_child(_label(Worte.NAME[r] + ("  (das bist du)" if g.laeuft and r == g.ich else ""), 30, ROLLE[r]))
		var l := _label(w.kann[r], 26, TINTE)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 580 if hoch else 430
		kv.add_child(l)
		rechts.add_child(k)
	var b := knopf("Los geht’s", ROT, Color.WHITE, 34)
	b.custom_minimum_size = Vector2(0, 92 if hoch else 74)
	b.pressed.connect(func():
		var c := _karte_zu
		_karte_weg()
		if c.is_valid(): c.call())
	rechts.add_child(b)

func grundlagen() -> void:
	jetzt = grundlagen
	var v := leer(0.65)
	v.add_child(_label("So geht’s", 56 if hoch else 40, GOLD, true))
	var br := 620.0 if hoch else 1000.0
	for z in ["Bringt beide Figuren auf die leuchtenden Zielfelder.",
		"Laufen: Finger links unten aufsetzen und ziehen. Am PC mit den Pfeiltasten.",
		"Handeln: Stell dich neben ein Ding, dann erscheint rechts der rote Knopf. Am PC die Leertaste.",
		"„Tipp“ zeigt dir jederzeit den nächsten Schritt."]:
		var k := _kasten(CREME, 22, 16 if hoch else 9)
		var l := _label(z, 27 if hoch else 23, TINTE)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = br
		k.add_child(l)
		v.add_child(k)
	v.add_child(_label("Welten ansehen", 28, CREME, true))
	var gr := GridContainer.new()
	gr.columns = 2 if hoch else 5
	gr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	gr.add_theme_constant_override("h_separation", 12)
	gr.add_theme_constant_override("v_separation", 12)
	v.add_child(gr)
	for i in 5:
		var b := knopf(Levels.WELTEN[i].name, Color(Ansicht.FARBEN[i].wand).lerp(Color("4a4a7a"), 0.12), Color.WHITE, 26 if hoch else 22)
		b.custom_minimum_size = Vector2(310 if hoch else 196, 84 if hoch else 62)
		b.pressed.connect(func(): erklaere(i, Callable()))
		gr.add_child(b)
	_breit(v, "Zurück", CREME, TINTE, func(): start_menue(), false)

func _process(dt: float) -> void:
	meldung_zeit -= dt
	aufgabe.size = aufgabe.get_combined_minimum_size()
	aufgabe.position = Vector2((spiel.size.x - aufgabe.size.x) / 2 - (0 if hoch else 40), 112 if hoch else 16)
	flaeche.queue_redraw()

func eingabe(e: InputEvent) -> void:
	if not spiel.visible or karte_welt >= 0: return
	var gross := flaeche.size
	if e is InputEventScreenTouch:
		var auf_knopf: bool = knopf_tat.visible and knopf_tat.get_global_rect().grow(12).has_point(e.position)
		if e.pressed and stick_id < 0 and not auf_knopf and e.position.y > gross.y * 0.3 and e.position.x < gross.x * (0.75 if hoch else 0.6):
			stick_id = e.index
			stick_von = e.position
			stick = Vector2.ZERO
			stick_da = true
		elif not e.pressed and e.index == stick_id:
			stick_id = -1
			stick = Vector2.ZERO
	elif e is InputEventScreenDrag and e.index == stick_id:
		var d: Vector2 = e.position - stick_von
		if d.length() > 96: stick_von = e.position - d.normalized() * 96
		stick = (e.position - stick_von) / 72.0
		stick = Vector2.ZERO if stick.length() < 0.18 else stick.limit_length(1.0)

func _symbol(k: int, m: Vector2, r: float, farbe: Color) -> void:
	match k:
		0: flaeche.draw_circle(m, r, farbe, true, -1, true)
		1: flaeche.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -r * 1.1), m + Vector2(r, r * 0.8), m + Vector2(-r, r * 0.8)]), farbe)
		2: flaeche.draw_rect(Rect2(m - Vector2.ONE * r * 0.85, Vector2.ONE * r * 1.7), farbe)
		3:
			flaeche.draw_line(m - Vector2.ONE * r * 0.75, m + Vector2.ONE * r * 0.75, farbe, r * 0.55, true)
			flaeche.draw_line(m + Vector2(-r, r) * 0.75, m + Vector2(r, -r) * 0.75, farbe, r * 0.55, true)

func _schild(m: Vector2, t: String, farbe := CREME, schrift := TINTE, gr := 22) -> void:
	if aufgabe.visible and aufgabe.get_rect().grow(18).has_point(m) or m.y < (110 if hoch else 0): return
	var b := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr).x
	var q := Rect2(m - Vector2(b / 2 + 12, gr * 0.75), Vector2(b + 24, gr * 1.5))
	q.position.x = clampf(q.position.x, 6, flaeche.size.x - q.size.x - 6)
	flaeche.draw_style_box(_stil(farbe, 14), q)
	flaeche.draw_string(font, q.position + Vector2(12, gr * 1.08), t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr, schrift)

func _bild(p: Vector3) -> Vector2: return g.kamera.unproject_position(p)

func _male() -> void:
	if not spiel.visible or g.sim == null or karte_welt >= 0: return
	var gross := flaeche.size
	var sim: Sim = g.sim
	if stick_id >= 0 or (not stick_da and DisplayServer.is_touchscreen_available()):
		var von := stick_von if stick_id >= 0 else Vector2(150, gross.y - 150)
		flaeche.draw_circle(von, 88, Color(0.1, 0.1, 0.2, 0.28), true, -1, true)
		flaeche.draw_arc(von, 88, 0, TAU, 56, Color(1, 1, 1, 0.6), 4, true)
		flaeche.draw_circle(von + stick * 54, 38, Color(1, 1, 1, 0.8), true, -1, true)
		if stick_id < 0: _schild(von + Vector2(0, -118), "Hier ziehen zum Laufen")
	# Namensschilder an den Dingen im ersten Level jeder Welt
	if sim.nr % 3 == 0 and g.stand.hilfe:
		var schon := {}
		for i in sim.objs.size():
			var o := sim.objs[i]
			for c in o.cells[g.ich]:
				if schon.has(o.k) or o.k == "crate": continue
				if g.pos[g.ich].distance_to(Vector2(c % sim.w + 0.5, c / sim.w + 0.5)) > 5.5: continue
				schon[o.k] = true
				_schild(_bild(g.ansicht.p3(c, 0.2)) + Vector2(0, 36), Worte.DING.get(o.k, ""), Color(CREME, 0.92), TINTE, 19)
		for z in [["=", "Spalt: nur Große"], ["n", "Tunnel: nur Kleine"]]:
			var c: int = sim.base[g.ich].find(z[0])
			if c >= 0: _schild(_bild(g.ansicht.p3(c, 0.4)), z[1], Color(CREME, 0.92), TINTE, 19)
		if not sim.goals.is_empty(): _schild(_bild(g.ansicht.p3(sim.goals[0], 0.2)), "Ziel", GOLD, TINTE, 22)
	# Freund ausserhalb des Bildes
	var er: int = 1 - g.ich
	var f := _bild(Vector3(g.pos[er].x, 0.6, g.pos[er].y))
	var rahmen := Rect2(40, 280 if hoch else 110, gross.x - 80, gross.y - (480 if hoch else 200))
	if not rahmen.grow(30).has_point(f):
		var k := f.clamp(rahmen.position, rahmen.end)
		flaeche.draw_circle(k, 32, CREME, true, -1, true)
		flaeche.draw_circle(k, 25, ROLLE[er], true, -1, true)
		var ri := (f - k).normalized()
		flaeche.draw_colored_polygon(PackedVector2Array([k + ri * 52, k + ri * 32 + ri.orthogonal() * 15, k + ri * 32 - ri.orthogonal() * 15]), CREME)
	if g.ich == 0 and sim.seq_slot >= 0 and sim.st[sim.seq_slot] < sim.seq.size():
		var n := sim.seq.size()
		var y0: float = aufgabe.get_rect().end.y + 14 if aufgabe.visible else 118.0
		var x0 := gross.x / 2 - n * 38.0
		flaeche.draw_style_box(_stil(CREME, 24), Rect2(x0 - 16, y0, n * 76 + 32, 88))
		for i in n:
			var m := Vector2(x0 + 38 + i * 76, y0 + 44)
			var fertig: bool = i < sim.st[sim.seq_slot]
			if i == sim.st[sim.seq_slot]: flaeche.draw_circle(m, 36, GOLD, true, -1, true)
			_symbol(sim.seq[i], m, 21, Color("c9c3d6") if fertig else Color(Ansicht.TFARBE[sim.seq[i]]))
	for r in 2:
		if g.blase[r] <= 0 or g.blase_art[r] < 0: continue
		var kopf := _bild(Vector3(g.pos[r].x, 1.7, g.pos[r].y))
		kopf.x = clampf(kopf.x, 60, gross.x - 60)
		kopf.y = maxf(kopf.y, 360 if hoch else 130)
		flaeche.draw_colored_polygon(PackedVector2Array([kopf + Vector2(-12, -16), kopf + Vector2(12, -16), kopf + Vector2(0, 8)]), CREME)
		flaeche.draw_circle(kopf + Vector2(0, -52), 44, CREME, true, -1, true)
		_symbol(g.blase_art[r], kopf + Vector2(0, -52), 25, Color(Ansicht.TFARBE[g.blase_art[r]]))
