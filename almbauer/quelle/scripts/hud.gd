class_name Hud
extends Control
## Anzeige, Menüs und Touch-Steuerung (Querformat, mehrere Finger).

signal knopf(name_: String)

const GOLD := Color(1.0, 0.8, 0.25)
const ROT := Color(0.83, 0.2, 0.14)
const HOLZ := Color(0.17, 0.1, 0.06)
const HELL := Color(0.98, 0.95, 0.86)
const GRUEN := Color(0.55, 0.92, 0.45)

var spiel
var stick := Vector2.ZERO
var stick_finger := -1
var stick_mitte := Vector2.ZERO
var finger := {}
var knoepfe := {}
var schrift: Font
var meldungen: Array = []
var gross_text := ""
var gross_t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_embolden = 0.9
	schrift = f

func melde(t: String) -> void:
	if not meldungen.is_empty() and meldungen[-1][0] == t:
		meldungen[-1][1] = 3.0
		return
	meldungen.append([t, 3.5])
	if meldungen.size() > 3:
		meldungen.pop_front()

func ansage(t: String) -> void:
	gross_text = t
	gross_t = 3.5

func loslassen() -> void:
	stick_finger = -1
	stick = Vector2.ZERO
	finger.clear()

## Tasten: 0 = Arbeit, 1 = Ruf, 2 = Hund
func tasten_ort(i: int) -> Array:
	var w := size.x
	var h := size.y
	return [[Vector2(w - 128, h - 128), 94.0], [Vector2(w - 310, h - 90), 62.0], [Vector2(w - 116, h - 312), 60.0]][i]

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var p: Vector2 = make_input_local(e).position
		if not e.pressed:
			if e.index == stick_finger:
				stick_finger = -1
				stick = Vector2.ZERO
			finger.erase(e.index)
			return
		for n in knoepfe:
			if knoepfe[n].has_point(p):
				knopf.emit(n)
				return
		if spiel.zustand != "spiel":
			return
		for i in 3:
			if i == 2 and not spiel.a.habe.has("hund"):
				continue
			var t := tasten_ort(i)
			if p.distance_to(t[0]) < t[1] + 18.0:
				finger[e.index] = i
				return
		if p.x < size.x * 0.55 and stick_finger < 0:
			stick_finger = e.index
			stick_mitte = p
	elif e is InputEventScreenDrag and e.index == stick_finger:
		var ort: Vector2 = make_input_local(e).position
		var d: Vector2 = (ort - stick_mitte) / 80.0
		if d.length() > 1.25:
			stick_mitte = ort - d.normalized() * 100.0
			d = d.normalized() * 1.25
		var roh := Vector2(d.x, -d.y).limit_length(1.0)
		var l := clampf((roh.length() - 0.1) / 0.9, 0.0, 1.0)
		stick = roh.normalized() * l

func eingabe() -> Eingabe:
	var e := Eingabe.new()
	var k := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)))
	e.lauf = k.normalized() if k != Vector2.ZERO else stick
	e.tun = 0 in finger.values() or Input.is_physical_key_pressed(KEY_SPACE)
	e.ruf = 1 in finger.values() or Input.is_physical_key_pressed(KEY_R)
	e.hund = 2 in finger.values() or Input.is_physical_key_pressed(KEY_H)
	return e

func _unhandled_key_input(ev: InputEvent) -> void:
	if ev.pressed and not ev.echo and ev.physical_keycode == KEY_ESCAPE:
		if spiel.zustand == "spiel":
			knopf.emit("pause")
		elif spiel.zustand in ["pause", "laden", "buch"]:
			knopf.emit("spiel")

func _process(dt: float) -> void:
	if spiel and spiel.zustand == "spiel":
		for m in meldungen:
			m[1] -= dt
		meldungen = meldungen.filter(func(m): return m[1] > 0.0)
		gross_t = maxf(0.0, gross_t - dt)
	queue_redraw()

# ---------- Zeichnen ----------

