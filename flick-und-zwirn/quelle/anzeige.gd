class_name Anzeige
extends CanvasLayer
# Menues, Knoepfe, Touch-Steuerung, Sprechblasen
var g: Node
var flaeche := Control.new()     # zeichnet Stick, Blasen, Zeichenfolge
var spiel := Control.new()
var menue := Control.new()
var knopf_tat: Button
var titel: Label
var meldung: Label
var meldung_box: PanelContainer
var meldung_zeit := 0.0
var banner: PanelContainer
var banner_text: Label
var banner_knopf: Button
var stick_id := -1
var stick_von := Vector2.ZERO
var stick := Vector2.ZERO
var stick_da := false
var font: Font
const TINTE := Color("33304a")
const CREME := Color("fff6e6")
const ROT := Color("ef6b57")
const PETROL := Color("2f8f94")

func _init(spielknoten: Node) -> void:
	g = spielknoten

func _ready() -> void:
	font = load("res://fredoka.woff2")
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 26
	for c in [spiel, flaeche, menue]:
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c.theme = th
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flaeche.draw.connect(_male)
	titel = _label("", 24, CREME)
	titel.position = Vector2(28, 18)
	titel.add_theme_constant_override("outline_size", 8)
	titel.add_theme_color_override("font_outline_color", TINTE)
	spiel.add_child(titel)
	var oben := HBoxContainer.new()
	oben.add_theme_constant_override("separation", 10)
	oben.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	oben.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	oben.offset_top = 14
	oben.offset_right = -20
	spiel.add_child(oben)
	for e in [["Tipp", func(): g.tipp()], ["Neustart", func(): g.neustart()], ["Menü", func(): g.zum_menue()]]:
		var b := knopf(e[0], CREME, TINTE, 20)
		b.custom_minimum_size = Vector2(88, 54)
		b.pressed.connect(e[1])
		oben.add_child(b)
	knopf_tat = knopf("", ROT, Color.WHITE, 24)
	knopf_tat.custom_minimum_size = Vector2(196, 104)
	knopf_tat.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	knopf_tat.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	knopf_tat.grow_vertical = Control.GROW_DIRECTION_BEGIN
	knopf_tat.offset_right = -28
	knopf_tat.offset_bottom = -28
	knopf_tat.button_down.connect(func(): g.tat())
	spiel.add_child(knopf_tat)
	meldung_box = _kasten(CREME, 20, 14)
	meldung_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	meldung_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	meldung_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	meldung_box.offset_bottom = -22
	meldung_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meldung = _label("", 22, TINTE)
	meldung.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meldung.custom_minimum_size.x = 560
	meldung.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meldung_box.add_child(meldung)
	spiel.add_child(meldung_box)
	banner = _kasten(CREME, 24, 20)
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 12)
	banner.add_child(bv)
	banner_text = _label("", 26, TINTE)
	banner_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bv.add_child(banner_text)
	banner_knopf = knopf("Mit KI weiterspielen", PETROL, Color.WHITE)
	banner_knopf.pressed.connect(func(): g.ki_uebernimmt())
	bv.add_child(banner_knopf)
	spiel.add_child(banner)
	banner.visible = false
	spiel.visible = false

func _label(t: String, gr: int, farbe: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", gr)
	l.add_theme_color_override("font_color", farbe)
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

func knopf(t: String, farbe: Color, schrift: Color, gr := 26) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", gr)
	for z in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: b.add_theme_color_override(z, schrift)
	b.add_theme_color_override("font_disabled_color", Color(schrift, 0.5))
	for z in [["normal", farbe], ["hover", farbe.lightened(0.08)], ["pressed", farbe.darkened(0.15)], ["disabled", Color(farbe, 0.45)]]:
		var s := _stil(z[1], 20, 12)
		s.border_color = farbe.darkened(0.25) if z[0] != "disabled" else Color.TRANSPARENT
		s.border_width_bottom = 5 if z[0] != "pressed" else 0
		b.add_theme_stylebox_override(z[0], s)
	b.pressed.connect(func(): g.ton("klick"))
	return b

func sag(t: String, dauer := 6.0) -> void:
	meldung.text = t
	meldung_zeit = dauer
	meldung_box.visible = t != ""
	# oben in der Mitte; unten nur, wenn oben die Zeichenfolge steht
	var unten: bool = g.sim != null and g.sim.seq_slot >= 0 and g.ich == 0
	meldung_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM if unten else Control.PRESET_CENTER_TOP)
	meldung_box.grow_vertical = Control.GROW_DIRECTION_BEGIN if unten else Control.GROW_DIRECTION_END
	meldung_box.offset_top = -22 if unten else 14
	meldung_box.offset_bottom = -22 if unten else 14

