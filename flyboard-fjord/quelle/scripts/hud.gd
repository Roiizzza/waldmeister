class_name Hud
extends Control
## Anzeige, Menüs und Touch-Steuerung in einem, mehrere Finger gleichzeitig.

signal knopf(name_: String)

var spiel
var lenk := Vector2.ZERO
var hebel := 0.52
var stick_finger := -1
var stick_mitte := Vector2.ZERO
var hebel_finger := -1
var knoepfe := {}          # Name -> Rect2, bei jedem Zeichnen neu
var meldung := ""
var meldung_klein := ""
var meldung_t := 0.0
var schrift: Font

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_embolden = 0.9
	schrift = f

func zeige(gross: String, klein := "", dauer := 1.8) -> void:
	meldung = gross
	meldung_klein = klein
	meldung_t = dauer

func loslassen() -> void:
	stick_finger = -1
	hebel_finger = -1
	lenk = Vector2.ZERO

func hebel_rect() -> Rect2:
	return Rect2(size.x - 82, size.y - 440, 58, 330)

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var p: Vector2 = make_input_local(e).position
		if e.pressed:
			for n in knoepfe:
				if knoepfe[n].grow(8).has_point(p):
					knopf.emit(n)
					return
			if spiel.zustand != "fahrt" and spiel.zustand != "start":
				return
			if hebel_rect().grow(34).has_point(p) and hebel_finger < 0:
				hebel_finger = e.index
				_setze_hebel(p)
			elif p.x < size.x * 0.62 and p.y > size.y * 0.35 and stick_finger < 0:
				stick_finger = e.index
				stick_mitte = p
		else:
			if e.index == stick_finger:
				stick_finger = -1
				lenk = Vector2.ZERO
			if e.index == hebel_finger:
				hebel_finger = -1
	elif e is InputEventScreenDrag:
		var p: Vector2 = make_input_local(e).position
		if e.index == stick_finger:
			var d := (p - stick_mitte) / 85.0
			lenk = Vector2(clampf(d.x, -1, 1), clampf(-d.y, -1, 1))
		elif e.index == hebel_finger:
			_setze_hebel(p)

func _setze_hebel(p: Vector2) -> void:
	var r := hebel_rect()
	hebel = clampf((r.end.y - p.y) / r.size.y, 0.0, 1.0)

func _process(dt: float) -> void:
	meldung_t -= dt
	queue_redraw()

func text(t: String, mitte: Vector2, gr: int, farbe := Color.WHITE) -> void:
	var b := schrift.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr).x
	if b > size.x - 24:
		gr = int(gr * (size.x - 24) / b)
		b = size.x - 24
	var p := mitte - Vector2(b / 2, -gr * 0.35)
	draw_string_outline(schrift, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr, maxi(4, gr / 6), Color(0, 0.05, 0.1, 0.5 * farbe.a))
	draw_string(schrift, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr, farbe)

func flaeche(r: Rect2, farbe: Color, radius := 16) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = farbe
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	draw_style_box(s, r)

func taste(n: String, t: String, r: Rect2, haupt := false, gr := 30) -> void:
	knoepfe[n] = r
	flaeche(r, Color(1.0, 0.45, 0.1, 0.95) if haupt else Color(0.03, 0.09, 0.14, 0.62), int(min(22.0, r.size.y / 2)))
	text(t, r.get_center(), gr)