func text(t: String, mitte: Vector2, gr: int, farbe := Color.WHITE, breit := 0.0) -> void:
	var b := schrift.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr).x
	var grenze := breit if breit > 0.0 else size.x - 20.0
	if b > grenze:
		gr = int(gr * grenze / b)
		b = schrift.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr).x
	var p := mitte - Vector2(b / 2.0, -gr * 0.35)
	draw_string_outline(schrift, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr, maxi(4, gr / 6), Color(0.08, 0.04, 0.02, 0.75 * farbe.a))
	draw_string(schrift, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr, farbe)

func links(t: String, p: Vector2, gr: int, farbe := Color.WHITE, breit := 1000.0) -> void:
	var b := schrift.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr).x
	text(t, p + Vector2(minf(b, breit) / 2.0, 0), gr, farbe, breit)

func flaeche(r: Rect2, farbe: Color, radius := 14, rand_ := Color(0, 0, 0, 0)) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = farbe
	s.set_corner_radius_all(radius)
	if rand_.a > 0.0:
		s.border_color = rand_
		s.set_border_width_all(3)
	draw_style_box(s, r)

func taste(n: String, t: String, r: Rect2, haupt := false, gr := 30) -> void:
	knoepfe[n] = r
	flaeche(r, Color(ROT, 0.97) if haupt else Color(HOLZ, 0.92), 16, Color(HELL, 0.5))
	text(t, r.get_center(), gr, Color.WHITE, r.size.x - 16)

func _umbruch(t: String, cx: float, y: float, breit: float, gr: int, farbe := Color.WHITE) -> float:
	var zeile := ""
	for wort in t.split(" "):
		var probe := (zeile + " " + wort).strip_edges()
		if schrift.get_string_size(probe, HORIZONTAL_ALIGNMENT_LEFT, -1, gr).x > breit and zeile != "":
			text(zeile, Vector2(cx, y), gr, farbe, breit)
			y += gr * 1.3
			zeile = wort
		else:
			zeile = probe
	text(zeile, Vector2(cx, y), gr, farbe, breit)
	return y + gr * 1.3

func _tafel(titel: String) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.03, 0.02, 0.55))
	flaeche(Rect2(24, 14, size.x - 48, size.y - 28), Color(HOLZ, 0.96), 22, Color(GOLD, 0.6))
	text(titel, Vector2(size.x / 2, 56), 42, GOLD, size.x - 380)

