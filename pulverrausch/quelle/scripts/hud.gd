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

const TASTEN := ["SPRUNG", "GRAB", "BOOST"]
const GOLD := Color(1.0, 0.78, 0.2)
const PINK := Color(0.95, 0.2, 0.45)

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
		if spiel.zustand != "fahrt" and spiel.zustand != "start":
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
	e.a = 0 in finger.values() or Input.is_physical_key_pressed(KEY_SPACE)
	e.b = 1 in finger.values() or Input.is_physical_key_pressed(KEY_E)
	e.c = 2 in finger.values() or Input.is_physical_key_pressed(KEY_Q) or Input.is_physical_key_pressed(KEY_SHIFT)
	return e

func _unhandled_key_input(ev: InputEvent) -> void:
	if ev.pressed and not ev.echo and ev.physical_keycode == KEY_ESCAPE:
		if spiel.zustand == "fahrt":
			knopf.emit("pause")

func _process(dt: float) -> void:
	if spiel and spiel.zustand != "pause":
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
			text("PULVER", Vector2(w / 2 - 14, h * 0.19), 120)
			text("RAUSCH", Vector2(w / 2 + 14, h * 0.19 + 108), 120, GOLD)
			taste("wahl", "LOS GEHT'S", Rect2(w / 2 - 190, h * 0.67, 380, 88), true, 40)
			taste("hilfe", "SO GEHT'S", Rect2(w / 2 - 190, h * 0.67 + 104, 380, 56), false, 24)
			taste("ton", "Ton: " + ("An" if spiel.ton.an else "Aus"), Rect2(w - 180, 20, 160, 52), false, 20)
			taste("grafik", "Grafik: " + ("Hoch" if spiel.hoch else "Schnell"), Rect2(20, 20, 210, 52), false, 20)
			taste("landehilfe", "Landehilfe: " + ("An" if spiel.hilfe else "Aus (Punkte x1,3)"), Rect2(20, 84, 300, 52), false, 20)
		"hilfe":
			flaeche(Rect2(w * 0.07, 24, w * 0.86, h - 48), Color(0.03, 0.06, 0.16, 0.93), 22)
			var zeilen := [["SO GEHT'S", 42],
				["Stick links/rechts: Brett auf die Kante, Carven · unten: Bremsen · oben: Hocke", 25],
				["SPRUNG halten und loslassen. Genau an der Kante: PERFEKTER ABSPRUNG", 25],
				["In der Luft: Stick quer = Drehung · hoch/runter = Salto · GRAB mehrmals tippen", 25],
				["Stick loslassen = der Fahrer richtet sich selbst aus, wenn die Zeit reicht", 25],
				["Ring am Boden: grün gut, rot Sturz. Grab vor der Landung loslassen!", 25],
				["Auf Rails Balance halten · GRAB = Boardslide", 25],
				["Weite Kicker: auf dem Landehang aufkommen, nicht auf dem Tisch", 25],
				["Knapp an Hindernissen vorbei gibt Punkte und BOOST", 25],
				["PC: WASD · Leertaste · E = Grab · Q = Boost · Esc = Pause", 19]]
			var y := 68.0
			for z in zeilen:
				text(z[0], Vector2(w / 2, y), z[1], GOLD if z[1] > 40 else Color.WHITE, w * 0.82)
				y += z[1] * 1.85
			taste("titel", "ALLES KLAR", Rect2(w / 2 - 130, h - 100, 260, 60), true)
		"wahl":
			flaeche(Rect2(0, 0, w, h), Color(0.02, 0.04, 0.12, 0.5), 0)
			text("WÄHLE DEINE PISTE", Vector2(w / 2, 48), 44, GOLD)
			taste("titel", "Zurück", Rect2(20, 20, 130, 52), false, 22)
			var bw := (w - 100.0) / 4.0
			for i in 4:
				var d: Dictionary = Piste.DATEN[i]
				var r := Rect2(20 + i * (bw + 20), 110, bw, h - 140)
				flaeche(r, Color(0.05, 0.1, 0.24, 0.92), 18)
				var cx := r.get_center().x
				var teile: PackedStringArray = d.name.split(" ")
				text(teile[0], Vector2(cx, r.position.y + 44), 32, Color.WHITE, bw - 20)
				if teile.size() > 1:
					text(teile[1], Vector2(cx, r.position.y + 80), 32, Color.WHITE, bw - 20)
				for k in 5:
					draw_rect(Rect2(cx - 72 + k * 30, r.position.y + 112, 24, 12), PINK if k < d.schwer else Color(1, 1, 1, 0.16))
				_umbruch(d.text, cx, r.position.y + 164, bw - 28, 21)
				medaille(Vector2(cx, r.position.y + 270), spiel.medaillen[i], 17)
				text("Rekord: %d" % spiel.bester[i], Vector2(cx, r.position.y + 320), 23, GOLD, bw - 20)
				text("Gold ab %d" % d.punkte[2], Vector2(cx, r.position.y + 354), 19, Color(0.75, 0.82, 1.0), bw - 20)
				for k in 3:
					stern(Vector2(cx - 40 + k * 40, r.position.y + 398), 16, spiel.sterne[i] & (1 << k) != 0)
				var los := Rect2(r.position.x + 12, r.end.y - 84, bw - 24, 70)
				if spiel.offen(i):
					taste("piste:%d" % i, "FAHREN", los, true, 30)
				else:
					flaeche(los, Color(1, 1, 1, 0.09))
					_umbruch("Erst die Piste davor schaffen", cx, los.position.y + 24, bw - 40, 18)
		"start":
			var liste: Array = spiel.AUFTRAEGE[spiel.piste.d.id]
			flaeche(Rect2(w / 2 - 300, 24, 600, 250), Color(0.03, 0.06, 0.16, 0.86), 22)
			text(spiel.piste.d.name, Vector2(w / 2, 64), 40, GOLD, 570)
			for k in 3:
				var y := 128.0 + k * 50.0
				stern(Vector2(w / 2 - 250, y), 17, spiel.sterne[spiel.nr] & (1 << k) != 0)
				text(liste[k][0], Vector2(w / 2 + 16, y), 29, Color.WHITE, 470)
			var z := ceili(spiel.countdown)
			if z <= 3 and z > 0:
				text(str(z), Vector2(w / 2, h * 0.6), 150 + int(60.0 * fposmod(spiel.countdown, 1.0)), GOLD)
			text("SPRUNG bei der 0 drücken = Raketenstart", Vector2(w / 2, h - 36), 24, Color.WHITE, w - 700)
			_bedienung()
		"ergebnis":
			var f: Fahrer = spiel.f
			flaeche(Rect2(w / 2 - 390, 18, 780, h - 36), Color(0.03, 0.06, 0.16, 0.92), 22)
			text(("PLATZ %d" % f.platz) if f.erfolg else "NICHT GESCHAFFT", Vector2(w / 2, 68), 54, GOLD if f.erfolg else PINK, 740)
			text(f.grund_, Vector2(w / 2, 122), 25, Color.WHITE, 740)
			medaille(Vector2(w / 2, 182), f.medaille(), 28)
			text("%d Punkte" % f.punkte, Vector2(w / 2, 258), 56)
			var extra := "Platzbonus +%d  ·  " % spiel.PLATZ_BONUS[f.platz - 1] if f.erfolg else ""
			text(extra + "Münzen %d/%d  ·  %d s" % [f.gesammelt, f.p.muenzen.size(), int(f.zeit)], Vector2(w / 2, 310), 23, Color.WHITE, 740)
			var liste: Array = spiel.AUFTRAEGE[spiel.piste.d.id]
			for k in 3:
				var y := 366.0 + k * 46.0
				var da: bool = spiel.sterne[spiel.nr] & (1 << k) != 0
				stern(Vector2(w / 2 - 230, y), 16, da)
				text(liste[k][0], Vector2(w / 2 + 16, y), 26, Color.WHITE if da else Color(0.65, 0.72, 0.9), 440)
			if spiel.neu_rekord:
				text("NEUER REKORD!", Vector2(w / 2, 512), 34, GOLD)
			taste("nochmal", "NOCHMAL", Rect2(w / 2 - 300, h - 130, 290, 80), true, 34)
			taste("wahl", "PISTEN", Rect2(w / 2 + 10, h - 130, 290, 80), false, 34)
		"fahrt", "pause":
			_fahrt(w, h)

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
	var f: Fahrer = spiel.f
	# Fortschritt
	var breit := 420.0
	var x0 := w / 2 - breit / 2
	flaeche(Rect2(x0, 18, breit, 12), Color(1, 1, 1, 0.25), 6)
	flaeche(Rect2(x0, 18, maxf(12.0, breit * clampf(f.s / f.p.laenge, 0, 1)), 12), Color(1, 1, 1, 0.95), 6)
	if f.p.d.id == "lawine":
		flaeche(Rect2(x0 + breit * clampf(f.lawine / f.p.laenge, 0, 1) - 6, 12, 12, 24), PINK, 4)
		var abstand := f.s - f.lawine
		if abstand < 60.0:
			text("LAWINE %d m" % int(abstand), Vector2(w / 2, 74), 34, Color(1.0, 0.35, 0.3, 0.7 + 0.3 * sin(f.zeit * 12.0)))
	text("%d" % int(f.tempo() * 3.6), Vector2(x0 + breit + 56, 26), 40)
	text("km/h", Vector2(x0 + breit + 56, 58), 18, Color(0.8, 0.86, 1.0))
	text("%.0f" % maxf(0.0, f.rest), Vector2(x0 - 52, 26), 46, PINK if f.rest < 8.0 else Color.WHITE)
	text("Sek.", Vector2(x0 - 52, 58), 18, Color(0.8, 0.86, 1.0))
	text("%d" % f.punkte, Vector2(112, 36), 40, GOLD, 200)
	for i in Fahrer.LEBEN:
		draw_circle(Vector2(34 + i * 34, 80), 12, PINK if i < f.leben else Color(1, 1, 1, 0.2))
	if f.kombo > 0:
		text("+%d  x%d" % [f.kombo, f.mult], Vector2(112, 124), 30, Color.WHITE, 200)
	text("%d." % f.platz, Vector2(w - 170, 44), 52, GOLD if f.platz == 1 else Color.WHITE)
	text("von 4", Vector2(w - 170, 82), 18, Color(0.8, 0.86, 1.0))
	for r in spiel.rivalen:
		var rx: float = x0 + breit * clampf(r.f.s / f.p.laenge, 0, 1)
		draw_circle(Vector2(rx, 24), 7, spiel.GEGNER[spiel.rivalen.find(r)].jacke)
	if f.mult_t > 0.0 and f.kombo > 0:
		flaeche(Rect2(24, 146, maxf(8.0, 180.0 * f.mult_t / 3.0), 8), GOLD, 4)
	if f.luft and f.grab and spiel.restflug < 0.5:
		text("GRAB LOSLASSEN!", Vector2(w / 2, h * 0.68), 46, PINK)
	if f.switch_:
		text("SWITCH", Vector2(112, 176), 22, Color(0.5, 0.95, 1.0))
	taste("pause", "II", Rect2(w - 76, 14, 60, 50), false, 22)
	for c in f.p.spalten:
		var bis: float = c.s - f.s
		if not f.luft and bis > 0.0 and bis < f.tempo() * 1.8:
			text("SPALTE – SPRUNG!", Vector2(w / 2, h * 0.3), 50, Color(1.0, 0.35, 0.3, 0.75 + 0.25 * sin(f.zeit * 14.0)))
	var y := h * 0.32
	for m in meldungen:
		text(m[0], Vector2(w / 2, y), 40, Color(1.0, 0.86, 0.3, clampf(m[1] * 3.0, 0, 1)), w - 360)
		y += 48.0
	if f.luft:
		var t := f.trick_name()
		if t != "":
			text(t, Vector2(w / 2, h * 0.76), 32, Color.WHITE, w - 700)
	if not f.rail.is_empty():
		var bx := w / 2 - 170
		flaeche(Rect2(bx, h * 0.72, 340, 22), Color(0.02, 0.04, 0.12, 0.7), 8)
		draw_rect(Rect2(bx + 110, h * 0.72, 120, 22), Color(0.3, 0.95, 0.5, 0.45))
		flaeche(Rect2(w / 2 - 9 + f.balance * 160.0, h * 0.72 - 8, 18, 38), Color.WHITE, 6)
		text("BALANCE", Vector2(w / 2, h * 0.72 + 44), 22)
	_bedienung()
	if spiel.zustand == "pause":
		_pause(w, h)

