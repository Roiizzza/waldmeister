class_name Hud
extends Control
## Menüs, Anzeige und Touch-Steuerung (Querformat, mehrere Finger).

signal knopf(name_: String)

var spiel
var stick := Vector2.ZERO
var stick_finger := -1
var stick_mitte := Vector2.ZERO
var finger := {}            # Finger -> Taste 0..2
var neu := [false, false, false]
var knoepfe := {}
var schrift: Font

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_embolden = 0.8
	schrift = f

func loslassen() -> void:
	stick_finger = -1
	stick = Vector2.ZERO
	finger.clear()
	neu = [false, false, false]

func tasten_ort(i: int) -> Array:
	var w := size.x
	var h := size.y
	return [[Vector2(w - 118, h - 122), 82.0], [Vector2(w - 290, h - 88), 62.0], [Vector2(w - 118, h - 300), 62.0]][i]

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
		if spiel.zustand != "einsatz":
			return
		var tasten: Array = spiel.einsatz.anzeige().tasten
		for i in 3:
			var t := tasten_ort(i)
			if tasten[i] != "" and p.distance_to(t[0]) < t[1] + 18.0:
				finger[e.index] = i
				neu[i] = true
				return
		if p.x < size.x * 0.5 and stick_finger < 0 and p.y > 130:
			stick_finger = e.index
			stick_mitte = p
	elif e is InputEventScreenDrag and e.index == stick_finger:
		var d := (make_input_local(e).position as Vector2 - stick_mitte) / 90.0
		stick = Vector2(d.x, -d.y).limit_length(1.0)

func eingabe() -> Eingabe:
	var e := Eingabe.new()
	e.stick = stick
	var k := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)))
	if k != Vector2.ZERO:
		e.stick = k
	e.a = 0 in finger.values() or Input.is_physical_key_pressed(KEY_SPACE)
	e.b = 1 in finger.values() or Input.is_physical_key_pressed(KEY_E)
	e.c = 2 in finger.values() or Input.is_physical_key_pressed(KEY_Q)
	e.a_neu = neu[0]
	e.b_neu = neu[1]
	e.c_neu = neu[2]
	neu = [false, false, false]
	return e

func _unhandled_key_input(ev: InputEvent) -> void:
	if ev.pressed and not ev.echo:
		var i := [KEY_SPACE, KEY_E, KEY_Q].find(ev.physical_keycode)
		if i >= 0:
			neu[i] = true
		if ev.physical_keycode == KEY_ESCAPE and spiel.zustand == "einsatz":
			knopf.emit("pause")

func _process(_dt: float) -> void:
	queue_redraw()

func text(t: String, mitte: Vector2, gr: int, farbe := Color.WHITE, breit := 0.0) -> void:
	var b := schrift.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr).x
	var max_ := breit if breit > 0.0 else size.x - 20.0
	if b > max_:
		gr = int(gr * max_ / b)
		b = schrift.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr).x
	var p := mitte - Vector2(b / 2.0, -gr * 0.35)
	draw_string_outline(schrift, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr, maxi(4, gr / 6), Color(0, 0.03, 0, 0.6 * farbe.a))
	draw_string(schrift, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, gr, farbe)

func flaeche(r: Rect2, farbe: Color, radius := 14) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = farbe
	s.set_corner_radius_all(radius)
	draw_style_box(s, r)

func taste(n: String, t: String, r: Rect2, haupt := false, gr := 28) -> void:
	knoepfe[n] = r
	flaeche(r, Color(0.93, 0.45, 0.05, 0.96) if haupt else Color(0.05, 0.11, 0.07, 0.8))
	text(t, r.get_center(), gr, Color.WHITE, r.size.x - 16)

func sterne(m: Vector2, n: int, r: float) -> void:
	for i in 3:
		var p := PackedVector2Array()
		for k in 10:
			var a := -PI / 2 + PI * k / 5
			p.append(m + Vector2((i - 1) * r * 2.3, 0) + Vector2(cos(a), sin(a)) * (r if k % 2 == 0 else r * 0.45))
		draw_colored_polygon(p, Color(1.0, 0.8, 0.15) if i < n else Color(1, 1, 1, 0.2))

const GOLD := Color(1.0, 0.72, 0.25)