func _draw() -> void:
	knoepfe.clear()
	if spiel == null:
		return
	var w := size.x
	var h := size.y
	var a: Alm = spiel.a
	match spiel.zustand:
		"titel":
			text("ALMBAUER", Vector2(w / 2, h * 0.17), 124, HELL)
			text("Dein Hof am Berg", Vector2(w / 2, h * 0.17 + 92), 36, GOLD)
			if spiel.hat_stand:
				taste("weiter_stand", "WEITERSPIELEN", Rect2(w / 2 - 210, h * 0.55, 420, 90), true, 38)
				flaeche(Rect2(w / 2 - 260, h * 0.55 - 46, 520, 40), Color(HOLZ, 0.82), 12)
				text("Jahr %d · %s · %d Gulden · %d Kühe" % [a.jahr(), a.ZEITEN[a.jahreszeit()], a.geld, a.kuehe.size()], Vector2(w / 2, h * 0.55 - 26), 24)
				taste("neu", "NEUES SPIEL", Rect2(w / 2 - 210, h * 0.55 + 104, 205, 62), false, 24)
				taste("hilfe", "SO GEHT'S", Rect2(w / 2 + 5, h * 0.55 + 104, 205, 62), false, 24)
			else:
				taste("neu", "SPIELEN", Rect2(w / 2 - 210, h * 0.58, 420, 90), true, 40)
				taste("hilfe", "SO GEHT'S", Rect2(w / 2 - 160, h * 0.58 + 104, 320, 62), false, 24)
			taste("ton", "Ton: " + ("An" if spiel.ton.an else "Aus"), Rect2(w - 184, 20, 164, 54), false, 22)
			taste("grafik", "Grafik: " + ("Hoch" if spiel.hoch else "Schnell"), Rect2(20, 20, 220, 54), false, 22)
		"neu_frage":
			_tafel("Neu anfangen?")
			text("Dein bisheriger Hof wird dabei überschrieben.", Vector2(w / 2, h * 0.38), 30)
			taste("neu_ja", "JA, NEUER HOF", Rect2(w / 2 - 320, h * 0.55, 310, 86), true)
			taste("titel", "NEIN, ZURÜCK", Rect2(w / 2 + 10, h * 0.55, 310, 86))
		"hilfe":
			_tafel("So geht's")
			var zeilen := [
				"Links wischen: laufen (nach oben = bergauf). Rechts die große Taste: das, was gerade geht.",
				"HEU: Wiese MÄHEN, in der Sonne trocknen lassen (WENDEN hilft), drüberlaufen, zum Stadel tragen.",
				"MILCH: Kühe mit weißem Tropfen MELKEN. Zur Sennerei bringen: 3 Liter = 1 Laib Käse.",
				"VERKAUF: Käse beim Hof in die Seilbahn VERLADEN, LOSSCHICKEN und unten am Markt VERKAUFEN.",
				"HERDE: RUF lockt Kühe. Auf der Alm geben sie mehr Milch. Am Stalltor gehen sie hinein.",
				"WETTER: Regen verdirbt das Heu, bei Gewitter gehören Kühe unter Dach. Nachts kommt der Wolf.",
				"JAHR: Im Herbst alle Kühe heimtreiben (Bonus). Im Winter fressen sie dein Heu.",
				"ZIEL: Erfülle alle Aufträge bis zur Meisteralm. Der goldene Pfeil zeigt den Weg.",
				"PC: WASD · Leertaste = Arbeit · R = Ruf · H = Hund · Esc = Pause"]
			var y := 118.0
			for z in zeilen:
				y = _umbruch(z, w / 2, y, w - 150, 23) + 8.0
			taste("zurueck", "ALLES KLAR", Rect2(w / 2 - 140, h - 92, 280, 62), true)
		"spiel":
			_anzeige(w, h, a)
		"pause":
			_tafel("Pause")
			taste("spiel", "WEITER", Rect2(w / 2 - 180, h * 0.22, 360, 82), true, 36)
			taste("buch", "HOFBUCH", Rect2(w / 2 - 180, h * 0.22 + 96, 360, 64))
			taste("hilfe", "SO GEHT'S", Rect2(w / 2 - 180, h * 0.22 + 172, 360, 64))
			taste("ton", "Ton: " + ("An" if spiel.ton.an else "Aus"), Rect2(w / 2 - 180, h * 0.22 + 248, 175, 64), false, 24)
			taste("grafik", "Grafik: " + ("Hoch" if spiel.hoch else "Schnell"), Rect2(w / 2 + 5, h * 0.22 + 248, 175, 64), false, 24)
			taste("titel", "HAUPTMENÜ", Rect2(w / 2 - 180, h * 0.22 + 324, 360, 64))
		"laden":
			_laden(w, h, a)
		"buch":
			_buch(w, h, a)
		"finale":
			_tafel("MEISTERALM!")
			text("Die Talgemeinde krönt deinen Hof zum besten am ganzen Berg.", Vector2(w / 2, h * 0.24), 30)
			var werte := [["Spielzeit", "%d Minuten" % int(a.zeit / 60.0)], ["Jahre", "%d" % a.jahr()], ["Käselaibe", "%d" % a.st.kaese],
				["Liter Milch", "%d" % a.st.gemolken], ["Eingenommen", "%d Gulden" % a.st.einnahmen], ["Kühe", "%d" % a.kuehe.size()], ["Almabtriebe", "%d" % a.st.abtriebe]]
			var y2 := h * 0.33
			for v in werte:
				links(v[0], Vector2(w / 2 - 220, y2), 28, HELL)
				text(v[1], Vector2(w / 2 + 150, y2), 28, GOLD, 240)
				y2 += 40.0
			taste("spiel", "WEITERBAUERN", Rect2(w / 2 - 320, h - 108, 310, 76), true)
			taste("titel", "HAUPTMENÜ", Rect2(w / 2 + 10, h - 108, 310, 76))