func _draw() -> void:
	knoepfe.clear()
	if spiel == null:
		return
	var z: String = spiel.zustand
	var w := size.x
	var h := size.y
	if z == "menue":
		text("FLYBOARD", Vector2(w / 2, h * 0.13), 82)
		text("FJORD", Vector2(w / 2, h * 0.13 + 74), 82, Color(1.0, 0.62, 0.25))
		taste("rennen", "RENNEN", Rect2(w / 2 - 170, h * 0.60, 340, 82), true, 38)
		taste("freestyle", "FREESTYLE", Rect2(w / 2 - 170, h * 0.60 + 100, 340, 70))
		taste("hilfe", "SO GEHT'S", Rect2(w / 2 - 170, h * 0.60 + 186, 340, 60), false, 24)
		taste("grafik", "Grafik: " + ("Hoch" if spiel.hoch else "Schnell"), Rect2(w / 2 - 170, h * 0.60 + 262, 164, 52), false, 20)
		taste("ton", "Ton: " + ("An" if spiel.ton.an else "Aus"), Rect2(w / 2 + 6, h * 0.60 + 262, 164, 52), false, 20)
		var best := ""
		if spiel.bestzeit > 0.0:
			best = "Bestzeit %.1f s" % spiel.bestzeit
		if spiel.bestpunkte > 0:
			best += ("   ·   " if best else "") + "Rekord %d P." % spiel.bestpunkte
		text(best, Vector2(w / 2, h * 0.60 - 34), 24)
		return
	if z == "hilfe":
		flaeche(Rect2(22, h * 0.1, w - 44, h * 0.76), Color(0.02, 0.07, 0.11, 0.86), 24)
		var zeilen := [["SO GEHT'S", 40], ["", 10],
			["Der Jetski pumpt Wasser in dein Board.", 21], ["Mehr Gas = mehr Schub = höher.", 21], ["", 14],
			["LINKS ziehen: neigen", 27], ["vor = schneller, seitlich = Kurve", 21], ["", 14],
			["RECHTS der Gashebel", 27], ["bleibt stehen, wo du ihn lässt", 21], ["", 14],
			["SALTO nur mit viel Höhe!", 25], ["SCHRAUBE dreht dich um die Achse", 21], ["DELFIN taucht ab und schießt hoch", 21], ["", 14],
			["Nie flach aufklatschen:", 25], ["aufrecht oder kopfüber eintauchen", 21], ["", 14],
			["Tore geben Schub und Punkte.", 21], ["", 14],
			["PC: W/S A/D · Pfeil hoch/runter Gas", 19], ["1 Salto · 2 Schraube · 3 Delfin", 19]]
		var y := h * 0.1 + 48
		for l in zeilen:
			text(l[0], Vector2(w / 2, y), l[1])
			y += l[1] * 1.35
		taste("zurueck", "ALLES KLAR", Rect2(w / 2 - 130, h * 0.86 - 82, 260, 64), true)
		return
	if z == "ende":
		flaeche(Rect2(30, h * 0.2, w - 60, h * 0.52), Color(0.02, 0.07, 0.11, 0.82), 26)
		var y := h * 0.2 + 66
		if spiel.modus == "rennen":
			text("PLATZ %d" % spiel.platz, Vector2(w / 2, y), 68, Color(1.0, 0.65, 0.25))
			text("%.1f Sekunden" % spiel.uhr, Vector2(w / 2, y + 78), 36)
			text("Tore %d / %d" % [spiel.tor_zahl, Strecke.TORE.size()], Vector2(w / 2, y + 128), 30)
		else:
			text("%d" % spiel.punkte, Vector2(w / 2, y), 76, Color(1.0, 0.65, 0.25))
			text("Punkte", Vector2(w / 2, y + 70), 30)
			text("Beste Serie ×%d" % spiel.beste_serie, Vector2(w / 2, y + 128), 30)
		for i in 3:
			_stern(Vector2(w / 2 + (i - 1) * 86, y + 210), 34, Color(1.0, 0.8, 0.2) if i < spiel.sterne else Color(1, 1, 1, 0.18))
		if spiel.neu_rekord:
			text("NEUER REKORD!", Vector2(w / 2, y + 278), 30, Color(0.5, 1.0, 0.7))
		taste("nochmal", "NOCHMAL", Rect2(w / 2 - 150, h * 0.72 + 22, 300, 76), true, 34)
		taste("menue", "MENÜ", Rect2(w / 2 - 150, h * 0.72 + 112, 300, 60))
		return

	var ph: Physik = spiel.physik
	# Kopfzeile: Platz, Torleiste, Tempo
	var oben := 46.0
	var links := "P%d" % spiel.platz if spiel.modus == "rennen" else "%d s" % ceili(maxf(0.0, 90.0 - spiel.uhr))
	text(links, Vector2(48, oben), 34)
	var n := Strecke.TORE.size()
	var x0 := 100.0
	var br := (w - 250.0) / n
	if spiel.modus == "rennen":
		for i in n:
			var c := Color(1, 1, 1, 0.28)
			if i < spiel.naechstes_tor:
				c = Color(1.0, 0.55, 0.15) if spiel.getroffen[i] else Color(0.9, 0.2, 0.2, 0.8)
			flaeche(Rect2(x0 + i * br, oben - 6, br - 4, 10), c, 5)
	else:
		text("%d" % spiel.punkte, Vector2(w / 2 - 20, oben), 40, Color(1.0, 0.75, 0.35))
	text("%d" % roundi(Vector2(ph.vel.x, ph.vel.z).length() * 3.6), Vector2(w - 98, oben), 34)
	text("km/h", Vector2(w - 40, oben + 4), 18)
	if spiel.modus == "rennen":
		text("%.1f s" % spiel.uhr, Vector2(w / 2, oben + 36), 22, Color(1, 1, 1, 0.85))
	if spiel.serie > 1:
		text("SERIE ×%d" % spiel.serie, Vector2(w / 2, oben + 68), 24, Color(0.55, 1.0, 0.8))
	if meldung_t > 0.0:
		var a := clampf(meldung_t * 3.0, 0.0, 1.0)
		text(meldung, Vector2(w / 2, h * 0.19), 58, Color(1, 1, 1, a))
		text(meldung_klein, Vector2(w / 2, h * 0.19 + 50), 26, Color(1.0, 0.85, 0.6, a))
	taste("pause", "II", Rect2(14, 80, 52, 48), false, 22)

	# Höhe und Schlauchzug
	text("Höhe %d m" % roundi(maxf(0.0, ph.pos.y)), Vector2(w - 78, 108), 22)
	if ph.spannung > 0.55:
		text("Schlauch gespannt!", Vector2(w / 2, h * 0.31), 24, Color(1.0, 0.5, 0.3, clampf((ph.spannung - 0.55) * 4.0, 0, 1)))

	# Gashebel
	var r := hebel_rect()
	flaeche(r, Color(0.02, 0.08, 0.13, 0.55), 29)
	var hy := r.end.y - r.size.y * hebel
	flaeche(Rect2(r.position.x + 7, hy, r.size.x - 14, maxf(10.0, r.end.y - hy - 7)), Color(1.0, 0.5, 0.12, 0.75), 20)
	var schwebe := 1.0 / (Physik.SCHUB_MAX * maxf(0.3, 1.0 - Physik.DRUCKVERLUST * maxf(0.0, ph.pos.y)))
	var sy := r.end.y - r.size.y * minf(1.0, schwebe)
	draw_line(Vector2(r.position.x - 9, sy), Vector2(r.position.x + 9, sy), Color.WHITE, 4.0)
	draw_circle(Vector2(r.get_center().x, hy), 33, Color(1, 1, 1, 0.92))
	text("GAS", Vector2(r.get_center().x, r.end.y + 24), 22)

	# Trickknöpfe
	var bx := r.position.x - 128.0
	taste("salto", "SALTO", Rect2(bx, h - 196, 108, 86), false, 21)
	taste("schraube", "SCHRAUBE", Rect2(bx, h - 292, 108, 86), false, 17)
	taste("delfin", "DELFIN", Rect2(bx, h - 388, 108, 86), false, 21)

	# Stick
	var sm := stick_mitte if stick_finger >= 0 else Vector2(120, h - 190)
	draw_circle(sm, 82, Color(0.02, 0.08, 0.13, 0.35))
	draw_arc(sm, 82, 0, TAU, 48, Color(1, 1, 1, 0.45), 3.0, true)
	draw_circle(sm + Vector2(lenk.x, -lenk.y) * 62, 34, Color(1, 1, 1, 0.8))

	# Pfeil zum nächsten Tor
	if spiel.modus == "rennen" and spiel.naechstes_tor < n:
		var ziel := Strecke.tor_ort(spiel.naechstes_tor)
		var dh: float = ziel.y - ph.pos.y - 0.9
		var hinweis := "▲ höher" if dh > 2.0 else ("▼ tiefer" if dh < -2.0 else "Höhe passt")
		text(hinweis, Vector2(w / 2, h - 60), 24, Color(0.6, 1.0, 0.75) if absf(dh) <= 2.0 else Color(1.0, 0.8, 0.45))

	if z == "start":
		text(str(ceili(spiel.countdown)), Vector2(w / 2, h * 0.36), 150, Color(1.0, 0.7, 0.3))
	if z == "pause":
		knoepfe.clear()
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0.03, 0.06, 0.6))
		text("PAUSE", Vector2(w / 2, h * 0.32), 66)
		taste("weiter", "WEITER", Rect2(w / 2 - 150, h * 0.45, 300, 76), true, 34)
		taste("nochmal", "NEUSTART", Rect2(w / 2 - 150, h * 0.45 + 94, 300, 62))
		taste("menue", "MENÜ", Rect2(w / 2 - 150, h * 0.45 + 170, 300, 62))

func _stern(m: Vector2, r: float, c: Color) -> void:
	var p := PackedVector2Array()
	for i in 10:
		var a := -PI / 2 + PI * i / 5
		p.append(m + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(p, c)