func _draw() -> void:
	knoepfe.clear()
	if spiel == null:
		return
	var w := size.x
	var h := size.y
	var st: Stand = spiel.stand
	match spiel.zustand:
		"titel":
			text("STEILHANG", Vector2(w / 2, h * 0.2), 120)
			text("CREW", Vector2(w / 2, h * 0.2 + 100), 100, GOLD)
			taste("basis", "WEITER" if st.tag > 1 else "SAISON STARTEN", Rect2(w / 2 - 200, h * 0.62, 400, 82), true, 36)
			taste("hilfe", "SO GEHT'S", Rect2(w / 2 - 200, h * 0.62 + 96, 195, 58), false, 22)
			taste("neu", "NEUE SAISON", Rect2(w / 2 + 5, h * 0.62 + 96, 195, 58), false, 22)
			taste("ton", "Ton: " + ("An" if spiel.ton.an else "Aus"), Rect2(w - 180, 20, 160, 52), false, 20)
			taste("grafik", "Grafik: " + ("Hoch" if spiel.hoch else "Schnell"), Rect2(20, 20, 210, 52), false, 20)
		"hilfe":
			flaeche(Rect2(w * 0.08, 30, w * 0.84, h - 60), Color(0.03, 0.08, 0.05, 0.93), 22)
			var z := [["SO GEHT'S", 44], ["12 Tage, 3 Trupps: Wer am meisten Holz liefert, gewinnt die Saison.", 26], ["", 14],
				["Linke Daumenseite: Stick. Rechts: die großen Tasten.", 28], ["Unten steht immer, was als Nächstes zu tun ist.", 26], ["", 14],
				["Jeden Tag ein Einsatz, nie zweimal derselbe nacheinander.", 24],
				["Schäden machen die Maschine langsamer: in der Basis reparieren.", 24],
				["Geld in Ausbau stecken. Wetter beachten.", 24], ["", 14],
				["PC: WASD = Stick · Leertaste = A · E = B · Q = C · Esc = Pause", 20]]
			var y := 80.0
			for l in z:
				text(l[0], Vector2(w / 2, y), l[1], GOLD if l[1] > 40 else Color.WHITE, w * 0.8)
				y += l[1] * 1.55
			taste("titel", "ALLES KLAR", Rect2(w / 2 - 140, h - 112, 280, 62), true)
		"basis":
			_basis(w, h, st)
		"bericht":
			var b: Dictionary = spiel.bericht
			flaeche(Rect2(w / 2 - 340, 30, 680, h - 60), Color(0.03, 0.08, 0.05, 0.92), 22)
			text(b.grund, Vector2(w / 2, 82), 40, GOLD, 640)
			sterne(Vector2(w / 2, 155), b.sterne, 30)
			text("Geliefert: %.1f Festmeter" % b.holz, Vector2(w / 2, 232), 32)
			text("Lohn %d €   −   Betrieb %d €" % [b.lohn, b.kosten], Vector2(w / 2, 280), 26)
			text("Die anderen heute:", Vector2(w / 2, 340), 24, Color(0.75, 0.85, 0.75))
			for i in 3:
				text("%s: %.1f fm" % [Stand.TRUPPS[i][0], b.rivalen[i]], Vector2(w / 2, 378 + i * 36), 24)
			text("Du liegst auf Platz %d" % st.platz(), Vector2(w / 2, 515), 36, GOLD)
			taste("basis", "WEITER", Rect2(w / 2 - 150, h - 130, 300, 70), true, 32)
		"saisonende":
			flaeche(Rect2(w / 2 - 360, 40, 720, h - 80), Color(0.03, 0.08, 0.05, 0.93), 22)
			var p := st.platz()
			text("HOLZKÖNIGE!" if p == 1 else "SAISON VORBEI – PLATZ %d" % p, Vector2(w / 2, 110), 52, GOLD, 690)
			var liste := [["DEIN TRUPP", st.holz]]
			for i in 3:
				liste.append([Stand.TRUPPS[i][0], st.rivalen[i]])
			liste.sort_custom(func(a, b_): return a[1] > b_[1])
			for i in 4:
				text("%d.  %s   %.0f fm" % [i + 1, liste[i][0], liste[i][1]], Vector2(w / 2, 210 + i * 60), 32, GOLD if liste[i][0] == "DEIN TRUPP" else Color.WHITE)
			text("Kasse: %d €" % st.geld, Vector2(w / 2, 480), 28)
			taste("neu", "NEUE SAISON", Rect2(w / 2 - 160, h - 150, 320, 72), true, 32)
		"einsatz", "pause":
			_einsatz(w, h)

