class_name Hud
extends Control
## Menüs, Anzeige und Touch-Steuerung (Querformat, mehrere Finger).

signal knopf(name_: String)

var spiel
var stick := Vector2.ZERO
var stick_finger := -1
var stick_mitte := Vector2.ZERO
var finger := {}
var knoepfe := {}
var schrift: Font
var meldungen: Array = []   # [text, Restzeit]

const TASTEN := ["PUMP", "SPRUNG", "GRAB"]
const KITE_TASTEN := ["SPRUNG", "LOOP", "GRAB"]
const REIHE := [3, 0, 1, 4, 2]   # Wellen nach Schwierigkeit
const GOLD := Color(1.0, 0.78, 0.2)
const PINK := Color(0.96, 0.36, 0.22)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_embolden = 1.0
	f.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.18, 1), Vector2.ZERO)
	schrift = f

func melde(t: String, dauer: float) -> void:
	meldungen.append([t, dauer])
	if meldungen.size() > 3:
		meldungen.pop_front()

func loslassen() -> void:
	stick_finger = -1
	stick = Vector2.ZERO
	finger.clear()

func tasten_ort(i: int) -> Array:
	var w := size.x
	var h := size.y
	return [[Vector2(w - 122, h - 126), 88.0], [Vector2(w - 303, h - 92), 66.0], [Vector2(w - 122, h - 310), 62.0]][i]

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
		if spiel.zustand not in ["fahrt", "kite"]:
			return
		for i in 3:
			var t := tasten_ort(i)
			if p.distance_to(t[0]) < t[1] + 20.0:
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
		var laenge := clampf((roh.length() - 0.1) / 0.9, 0.0, 1.0)
		stick = roh.normalized() * pow(laenge, 1.25)

func eingabe() -> Eingabe:
	var e := Eingabe.new()
	var k := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)))
	e.stick = k if k != Vector2.ZERO else stick
	e.c = 0 in finger.values() or Input.is_physical_key_pressed(KEY_Q) or Input.is_physical_key_pressed(KEY_SHIFT)
	e.a = 1 in finger.values() or Input.is_physical_key_pressed(KEY_SPACE)
	e.b = 2 in finger.values() or Input.is_physical_key_pressed(KEY_E)
	# beim Kiten ist die große Taste der Sprung, die mittlere der Loop
	if spiel.zustand == "kite":
		var pumpe := 0 in finger.values()
		var sprung := 1 in finger.values()
		e.a = pumpe or Input.is_physical_key_pressed(KEY_SPACE)
		e.c = sprung or Input.is_physical_key_pressed(KEY_Q) or Input.is_physical_key_pressed(KEY_SHIFT)
	return e

func _unhandled_key_input(ev: InputEvent) -> void:
	if ev.pressed and not ev.echo and ev.physical_keycode == KEY_ESCAPE:
		if spiel.zustand == "fahrt":
			knopf.emit("pause")
		elif spiel.zustand == "kite":
			knopf.emit("kite_pause")

func _process(dt: float) -> void:
	if spiel and spiel.zustand not in ["pause", "kite_pause"]:
		for m in meldungen:
			m[1] -= dt
		meldungen = meldungen.filter(func(m): return m[1] > 0.0)
	queue_redraw()

func text(t: String, mitte: Vector2, gr: int, farbe := Color.WHITE, breit := 0.0) -> void:
	var b := schrift.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr).x
	var grenze := breit if breit > 0.0 else size.x - 20.0
	if b > grenze:
		gr = int(gr * grenze / b)
		b = schrift.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr).x
	var p := mitte - Vector2(b / 2.0, -gr * 0.35)
	draw_string_outline(schrift, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr, maxi(4, gr / 6), Color(0.02, 0.04, 0.12, 0.65 * farbe.a))
	draw_string(schrift, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr, farbe)

func flaeche(r: Rect2, farbe: Color, radius := 14) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = farbe
	s.set_corner_radius_all(radius)
	draw_style_box(s, r)

func taste(n: String, t: String, r: Rect2, haupt := false, gr := 28) -> void:
	knoepfe[n] = r
	flaeche(r, Color(PINK, 0.96) if haupt else Color(0.04, 0.08, 0.2, 0.82))
	text(t, r.get_center(), gr, Color.WHITE, r.size.x - 16)