func stern(m: Vector2, r: float, voll: bool) -> void:
	var pkt := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		pkt.append(m + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pkt, GOLD if voll else Color(1, 1, 1, 0.18))

func _bedienung() -> void:
	var w := size.x
	var h := size.y
	var f: Fahrer = spiel.f
	var sm := stick_mitte if stick_finger >= 0 else Vector2(150, h - 160)
	draw_circle(sm, 96, Color(0.04, 0.08, 0.2, 0.3))
	draw_arc(sm, 96, 0, TAU, 48, Color(1, 1, 1, 0.55), 3.0, true)
	draw_circle(sm + Vector2(stick.x, -stick.y) * 70, 40, Color(1, 1, 1, 0.82))
	for i in 3:
		var t := tasten_ort(i)
		var an: bool = i in finger.values()
		var farbe := Color(PINK, 0.95 if an else 0.75) if i == 0 else Color(0.04, 0.1, 0.25, 0.92 if an else 0.68)
		draw_circle(t[0], t[1], farbe)
		draw_arc(t[0], t[1], 0, TAU, 48, Color(1, 1, 1, 0.85), 3.0, true)
		if i == 0 and f.laden > 0.0:
			draw_arc(t[0], t[1] - 7.0, -PI / 2, -PI / 2 + TAU * f.laden, 48, GOLD, 9.0, true)
		if i == 2:
			draw_arc(t[0], t[1] - 7.0, -PI / 2, -PI / 2 + TAU * f.boost, 48, Color(0.2, 0.95, 0.85), 9.0, true)
		text(TASTEN[i], t[0], 28 if i == 0 else 22, Color.WHITE, t[1] * 1.7)


func _pause(w: float, h: float) -> void:
		knoepfe.clear()
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.02, 0.08, 0.65))
		text("PAUSE", Vector2(w / 2, h * 0.22), 66)
		taste("weiter", "WEITER", Rect2(w / 2 - 160, h * 0.36, 320, 80), true, 36)
		taste("nochmal", "NEU STARTEN", Rect2(w / 2 - 160, h * 0.36 + 98, 320, 64))
		taste("wahl", "PISTEN", Rect2(w / 2 - 160, h * 0.36 + 176, 320, 64))