func _basis(w: float, h: float, st: Stand) -> void:
	flaeche(Rect2(0, 0, w, h), Color(0.02, 0.06, 0.03, 0.55), 0)
	text("TAG %d / %d" % [st.tag, Stand.TAGE], Vector2(140, 42), 38, GOLD)
	text("Kasse %d €  ·  %.0f fm  ·  Platz %d  ·  Wetter: %s" % [st.geld, st.holz, st.platz(), Stand.WETTER[st.wetter]], Vector2(w / 2 + 70, 42), 26, Color.WHITE, w - 450)
	taste("titel", "Zum Titel", Rect2(w - 150, 16, 130, 52), false, 22)
	var bw := (w - 80.0) / 3.0
	var bh := (h - 110.0) / 2.0
	for i in Stand.JOBS.size():
		var j: Dictionary = Stand.JOBS[i]
		var r := Rect2(20 + (i % 3) * (bw + 20), 84 + (i / 3) * (bh + 12), bw, bh)
		flaeche(r, Color(0.06, 0.14, 0.09, 0.9), 18)
		var cx := r.get_center().x
		text(j.name, Vector2(cx, r.position.y + 34), 34, GOLD, bw - 20)
		text(j.text, Vector2(cx, r.position.y + 74), 19, Color.WHITE, bw - 24)
		sterne(Vector2(cx, r.position.y + 110), int(st.sterne.get(j.id, 0)), 11)
		var sch := float(st.schaden.get(j.id, 0.0))
		var stufe := int(st.ausbau.get(j.id, 0))
		text("%s Stufe %d/3   Schaden %d %%" % [j.ausbau, stufe, int(sch * 100)], Vector2(cx, r.position.y + 142), 18, Color(1.0, 0.55, 0.4) if sch > 0.25 else Color(0.75, 0.9, 0.75), bw - 24)
		var hb := (bw - 40.0) / 2.0
		var y2 := r.end.y - 124
		if stufe < 3:
			taste("ausbau:" + j.id, "Ausbau %d €" % st.ausbaupreis(j.id), Rect2(r.position.x + 14, y2, hb, 48), false, 19)
		if sch > 0.0:
			taste("repair:" + j.id, "Reparatur %d €" % st.reparaturpreis(j.id), Rect2(r.position.x + 26 + hb, y2, hb, 48), false, 19)
		var los := Rect2(r.position.x + 14, r.end.y - 68, bw - 28, 56)
		if st.letzter == j.id:
			flaeche(los, Color(1, 1, 1, 0.08))
			text("Gestern gemacht – morgen wieder", los.get_center(), 19, Color(0.75, 0.8, 0.75), bw - 40)
		else:
			taste("job:" + j.id, "LOS GEHT'S", los, true, 28)

func _einsatz(w: float, h: float) -> void:
	var e: Einsatz = spiel.einsatz
	var a := e.anzeige()
	flaeche(Rect2(w / 2 - 290, 10, 580, 48), Color(0.03, 0.08, 0.05, 0.7))
	text(a.ziel, Vector2(w / 2, 34), 25, Color.WHITE, 560)
	flaeche(Rect2(16, 10, 108, 48), Color(0.03, 0.08, 0.05, 0.7))
	text("%d:%02d" % [int(e.rest) / 60, int(e.rest) % 60], Vector2(70, 34), 28, Color(1.0, 0.5, 0.35) if e.rest < 20 else Color.WHITE)
	taste("pause", "II", Rect2(w - 76, 10, 60, 48), false, 22)
	var y := 72.0
	for b in a.balken:
		flaeche(Rect2(16, y, 270, 34), Color(0.02, 0.05, 0.03, 0.72), 9)
		flaeche(Rect2(20, y + 4, maxf(8.0, 262.0 * clampf(b[1], 0.0, 1.0)), 26), b[2].darkened(0.15), 7)
		if b.size() > 3:
			var z: Vector2 = b[3]
			draw_rect(Rect2(20 + 262 * z.x, y + 2, 262 * (z.y - z.x), 30), Color(0.3, 1.0, 0.35, 0.95), false, 4.0)
		text(b[0], Vector2(151, y + 17), 20, Color.WHITE, 250)
		y += 42.0
	if e.meldung_t > 0.0:
		text(e.meldung, Vector2(w / 2, h * 0.2), 42, Color(1.0, 0.85, 0.35, clampf(e.meldung_t * 3.0, 0, 1)), w - 340)
	if e.hinweis != "":
		var bw := minf(w - 620.0, schrift.get_string_size(e.hinweis, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 30.0)
		bw = maxf(bw, 420.0)
		flaeche(Rect2(w / 2 - bw / 2 - 30, h - 50, bw, 40), Color(0.02, 0.05, 0.03, 0.72), 10)
		text(e.hinweis, Vector2(w / 2 - 30, h - 30), 22, Color.WHITE, bw - 20)
	var sm := stick_mitte if stick_finger >= 0 else Vector2(150, h - 160)
	draw_circle(sm, 96, Color(0.02, 0.06, 0.03, 0.35))
	draw_arc(sm, 96, 0, TAU, 48, Color(1, 1, 1, 0.5), 3.0, true)
	draw_circle(sm + Vector2(stick.x, -stick.y) * 70, 40, Color(1, 1, 1, 0.8))
	for i in 3:
		if a.tasten[i] == "":
			continue
		var t := tasten_ort(i)
		var an: bool = i in finger.values()
		draw_circle(t[0], t[1], Color(0.93, 0.45, 0.05, 0.95 if an else 0.8) if i == 0 else Color(0.05, 0.14, 0.09, 0.95 if an else 0.72))
		draw_arc(t[0], t[1], 0, TAU, 48, Color(1, 1, 1, 0.85), 3.0, true)
		text(a.tasten[i], t[0], 27 if i == 0 else 21, Color.WHITE, t[1] * 1.85)
	if spiel.zustand == "pause":
		knoepfe.clear()
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0.03, 0, 0.65))
		text("PAUSE", Vector2(w / 2, h * 0.24), 66)
		taste("weiter", "WEITER", Rect2(w / 2 - 160, h * 0.38, 320, 76), true, 34)
		taste("nochmal", "EINSATZ NEU", Rect2(w / 2 - 160, h * 0.38 + 94, 320, 62))
		taste("basis", "ABBRECHEN", Rect2(w / 2 - 160, h * 0.38 + 170, 320, 62))