func medaille(m: Vector2, n: int, r: float) -> void:
	for i in 3:
		var farbe: Color = [Color(0.8, 0.5, 0.25), Color(0.82, 0.86, 0.92), GOLD][i]
		draw_circle(m + Vector2((i - 1) * r * 2.4, 0), r, farbe if i < n else Color(1, 1, 1, 0.15))

func _draw() -> void:
	knoepfe.clear()
	if spiel == null:
		return
	var w := size.x
	var h := size.y
	match spiel.zustand:
		"titel":
			text("RIESEN", Vector2(w / 2 - 14, h * 0.17), 116)
			text("WELLE", Vector2(w / 2 + 14, h * 0.17 + 106), 116, Color(0.35, 0.95, 0.9))
			taste("wahl", "WELLENREITEN", Rect2(w / 2 - 390, h * 0.67, 380, 88), true, 36)
			taste("kite_wahl", "KITESURFEN", Rect2(w / 2 + 10, h * 0.67, 380, 88), true, 36)
			taste("level_wahl", "HERAUSFORDERUNGEN", Rect2(w / 2 - 390, h * 0.67 + 102, 500, 66), false, 30)
			taste("hilfe", "SO GEHT'S", Rect2(w / 2 + 130, h * 0.67 + 102, 260, 66), false, 24)
			taste("ton", "Ton: " + ("An" if spiel.ton.an else "Aus"), Rect2(w - 180, 20, 160, 52), false, 20)
			taste("grafik", "Grafik: " + ("Hoch" if spiel.hoch else "Schnell"), Rect2(20, 20, 210, 52), false, 20)
		"hilfe":
			flaeche(Rect2(w * 0.07, 24, w * 0.86, h - 48), Color(0.02, 0.08, 0.14, 0.93), 22)
			var zeilen := [["SO GEHT'S", 42],
				["Stick links/rechts: lenken. Links geht die Welle hoch, rechts runter.", 25],
				["PUMP im Takt beim Runterfahren = Schwung · Stick unten: bremsen · oben: ducken", 25],
				["Nah an der brechenden Welle gibt es die meisten Punkte", 25],
				["TUBE: abbremsen und unter die Lippe fahren. Nicht zu weit nach unten!", 25],
				["Air: oben an der Kante SPRUNG drücken und loslassen. Stick = Drehen · GRAB", 25],
				["Stick in der Luft loslassen: er richtet sich selbst zur Landung aus", 25],
				["Unten hoch, oben umdrehen = Snap. Zurück zur Welle und wieder weg = Cutback", 25],
				["PC: WASD · Leertaste · E = Grab · Q = Pump · Esc = Pause", 19]]
			var y := 66.0
			for z in zeilen:
				text(z[0], Vector2(w / 2, y), z[1], GOLD if z[1] > 40 else Color.WHITE, w * 0.82)
				y += z[1] * 1.82
			taste("titel", "ALLES KLAR", Rect2(w / 2 - 130, h - 100, 260, 60), true)
		"wahl":
			flaeche(Rect2(0, 0, w, h), Color(0.02, 0.06, 0.1, 0.45), 0)
			text("WÄHLE DEINE WELLE", Vector2(w / 2, 48), 44, GOLD)
			taste("titel", "Zurück", Rect2(20, 20, 130, 52), false, 22)
			var bw := minf(300.0, (w - 70.0) / 5.0)
			var x0 := w / 2 - (bw * 5 + 40.0) / 2.0
			for platz in 5:
				var i: int = REIHE[platz]
				var d: Dictionary = Welle.DATEN[i]
				var r := Rect2(x0 + platz * (bw + 10), 110, bw, h - 140)
				flaeche(r, Color(0.03, 0.12, 0.2, 0.9), 18)
				var cx := r.get_center().x
				text(d.name, Vector2(cx, r.position.y + 48), 32, Color.WHITE, bw - 20)
				text("%d Meter" % int(d.h), Vector2(cx, r.position.y + 100), 28, Color(0.35, 0.95, 0.9))
				for k in 5:
					draw_rect(Rect2(cx - 72 + k * 30, r.position.y + 132, 24, 12), PINK if k < d.schwer else Color(1, 1, 1, 0.16))
				_umbruch(d.text, cx, r.position.y + 190, bw - 26, 21)
				medaille(Vector2(cx, r.position.y + 300), spiel.medaillen[i], 17)
				text("Rekord: %d" % spiel.bester[i], Vector2(cx, r.position.y + 352), 23, GOLD, bw - 20)
				text("Gold ab %d" % d.punkte[2], Vector2(cx, r.position.y + 388), 19, Color(0.75, 0.9, 1.0), bw - 20)
				var los := Rect2(r.position.x + 10, r.end.y - 86, bw - 20, 72)
				if spiel.offen(i):
					taste("welle:%d" % i, "SURFEN", los, true, 30)
				else:
					flaeche(los, Color(1, 1, 1, 0.09))
					_umbruch("Erst Sturmfront überstehen", cx, los.position.y + 26, bw - 30, 18)
		"kite_wahl":
			flaeche(Rect2(0, 0, w, h), Color(0.02, 0.06, 0.1, 0.45), 0)
			text("KITESURFEN · FREIE KARTE", Vector2(w / 2, 48), 44, GOLD, w - 420)
			taste("titel", "Zurück", Rect2(20, 20, 130, 52), false, 22)
			taste("kite_hilfe", "So geht's", Rect2(w - 180, 20, 160, 52), false, 22)
			var kb := minf(380.0, (w - 80.0) / 3.0)
			var kx := w / 2 - (kb * 3 + 40.0) / 2.0
			for i in 3:
				var d: Dictionary = FreiMeer.DATEN[i]
				var r := Rect2(kx + i * (kb + 20), 110, kb, h - 140)
				flaeche(r, Color(0.03, 0.12, 0.2, 0.9), 18)
				var cx := r.get_center().x
				text(d.name, Vector2(cx, r.position.y + 52), 36, Color.WHITE, kb - 20)
				text("%d Knoten Wind" % d.knoten, Vector2(cx, r.position.y + 112), 28, Color(0.35, 0.95, 0.9))
				_umbruch(d.text, cx, r.position.y + 180, kb - 36, 23)
				text("Rekord: %d" % spiel.kite_bester[i], Vector2(cx, r.position.y + 300), 26, GOLD, kb - 20)
				text("Höchster Sprung: %.1f m" % spiel.kite_hoch[i], Vector2(cx, r.position.y + 350), 22, Color(0.75, 0.9, 1.0), kb - 20)
				taste("kite:%d" % i, "LOS", Rect2(r.position.x + 14, r.end.y - 86, kb - 28, 72), true, 34)
		"kite_hilfe":
			flaeche(Rect2(w * 0.07, 24, w * 0.86, h - 48), Color(0.02, 0.08, 0.14, 0.93), 22)
			var zeilen2 := [["KITESURFEN", 42],
				["Handy wie ein Lenkrad neigen = Kite fliegen. Das Brett folgt dem Kite.", 25],
				["Kite tief an der Seite = viel Zug. Kite senkrecht oben = wenig Zug.", 25],
				["Sprung: SPRUNG halten, Kite schnell nach oben ziehen, loslassen", 25],
				["Stick links/rechts: höher oder tiefer am Wind · oben/unten: Bar weg/heran", 25],
				["In der Luft: Stick dreht · LOOP · GRAB. Weich landen: Kite oben halten", 25],
				["Böen bringen mehr Zug und höhere Sprünge", 25],
				["Ohne Neigen lenkt der Stick den Kite (Schalter unten)", 25],
				["PC: A/D = Kite · W/S = Bar · Leertaste = Sprung · Q = Loop · E = Grab", 19]]
			var y2 := 66.0
			for z in zeilen2:
				text(z[0], Vector2(w / 2, y2), z[1], GOLD if z[1] > 40 else Color.WHITE, w * 0.82)
				y2 += z[1] * 1.82
			taste("neigen", "Steuerung: " + ("Neigen" if spiel.neigen else "Stick"), Rect2(w / 2 - 330, h - 100, 320, 60), false, 24)
			taste("kite_wahl", "ALLES KLAR", Rect2(w / 2 + 10, h - 100, 320, 60), true)
		"level_wahl":
			flaeche(Rect2(0, 0, w, h), Color(0.02, 0.06, 0.1, 0.7), 0)
			var summe := 0
			for s_ in spiel.sterne:
				summe += s_
			text("20 HERAUSFORDERUNGEN", Vector2(w / 2, 46), 42, GOLD, w - 440)
			taste("titel", "Zurück", Rect2(20, 20, 130, 52), false, 22)
			text("%d / 60 Sterne" % summe, Vector2(w - 110, 46), 24, Color.WHITE, 190)
			var bw := (w - 40.0 - 4 * 10.0) / 5.0
			var bh := (h - 110.0 - 3 * 10.0) / 4.0
			for i in Level.LISTE.size():
				var r := Rect2(20 + (i % 5) * (bw + 10), 92 + (i / 5) * (bh + 10), bw, bh)
				var offen: bool = spiel.level_offen(i)
				flaeche(r, Color(0.05, 0.2, 0.32, 0.95) if offen else Color(1, 1, 1, 0.07), 14)
				if offen:
					knoepfe["level:%d" % i] = r
				var farbe := Color.WHITE if offen else Color(1, 1, 1, 0.35)
				text("%d" % (i + 1), Vector2(r.get_center().x, r.position.y + bh * 0.25), 36, GOLD if offen else farbe)
				text(Level.LISTE[i].name, Vector2(r.get_center().x, r.position.y + bh * 0.56), 23, farbe, bw - 14)
				_sterne(Vector2(r.get_center().x, r.position.y + bh * 0.82), spiel.sterne[i], 11.0)
		"level_ende":
			var nr: int = spiel.level
			var k2: Kite = spiel.kw.k
			flaeche(Rect2(w / 2 - 340, 30, 680, h - 60), Color(0.02, 0.08, 0.14, 0.93), 22)
			text("LEVEL %d GESCHAFFT!" % (nr + 1) if spiel.level_ok else "ZEIT ABGELAUFEN", Vector2(w / 2, 92), 50, GOLD if spiel.level_ok else PINK, 640)
			_sterne(Vector2(w / 2, 190), spiel.level_sterne, 36.0)
			var yz := 290.0
			for z in Level.LISTE[nr].ziele:
				var ok: bool = Level.wert(k2, z[0]) >= float(z[1])
				text(Level.zeile(k2, z), Vector2(w / 2, yz), 30, Color(0.4, 1.0, 0.6) if ok else Color.WHITE, 640)
				yz += 44.0
			var weiter: bool = spiel.level_ok and nr < Level.LISTE.size() - 1
			if weiter:
				taste("level:%d" % (nr + 1), "WEITER", Rect2(w / 2 - 320, h - 134, 220, 76), true, 32)
			taste("kite_neu", "NOCHMAL", Rect2(w / 2 - (90 if weiter else 300), h - 134, 200 if weiter else 290, 76), not weiter, 30)
			taste("level_wahl", "LEVELS", Rect2(w / 2 + (120 if weiter else 10), h - 134, 200 if weiter else 290, 76), false, 30)
		"kite", "kite_pause":
			_kite(w, h)
		"kite_ende":
			var k: Kite = spiel.kw.k
			flaeche(Rect2(w / 2 - 340, 30, 680, h - 60), Color(0.02, 0.08, 0.14, 0.92), 22)
			text("SESSION BEENDET", Vector2(w / 2, 100), 52, GOLD, 640)
			text("%d Punkte" % k.punkte, Vector2(w / 2, 220), 70)
			text("Höchster Sprung %.1f m  ·  längste Flugzeit %.1f s" % [k.st.max_hoehe, k.st.max_luft], Vector2(w / 2, 320), 28, Color.WHITE, 640)
			text("Sprünge %d  ·  Loops %d  ·  Ringe %d  ·  Perlen %d" % [k.st.spruenge, k.st.loops, k.st.ringe, k.st.perlen], Vector2(w / 2, 370), 28, Color.WHITE, 640)
			if spiel.neu_rekord:
				text("NEUER REKORD!", Vector2(w / 2, 440), 34, GOLD)
			taste("kite_neu", "NOCHMAL", Rect2(w / 2 - 300, h - 140, 290, 80), true, 34)
			taste("kite_wahl", "REVIERE", Rect2(w / 2 + 10, h - 140, 290, 80), false, 34)
		"ergebnis":
			var f: Surfer = spiel.f
			flaeche(Rect2(w / 2 - 340, 30, 680, h - 60), Color(0.02, 0.08, 0.14, 0.92), 22)
			text("SESSION GESCHAFFT!" if f.leben > 0 else "ABGESOFFEN", Vector2(w / 2, 90), 52, GOLD if f.leben > 0 else PINK, 640)
			text(f.grund_, Vector2(w / 2, 148), 26, Color.WHITE, 640)
			medaille(Vector2(w / 2, 226), f.medaille(), 32)
			text("%d Punkte" % f.punkte, Vector2(w / 2, 318), 60)
			text("Tube %.1f s (längste %.1f s)  ·  Snaps %d  ·  Airs %d  ·  Perlen %d" % [f.st.tube, f.st.max_tube, f.st.snaps, f.st.airs, f.st.muscheln], Vector2(w / 2, 390), 24, Color.WHITE, 640)
			if spiel.neu_rekord:
				text("NEUER REKORD!", Vector2(w / 2, 448), 34, GOLD)
			taste("nochmal", "NOCHMAL", Rect2(w / 2 - 300, h - 140, 290, 80), true, 34)
			taste("wahl", "WELLEN", Rect2(w / 2 + 10, h - 140, 290, 80), false, 34)
		"fahrt", "pause":
			_fahrt(w, h)