func _laden(w: float, h: float, a: Alm) -> void:
	_tafel("Händler")
	text("%d Gulden" % a.geld, Vector2(w - 150, 54), 32, GOLD, 220)
	taste("spiel", "ZURÜCK", Rect2(44, 28, 160, 56), false, 24)
	var spalten := 3
	var kb := (w - 80.0 - (spalten - 1) * 10.0) / spalten
	var kh := (h - 118.0 - 4 * 8.0) / 5.0
	for i in a.WAREN.size():
		var ware: Array = a.WAREN[i]
		var r := Rect2(40 + (i % spalten) * (kb + 10), 94 + (i / spalten) * (kh + 8), kb, kh)
		var grund: String = a.kann_kaufen(ware)
		var geht := grund == ""
		var hat := grund == "Gekauft"
		flaeche(r, Color(0.3, 0.2, 0.1, 0.96) if geht else Color(0.1, 0.07, 0.05, 0.96), 12, Color(GRUEN, 0.9) if geht else Color(1, 1, 1, 0.12))
		if geht:
			knoepfe["kauf:" + ware[0]] = r
		var name_: String = ware[1]
		if ware[0] == "kuh":
			name_ += " (%d/%d)" % [a.kuehe.size(), a.stall_platz()]
		links(name_, r.position + Vector2(12, 20), 24, HELL if geht or hat else Color(HELL, 0.6), kb - 140)
		text("✔" if hat else "%d G" % a.kosten(ware), Vector2(r.end.x - 62, r.position.y + 20), 24, GRUEN if hat else (GOLD if a.geld >= a.kosten(ware) else Color(1, 0.5, 0.4)), 110)
		var t: String = ware[3] if geht or hat or grund == "Zu teuer" else grund
		_umbruch(t, r.get_center().x, r.position.y + 48, kb - 24, 17, Color(1, 1, 1, 0.85 if geht or hat else 0.55))

func _buch(w: float, h: float, a: Alm) -> void:
	_tafel("Hofbuch")
	taste("spiel", "ZURÜCK", Rect2(44, 28, 160, 56), false, 24)
	var y := 120.0
	links("Aufträge %d / %d" % [a.auftrag, a.AUFTRAEGE.size()], Vector2(60, y), 28, GOLD)
	for i in range(maxi(0, a.auftrag - 3), mini(a.AUFTRAEGE.size(), a.auftrag + 6)):
		y += 40.0
		var q: Array = a.AUFTRAEGE[i]
		var fertig: bool = i < a.auftrag
		links(("✔ " if fertig else ("▶ " if i == a.auftrag else "· ")) + q[0], Vector2(60, y), 23, GRUEN if fertig else (HELL if i == a.auftrag else Color(HELL, 0.55)), w * 0.48)
	var x := w * 0.62
	var werte := [["Gulden", a.geld], ["Heu im Stadel", a.heu], ["Milch in der Sennerei", a.lager_milch], ["Käse im Keller", a.keller.size()],
		["Käse im Tal", a.depot.size()], ["Kühe / Stallplätze", "%d / %d" % [a.kuehe.size(), a.stall_platz()]], ["Käse gesamt", a.st.kaese], ["Eingenommen", a.st.einnahmen],
		["Preis je Laib", "%d G" % a.preis(0.0)], ["Wetter", a.WETTER[a.wetter]], ["Danach", a.WETTER[a.naechstes]], ["Jahr", "%d, %s" % [a.jahr(), a.ZEITEN[a.jahreszeit()]]]]
	var y2 := 120.0
	for v in werte:
		links(v[0], Vector2(x, y2), 22, Color(HELL, 0.8), w * 0.2)
		text(str(v[1]), Vector2(w - 110, y2), 22, GOLD, 150)
		y2 += 34.0