func leer() -> VBoxContainer:
	for k in menue.get_children(): k.queue_free()
	menue.visible = true
	spiel.visible = false
	var hell := ColorRect.new()
	hell.color = Color(0.1, 0.11, 0.2, 0.5)
	hell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menue.add_child(hell)
	var mitte := CenterContainer.new()
	mitte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menue.add_child(mitte)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	mitte.add_child(v)
	return v

func start_menue() -> void:
	var v := leer()
	var t := _label("Flick & Zwirn", 84, Color("ffd25e"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_constant_override("outline_size", 18)
	t.add_theme_color_override("font_outline_color", TINTE)
	v.add_child(t)
	var u := _label("Fünf Welten, zwei Figuren. Keiner schafft es allein.", 26, CREME)
	u.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(u)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	for i in 2:
		var b := knopf(["Ich bin Zwirn", "Ich bin Flick"][i], [PETROL, ROT][i] if g.ich == i else CREME, Color.WHITE if g.ich == i else TINTE, 24)
		b.custom_minimum_size = Vector2(230, 68)
		b.pressed.connect(func():
			g.ich = i
			g.sichere()
			start_menue())
		h.add_child(b)
	for e in [["Mit KI-Partner spielen", PETROL, func(): g.mit_ki()], ["Online: Raum öffnen", ROT, func(): g.raum_oeffnen()], ["Online: Raum betreten", ROT, func(): g.raum_betreten()]]:
		var b := knopf(e[0], e[1], Color.WHITE)
		b.custom_minimum_size = Vector2(474, 70)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(e[2])
		v.add_child(b)
	var a := knopf("Ton: an" if g.ton_an else "Ton: aus", CREME, TINTE, 20)
	a.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	a.pressed.connect(func():
		g.ton_um()
		a.text = "Ton: an" if g.ton_an else "Ton: aus")
	v.add_child(a)

func level_menue() -> void:
	var v := leer()
	var knoepfe := 0
	for k in g.stand.knopf: if g.stand.knopf[k]: knoepfe += 1
	var t := _label("Level wählen      Goldknöpfe %d/15" % knoepfe, 34, CREME)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var gr := GridContainer.new()
	gr.columns = 5
	gr.add_theme_constant_override("h_separation", 12)
	gr.add_theme_constant_override("v_separation", 12)
	v.add_child(gr)
	for welt in 5:
		var l := _label(Levels.WELTEN[welt].name, 22, Color("ffd25e"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gr.add_child(l)
	for z in 3:
		for welt in 5:
			var i := welt * 3 + z
			var offen: bool = i <= int(g.stand.weit)
			var b := knopf("%d\n%s" % [i + 1, Levels.ALLE[i].name if offen else "gesperrt"], Color(Ansicht.FARBEN[welt].wand2) if offen else Color("6d6a86"), Color.WHITE, 19)
			b.custom_minimum_size = Vector2(218, 104)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.disabled = not offen
			if g.stand.knopf.get(str(i), false):
				var p := _kasten(Color("ffcc33"), 14, 0)
				p.custom_minimum_size = Vector2(26, 26)
				p.position = Vector2(12, 10)
				p.mouse_filter = Control.MOUSE_FILTER_IGNORE
				b.add_child(p)
			b.pressed.connect(func(): g.waehle(i))
			gr.add_child(b)
	var zur := knopf("Zurück", CREME, TINTE)
	zur.custom_minimum_size = Vector2(200, 64)
	zur.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	zur.pressed.connect(func(): g.raus())
	v.add_child(zur)

func warte_menue() -> void:
	var v := leer()
	v.add_child(_label("Verbunden! Dein Freund wählt ein Level …", 34, CREME))
	var zur := knopf("Verlassen", CREME, TINTE)
	zur.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	zur.pressed.connect(func(): g.raus())
	v.add_child(zur)

func sieg(num: int, sek: float, stern: bool, darf: bool) -> void:
	var v := leer()
	spiel.visible = false
	var welt := num / 3
	var ende := num == Levels.ALLE.size() - 1
	var t := _label("Alle Welten geschafft!" if ende else ("Welt „%s“ geschafft!" % Levels.WELTEN[welt].name if num % 3 == 2 else "Geschafft!"), 60, Color("ffd25e"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var u := _label("Zeit %d:%02d      Goldknopf %s" % [int(sek) / 60, int(sek) % 60, "gefunden" if stern else "fehlt noch"], 28, CREME)
	u.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(u)
	if num % 3 == 2 and not ende:
		var n := _label("Weiter geht es im %s:\n%s" % [Levels.WELTEN[welt + 1].name, Levels.WELTEN[welt + 1].tip], 24, CREME)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(n)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	if not ende:
		var w := knopf("Nächstes Level", ROT, Color.WHITE)
		w.custom_minimum_size = Vector2(260, 76)
		w.pressed.connect(func(): g.weiter())
		h.add_child(w)
	var no := knopf("Nochmal", CREME, TINTE)
	no.custom_minimum_size = Vector2(170, 76)
	no.pressed.connect(func(): g.neustart())
	h.add_child(no)
	if darf:
		var m := knopf("Levelauswahl", CREME, TINTE)
		m.custom_minimum_size = Vector2(200, 76)
		m.pressed.connect(func(): g.zum_menue())
		h.add_child(m)

func im_spiel(num: int) -> void:
	menue.visible = false
	spiel.visible = true
	titel.text = "%d  %s" % [num + 1, Levels.ALLE[num].name]
	stick = Vector2.ZERO
	stick_id = -1

func _process(dt: float) -> void:
	meldung_zeit -= dt
	if meldung_zeit <= 0: meldung_box.visible = false
	flaeche.queue_redraw()

func eingabe(e: InputEvent) -> void:
	if not spiel.visible: return
	var gross := flaeche.size
	if e is InputEventScreenTouch:
		if e.pressed and stick_id < 0 and e.position.x < gross.x * 0.55 and e.position.y > 80:
			stick_id = e.index
			stick_von = e.position
			stick = Vector2.ZERO
			stick_da = true
		elif not e.pressed and e.index == stick_id:
			stick_id = -1
			stick = Vector2.ZERO
	elif e is InputEventScreenDrag and e.index == stick_id:
		var d: Vector2 = e.position - stick_von
		if d.length() > 90: stick_von = e.position - d.normalized() * 90
		stick = (e.position - stick_von) / 60.0
		stick = Vector2.ZERO if stick.length() < 0.2 else stick.limit_length(1.0)

func _symbol(k: int, m: Vector2, r: float, farbe: Color) -> void:
	match k:
		0: flaeche.draw_circle(m, r, farbe, true, -1, true)
		1: flaeche.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -r * 1.1), m + Vector2(r, r * 0.8), m + Vector2(-r, r * 0.8)]), farbe)
		2: flaeche.draw_rect(Rect2(m - Vector2.ONE * r * 0.85, Vector2.ONE * r * 1.7), farbe)
		3:
			flaeche.draw_line(m - Vector2.ONE * r * 0.75, m + Vector2.ONE * r * 0.75, farbe, r * 0.55, true)
			flaeche.draw_line(m + Vector2(-r, r) * 0.75, m + Vector2(r, -r) * 0.75, farbe, r * 0.55, true)

func _male() -> void:
	if not spiel.visible or g.sim == null: return
	var gross := flaeche.size
	if stick_id >= 0 or (not stick_da and DisplayServer.is_touchscreen_available() and g.zeit < 8):
		var von := stick_von if stick_id >= 0 else Vector2(150, gross.y - 140)
		flaeche.draw_circle(von, 74, Color(1, 1, 1, 0.16), true, -1, true)
		flaeche.draw_arc(von, 74, 0, TAU, 48, Color(1, 1, 1, 0.45), 3, true)
		flaeche.draw_circle(von + stick * 46, 32, Color(1, 1, 1, 0.65), true, -1, true)
	var sim: Sim = g.sim
	if g.ich == 0 and sim.seq_slot >= 0:
		var n := sim.seq.size()
		var x0 := gross.x / 2 - n * 34.0
		var kasten := _stil(CREME, 22)
		flaeche.draw_style_box(kasten, Rect2(x0 - 16, 74, n * 68 + 32, 76))
		for i in n:
			var m := Vector2(x0 + 34 + i * 68, 112)
			var fertig: bool = i < sim.st[sim.seq_slot]
			if i == sim.st[sim.seq_slot]: flaeche.draw_circle(m, 32, Color("ffd25e"), true, -1, true)
			_symbol(sim.seq[i], m, 18, Color("c9c3d6") if fertig else Color(Ansicht.TFARBE[sim.seq[i]]))
	for r in 2:
		if g.blase[r] <= 0 or g.blase_art[r] < 0: continue
		var kopf: Vector2 = g.kamera.unproject_position(Vector3(g.pos[r].x, 1.9, g.pos[r].y))
		flaeche.draw_colored_polygon(PackedVector2Array([kopf + Vector2(-10, -14), kopf + Vector2(10, -14), kopf + Vector2(0, 6)]), CREME)
		flaeche.draw_circle(kopf + Vector2(0, -44), 36, CREME, true, -1, true)
		_symbol(g.blase_art[r], kopf + Vector2(0, -44), 20, Color(Ansicht.TFARBE[g.blase_art[r]]))