func _sterne(m: Vector2, n: int, r: float) -> void:
	for i in 3:
		var mitte := m + Vector2((i - 1) * r * 2.4, 0)
		var p := PackedVector2Array()
		for j in 10:
			var a := -PI / 2.0 + j * PI / 5.0
			p.append(mitte + Vector2(cos(a), sin(a)) * (r if j % 2 == 0 else r * 0.45))
		draw_colored_polygon(p, GOLD if i < n else Color(1, 1, 1, 0.18))

func _umbruch(t: String, cx: float, y: float, breit: float, gr: int) -> void:
	var zeile := ""
	for wort in t.split(" "):
		var probe := (zeile + " " + wort).strip_edges()
		if schrift.get_string_size(probe, HORIZONTAL_ALIGNMENT_LEFT, -1, gr).x > breit and zeile != "":
			text(zeile, Vector2(cx, y), gr, Color.WHITE, breit)
			y += gr * 1.35
			zeile = wort
		else:
			zeile = probe
	text(zeile, Vector2(cx, y), gr, Color.WHITE, breit)

func _fahrt(w: float, h: float) -> void:
	var f: Surfer = spiel.f
	var rx := f.x - f.w.xp
	text("%d" % f.punkte, Vector2(112, 36), 42, GOLD, 200)
	for i in Surfer.LEBEN:
		draw_circle(Vector2(34 + i * 34, 80), 12, PINK if i < f.leben else Color(1, 1, 1, 0.2))
	if f.kombo > 0:
		text("+%d  x%d" % [f.kombo, f.mult], Vector2(112, 124), 30, Color.WHITE, 200)
		if f.mult_t > 0.0:
			flaeche(Rect2(24, 146, maxf(8.0, 180.0 * minf(1.0, f.mult_t / 3.0)), 8), GOLD, 4)
	text("%.0f" % maxf(0.0, f.rest), Vector2(w / 2, 34), 48, PINK if f.rest < 10.0 else Color.WHITE)
	text("%d" % int(f.v * 3.6), Vector2(w - 180, 36), 40)
	text("km/h", Vector2(w - 180, 68), 18, Color(0.8, 0.9, 1.0))
	taste("pause", "II", Rect2(w - 76, 14, 60, 50), false, 22)
	# Abstand zur brechenden Welle: links Schaum, Mitte Tube, rechts flache Schulter
	var breit := 360.0
	var x0 := w / 2 - breit / 2
	flaeche(Rect2(x0, 68, breit, 12), Color(1, 1, 1, 0.22), 6)
	flaeche(Rect2(x0, 68, breit * 0.2, 12), Color(1.0, 0.35, 0.25, 0.85), 6)
	draw_rect(Rect2(x0 + breit * 0.2, 68, breit * 0.14, 12), Color(0.2, 0.95, 0.85, 0.9))
	var px := x0 + breit * clampf((rx + 14.0) / 50.0, 0.0, 1.0)
	draw_circle(Vector2(px, 74), 11, Color.WHITE)
	if f.w.sprint > 0.0:
		text("SEKTION – PUMPEN!", Vector2(w / 2, h * 0.24), 42, Color(1.0, 0.5, 0.3, 0.7 + 0.3 * sin(f.zeit * 14.0)))
	elif rx < -3.0 and not f.tube and f.sturz <= 0.0:
		text("RAUS DA!", Vector2(w / 2, h * 0.24), 46, Color(1.0, 0.35, 0.3, 0.7 + 0.3 * sin(f.zeit * 14.0)))
	if f.tube:
		text("IN DER TUBE  %.1f s" % f.tube_zeit, Vector2(w / 2, h * 0.3), 46, Color(0.4, 1.0, 0.92))
	var y := h * 0.38
	for m in meldungen:
		text(m[0], Vector2(w / 2, y), 38, Color(1.0, 0.88, 0.35, clampf(m[1] * 3.0, 0, 1)), w - 360)
		y += 46.0
	_bedienung()
	if spiel.zustand == "pause":
		_pause(w, h)