## Steht der Bauer hinter einem Haus, zeigt ein Marker, wo er ist
func _verdeckt(a: Alm) -> void:
	if a.bahn.mit:
		return
	var haeuser := [Land.HAUS, Land.STALL, Land.STADEL, Land.SENNEREI]
	if a.habe.has("huette"):
		haeuser.append(Land.ALMHUETTE + Vector2(0, -3.5))
	for p in haeuser:
		var vor: float = p.y - a.ort.y
		if vor > 1.5 and vor < 8.0 and absf(a.ort.x - p.x) < 3.6:
			var q: Vector2 = spiel.kamera.unproject_position(spiel.welt.ort3(a.ort, 1.0))
			draw_circle(q, 17, Color(ROT, 0.85))
			draw_arc(q, 17, 0, TAU, 32, HELL, 3.0, true)
			draw_circle(q, 5, HELL)
			return

func _anzeige(w: float, h: float, a: Alm) -> void:
	_verdeckt(a)
	# Vorräte
	flaeche(Rect2(14, 12, 300, 118), Color(HOLZ, 0.82), 14, Color(HELL, 0.3))
	links("%d Gulden" % a.geld, Vector2(30, 36), 32, GOLD, 270)
	links("Heu %d/%d  · Stadel %d" % [a.trage_heu, a.heu_platz(), a.heu], Vector2(30, 74), 21, HELL, 270)
	links("Milch %d/%d  · Käse %d" % [a.trage_milch, a.milch_platz(), a.keller.size()], Vector2(30, 106), 21, HELL, 270)
	# Zeit und Wetter
	flaeche(Rect2(w / 2 - 190, 12, 380, 66), Color(HOLZ, 0.82), 14, Color(HELL, 0.3))
	text("%s · Jahr %d" % [a.ZEITEN[a.jahreszeit()], a.jahr()], Vector2(w / 2, 32), 24, HELL, 360)
	text("%s, dann %s" % [a.WETTER[a.wetter], a.WETTER[a.naechstes]], Vector2(w / 2, 60), 19, Color(1.0, 0.6, 0.45) if a.naechstes == "gewitter" or a.wetter == "gewitter" else Color(0.8, 0.9, 1.0), 360)
	var uhr := Vector2(w / 2 + 218, 45)
	draw_circle(uhr, 24, Color(0.1, 0.12, 0.25) if a.nacht() else Color(0.45, 0.7, 0.95))
	draw_arc(uhr, 24, -PI / 2, -PI / 2 + TAU * a.tagzeit, 24, GOLD, 5.0, true)
	draw_circle(uhr, 9, Color(0.85, 0.9, 1.0) if a.nacht() else GOLD)
	# Auftrag
	if a.auftrag < a.AUFTRAEGE.size():
		var q: Array = a.AUFTRAEGE[a.auftrag]
		var stand: int = a.stand_wert(q[1])
		flaeche(Rect2(14, 140, 356, 128), Color(HOLZ, 0.8), 12, Color(GOLD, 0.45))
		links(q[0], Vector2(28, 163), 24, GOLD, 328)
		var anteil := clampf(float(stand) / float(q[2]), 0.0, 1.0)
		flaeche(Rect2(28, 183, 240, 11), Color(1, 1, 1, 0.2), 5)
		if anteil > 0.0:
			flaeche(Rect2(28, 183, maxf(11.0, 240.0 * anteil), 11), GRUEN, 5)
		links("%d/%d" % [mini(stand, q[2]), q[2]], Vector2(278, 189), 20, HELL, 84)
		var zeilen: Array = [""]
		for wort in str(q[4]).split(" "):
			var probe := (str(zeilen[-1]) + " " + wort).strip_edges()
			if schrift.get_string_size(probe, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x > 328.0 and zeilen[-1] != "":
				zeilen.append(wort)
			else:
				zeilen[-1] = probe
		for k in mini(zeilen.size(), 3):
			links(zeilen[k], Vector2(28, 213 + k * 22), 19, Color(1, 1, 1, 0.9), 328)
	_karte(Rect2(w - 176, 82, 156, 190), a)
	taste("pause", "II", Rect2(w - 74, 14, 58, 54), false, 24)
	taste("buch", "HOFBUCH", Rect2(w - 214, 14, 130, 54), false, 20)
	# Ansagen und Meldungen
	if gross_t > 0.0:
		text(gross_text, Vector2(w / 2, h * 0.24), 42, Color(GOLD, clampf(gross_t * 2.0, 0.0, 1.0)), w - 380)
	var ym := h * 0.32
	for m in meldungen:
		text(m[0], Vector2(w / 2, ym), 26, Color(1, 1, 1, clampf(m[1] * 2.0, 0.0, 1.0)), w - 520)
		ym += 34.0
	# Steuerung
	var sm := stick_mitte if stick_finger >= 0 else Vector2(150, h - 150)
	draw_circle(sm, 96, Color(0.1, 0.06, 0.03, 0.3))
	draw_arc(sm, 96, 0, TAU, 48, Color(HELL, 0.55), 3.0, true)
	draw_circle(sm + Vector2(stick.x, -stick.y) * 70, 40, Color(HELL, 0.85))
	var ang: Array = a.angebot()
	var t0 := tasten_ort(0)
	var geht: bool = ang[0] != ""
	draw_circle(t0[0], t0[1], Color(ROT, 0.95 if 0 in finger.values() else 0.82) if geht else Color(HOLZ, 0.4))
	draw_arc(t0[0], t0[1], 0, TAU, 48, Color(HELL, 0.9 if geht else 0.35), 4.0, true)
	if geht:
		text(ang[1], t0[0], 30, Color.WHITE, t0[1] * 1.75)
	if a.arbeit_art != "":
		draw_arc(t0[0], t0[1] + 10, -PI / 2, -PI / 2 + TAU * a.arbeit, 40, GOLD, 9.0, true)
	for i in [1, 2]:
		if i == 2 and not a.habe.has("hund"):
			continue
		var t := tasten_ort(i)
		draw_circle(t[0], t[1], Color(HOLZ, 0.95 if i in finger.values() else 0.78))
		draw_arc(t[0], t[1], 0, TAU, 40, Color(HELL, 0.85), 3.0, true)
		text(["", "RUF", "HUND"][i], t[0], 26, Color.WHITE, t[1] * 1.7)

func _karte(r: Rect2, a: Alm) -> void:
	flaeche(r, Color(0.14, 0.24, 0.1, 0.82), 12, Color(HELL, 0.35))
	var p := func(q: Vector2) -> Vector2:
		return r.position + Vector2((q.x - Land.MIN_X) / (Land.MAX_X - Land.MIN_X) * r.size.x, (q.y - Land.MIN_Z) / (Land.MAX_Z - Land.MIN_Z) * r.size.y)
	for f in Land.FELDER:
		draw_rect(Rect2(p.call(f.position), p.call(f.end) - p.call(f.position)), Color(0.85, 0.75, 0.25, 0.45))
	draw_rect(Rect2(p.call(Land.ALM.position), p.call(Land.ALM.end) - p.call(Land.ALM.position)), Color(0.5, 0.8, 0.3, 0.3))
	for o in [[Land.STALL, "S"], [Land.STADEL, "H"], [Land.SENNEREI, "K"], [Land.BAHN_HOF, "B"], [Land.MARKT, "M"], [Land.HAENDLER, "€"]]:
		var q: Vector2 = p.call(o[0])
		draw_circle(q, 8, HOLZ)
		text(o[1], q, 13, HELL)
	for k in a.kuehe:
		draw_circle(p.call(k.ort), 3.2, GOLD if k.folgt > 0.0 else Color.WHITE)
	if a.wolf.da:
		draw_circle(p.call(a.wolf.ort), 4.5, Color.RED)
	var ziel: Vector2 = a.auftrag_ziel()
	if ziel != Vector2.INF:
		draw_arc(p.call(ziel), 7, 0, TAU, 12, GOLD, 2.5)
	var ich: Vector2 = p.call(a.ort)
	var v := Vector2(sin(a.blick), -cos(a.blick))
	draw_colored_polygon(PackedVector2Array([ich + v * 8, ich - v * 5 + Vector2(-v.y, v.x) * 5, ich - v * 5 - Vector2(-v.y, v.x) * 5]), ROT)