func _bedienung() -> void:
	var sm := stick_mitte if stick_finger >= 0 else Vector2(150, size.y - 160)
	draw_circle(sm, 96, Color(0.02, 0.1, 0.18, 0.3))
	draw_arc(sm, 96, 0, TAU, 48, Color(1, 1, 1, 0.55), 3.0, true)
	draw_circle(sm + Vector2(stick.x, -stick.y) * 70, 40, Color(1, 1, 1, 0.82))
	for i in 3:
		var t := tasten_ort(i)
		var an: bool = i in finger.values()
		var farbe := Color(PINK, 0.95 if an else 0.75) if i == 0 else Color(0.03, 0.14, 0.25, 0.92 if an else 0.68)
		draw_circle(t[0], t[1], farbe)
		draw_arc(t[0], t[1], 0, TAU, 48, Color(1, 1, 1, 0.85), 3.0, true)
		text((KITE_TASTEN if spiel.zustand.begins_with("kite") else TASTEN)[i], t[0], 30 if i == 0 else 22, Color.WHITE, t[1] * 1.7)

func _pause(w: float, h: float) -> void:
	knoepfe.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.04, 0.08, 0.65))
	text("PAUSE", Vector2(w / 2, h * 0.22), 66)
	taste("weiter", "WEITER", Rect2(w / 2 - 160, h * 0.36, 320, 80), true, 36)
	taste("nochmal", "NEU STARTEN", Rect2(w / 2 - 160, h * 0.36 + 98, 320, 64))
	taste("wahl", "WELLEN", Rect2(w / 2 - 160, h * 0.36 + 176, 320, 64))

func _kite(w: float, h: float) -> void:
	var k: Kite = spiel.kw.k
	text("%d" % k.punkte, Vector2(112, 36), 42, GOLD, 200)
	if k.mult > 1:
		text("x%d" % k.mult, Vector2(112, 82), 32)
		flaeche(Rect2(24, 108, maxf(8.0, 180.0 * k.mult_t / 7.0), 8), GOLD, 4)
	text("%d km/h" % int(k.v * 3.6), Vector2(112, 148), 28, Color(0.85, 0.95, 1.0), 200)
	# Windpfeil, relativ zur Blickrichtung
	var blick: Vector3 = -spiel.kamera.global_transform.basis.z
	var a := atan2(-blick.x, blick.z)
	var mitte := Vector2(w / 2, 52)
	draw_circle(mitte, 36, Color(0.02, 0.1, 0.18, 0.55))
	var r := Vector2(0, -1).rotated(a)
	var q := Vector2(-r.y, r.x)
	draw_colored_polygon(PackedVector2Array([mitte + r * 30, mitte - r * 16 + q * 14, mitte - r * 6, mitte - r * 16 - q * 14]), Color(0.35, 0.95, 0.9))
	text("%d Knoten" % int(k.knoten()), mitte + Vector2(0, 52), 18, GOLD if k.m.boe(k.x, k.z) > 1.15 else Color.WHITE)
	# Windfenster: wo steht der Kite, wie stark zieht er
	var fm := Vector2(w / 2, h - 34)
	draw_arc(fm, 92, PI, TAU, 40, Color(1, 1, 1, 0.45), 6.0, true)
	draw_line(fm + Vector2(0, -84), fm + Vector2(0, -100), Color(1, 1, 1, 0.7), 3.0)
	var kp := fm + Vector2(sin(k.kw), -cos(k.kw)) * 92.0
	draw_line(fm, kp, Color(1, 1, 1, 0.35), 2.0)
	draw_circle(kp, 15, PINK.lerp(GOLD, clampf(k.kraft - 0.6, 0.0, 1.0)))
	flaeche(Rect2(fm.x - 60, fm.y - 8, 120, 10), Color(1, 1, 1, 0.2), 5)
	flaeche(Rect2(fm.x - 60, fm.y - 8, maxf(10.0, 120.0 * clampf(k.kraft / 1.8, 0.0, 1.0)), 10), Color(0.35, 0.95, 0.9), 5)
	text("ZUG", fm + Vector2(0, -26), 17)
	if spiel.level >= 0:
		var rest: float = spiel.level_rest()
		text("%.0f" % rest, Vector2(w / 2 - 130, 44), 48, PINK if rest < 10.0 else Color.WHITE)
		var ziele: Array = Level.LISTE[spiel.level].ziele
		flaeche(Rect2(16, 176, 300, 16.0 + ziele.size() * 30.0), Color(0.02, 0.1, 0.18, 0.6), 10)
		for i in ziele.size():
			var ok: bool = Level.wert(k, ziele[i][0]) >= float(ziele[i][1])
			text(Level.zeile(k, ziele[i]), Vector2(166, 199 + i * 30), 20, Color(0.4, 1.0, 0.6) if ok else Color.WHITE, 284)
	# Karte
	var km := Vector2(w - 96, 170)
	var mass := 76.0 / Kite.GRENZE
	draw_circle(km, 80, Color(0.02, 0.1, 0.2, 0.6))
	for i in FreiMeer.INSELN:
		draw_circle(km + Vector2(i.x, i.y) * mass, maxf(3.0, i.z * mass), Color(0.95, 0.82, 0.5))
	for o in k.ringe:
		if o.weg <= 0.0:
			draw_arc(km + Vector2(o.x, o.z) * mass, 3.5, 0, TAU, 10, GOLD, 2.0)
	if spiel.level >= 0 and Level.LISTE[spiel.level].ziele[0][0] == "perlen":
		for o in k.perlen:
			if o.weg <= 0.0:
				draw_circle(km + Vector2(o.x, o.z) * mass, 2.0, PINK.lerp(GOLD, 0.6))
	var ich := km + Vector2(k.x, k.z) * mass
	var vor := Vector2(cos(k.psi), sin(k.psi))
	draw_colored_polygon(PackedVector2Array([ich + vor * 9, ich - vor * 6 + Vector2(-vor.y, vor.x) * 5, ich - vor * 6 - Vector2(-vor.y, vor.x) * 5]), PINK)
	taste("kite_pause", "II", Rect2(w - 76, 14, 60, 50), false, 22)
	if k.luft:
		text("%.1f m" % maxf(0.0, k.y - k.m.hoehe(k.x, k.z)), Vector2(w * 0.3, h * 0.22), 50, Color(0.4, 1.0, 0.92))
	elif k.am_wind and k.sturz <= 0.0:
		text("ZU HOCH AM WIND – abfallen!", Vector2(w / 2, h * 0.27), 38, Color(1.0, 0.5, 0.3))
	if k.laden > 0.0:
		flaeche(Rect2(w / 2 - 100, h * 0.34, 200, 14), Color(1, 1, 1, 0.22), 7)
		flaeche(Rect2(w / 2 - 100, h * 0.34, maxf(14.0, 200.0 * k.laden), 14), GOLD, 7)
	var y := h * 0.4
	for m in meldungen:
		text(m[0], Vector2(w / 2, y), 36, Color(1.0, 0.88, 0.35, clampf(m[1] * 3.0, 0, 1)), w - 360)
		y += 44.0
	_bedienung()
	if spiel.zustand == "kite_pause":
		knoepfe.clear()
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.04, 0.08, 0.65))
		text("PAUSE", Vector2(w / 2, h * 0.2), 66)
		taste("kite_weiter", "WEITER", Rect2(w / 2 - 170, h * 0.28, 340, 76), true, 36)
		taste("zentrieren", "NEIGUNG NEU ZENTRIEREN", Rect2(w / 2 - 170, h * 0.28 + 90, 340, 60), false, 24)
		taste("neigen", "Steuerung: " + ("Neigen" if spiel.neigen else "Stick"), Rect2(w / 2 - 170, h * 0.28 + 162, 340, 60), false, 24)
		taste("level_wahl" if spiel.level >= 0 else "kite_ende", "ZU DEN LEVELS" if spiel.level >= 0 else "SESSION BEENDEN", Rect2(w / 2 - 170, h * 0.28 + 234, 340, 60))
		taste("kite_neu", "NEU STARTEN", Rect2(w / 2 - 170, h * 0.28 + 306, 340, 60))
