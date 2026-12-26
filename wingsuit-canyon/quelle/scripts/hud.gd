class_name Hud
extends CanvasLayer
## Anzeige, Menüs und Schub-Knopf. Alles wird selbst gezeichnet und passt sich an Kamera-Aussparungen an.

signal start_gewuenscht
signal schub_gewuenscht
signal pause_gewuenscht
signal ton_gewuenscht
signal einstellung_gewuenscht(nr: int)
signal rolle_gewuenscht
signal werkstatt_gewuenscht
signal start_bild_gewuenscht
signal landen_gewuenscht
signal kauf_gewuenscht(ware: String)
signal anzug_gewuenscht(nr: int)

const KNOCHEN := Color(0.98, 0.94, 0.86)
const GLUT := Color(1.0, 0.45, 0.16)
const GOLD := Color(1.0, 0.80, 0.30)
const NACHT := Color(0.12, 0.06, 0.045)

var spiel   # spiel.gd
var _fett: FontFile = preload("res://assets/schrift.ttf")
var _leicht: FontFile = preload("res://assets/schrift_leicht.ttf")
var _feld: Control
var _texte := []       # [Text, Farbe, Alter]
var _titel := ""; var _unter := ""; var _titel_zeit := 99.0
var _blitz := 0.0
var _seit := 0.0
var einstellungen := false
var blende := 0.0; var blende_aus := false
var _gekauft := ""; var _gekauft_zeit := 9.0

func _ready() -> void:
	_feld = Control.new(); _feld.set_anchors_preset(Control.PRESET_FULL_RECT); _feld.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feld); _feld.draw.connect(_zeichne)

func _process(dt: float) -> void:
	if blende_aus: blende = maxf(0.0, blende - dt * 3.0)
	_titel_zeit += dt; _gekauft_zeit += dt; _blitz = maxf(0.0, _blitz - dt * 2.5); _seit += dt
	for t in _texte: t[2] += dt
	_texte = _texte.filter(func(t): return t[2] < 1.2)
	_feld.queue_redraw()

func melde(text: String, farbe := KNOCHEN) -> void:
	_texte.append([text, farbe, 0.0])
	if _texte.size() > 3: _texte.pop_front()
func ansage(titel: String, unter: String) -> void: _titel = titel; _unter = unter; _titel_zeit = 0.0
func treffer() -> void: _blitz = 1.0
func neu() -> void: _seit = 0.0

func _rand() -> Vector2:  # oben, unten
	var g := _feld.size; var f := Vector2(DisplayServer.window_get_size())
	if not OS.has_feature("mobile") or f.y <= 0: return Vector2(24, 24)
	var s := DisplayServer.get_display_safe_area(); var k := g.y / f.y
	return Vector2(maxf(24.0, s.position.y * k + 10.0), maxf(24.0, (f.y - s.end.y) * k + 10.0))

# Mit Analogstick liegen Schub und Rolle übereinander auf der freien Seite
func _seite() -> float: return 1.0 if spiel.stick_da() and spiel.laden.stick_rechts else -1.0
func schub_mitte() -> Vector2: return Vector2(_feld.size.x * 0.5 - _seite() * (_feld.size.x * 0.5 - 78), _feld.size.y - 100 - _rand().y)
func rolle_mitte() -> Vector2:
	if spiel.stick_da(): return schub_mitte() - Vector2(0, 122)
	return Vector2(78, _feld.size.y - 100 - _rand().y)
func stick_radius() -> float: return [50.0, 64.0, 80.0][spiel.laden.stick_groesse]
func stick_mitte() -> Vector2:
	var a: float = stick_radius() + 30.0; var x := _feld.size.x - a if spiel.laden.stick_rechts else a
	return Vector2(x, _feld.size.y - _rand().y - maxf(100.0, a + 8.0))
func _zeichne_stick(alpha := 1.0) -> void:
	var c := stick_mitte(); var rr := stick_radius(); var an: bool = spiel._finger >= 0
	_feld.draw_circle(c, rr, Color(NACHT, 0.42 * alpha), true, -1, true); _feld.draw_arc(c, rr, 0, TAU, 60, Color(KNOCHEN, (0.85 if an else 0.55) * alpha), 3.5, true)
	for i in 4:
		var d := Vector2.UP.rotated(i * PI / 2); var q := d.orthogonal() * rr * 0.11
		_feld.draw_colored_polygon(PackedVector2Array([c + d * rr * 0.88, c + d * rr * 0.72 + q, c + d * rr * 0.72 - q]), Color(KNOCHEN, 0.6 * alpha))
	var k: Vector2 = c + spiel.knueppel * rr * 0.62
	_feld.draw_circle(k, rr * 0.46, Color(GLUT if an else KNOCHEN, 0.92 * alpha), true, -1, true); _feld.draw_arc(k, rr * 0.46, 0, TAU, 40, Color(NACHT, 0.35 * alpha), 2, true)

# ---------------------------------------------------------------- Einstellungen
func _zeile(i: int) -> Rect2: return Rect2(_feld.size.x * 0.5 - 235, _rand().x + 124 + i * 71, 470, 62)
func _fertig() -> Rect2: return Rect2(_feld.size.x * 0.5 - 150, _rand().x + 124 + 7 * 71 + 14, 300, 74)
func _zeichne_einstellungen() -> void:
	var l: Laden = spiel.laden; var stick: bool = not spiel.lenkung.an; var m := _feld.size.x * 0.5
	_feld.draw_rect(Rect2(Vector2.ZERO, _feld.size), Color(NACHT, 0.84)); _t("EINSTELLUNGEN", Vector2(m, _rand().x + 84), 60, KNOCHEN, true)
	var z := [["Steuerung", "Analogstick" if stick else "Handy neigen"], ["Empfindlichkeit", Lenkung.NAMEN[spiel.lenkung.stufe]], ["Stick-Seite", "rechts" if l.stick_rechts else "links"], ["Stick-Größe", ["klein", "mittel", "groß"][l.stick_groesse]], ["Stick nach oben", "Sturzflug" if l.stick_umgekehrt else "steigen"], ["Ton", "an" if l.ton else "aus"], ["Grafik", ["automatisch", "flüssig", "schön"][l.grafik]]]
	for i in z.size():
		var q := _zeile(i); var an := stick or not (i in [2, 3, 4]); var a := 1.0 if an else 0.38
		_kasten(q, Color(0.17, 0.09, 0.07, 0.95), Color(KNOCHEN, 0.22 * a), 2, 16); _t(z[i][0], q.position + Vector2(22, 42), 31, Color(KNOCHEN, a), false, false, false)
		var b := _fett.get_string_size(z[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 31).x; _t(z[i][1], q.position + Vector2(q.size.x - 22 - b, 42), 31, Color(GOLD, a), false, true, false)
	_taste(_fertig(), "FERTIG", true)
	if stick: _zeichne_stick()

func _pause_mitte() -> Vector2: return Vector2(_feld.size.x - 46, _rand().x + 26)
func _schalter(i: int) -> Rect2:   # Knöpfe für die Lenkung auf Start- und Pausenbild
	var y = _feld.size.y * 0.60 if spiel.zustand == spiel.PAUSE else _feld.size.y - _rand().y - 262.0
	return Rect2(_feld.size.x * 0.5 - 170, y + i * 74, 340, 60)

func _zeige_schalter(i: int, text: String) -> void:
	var q := _schalter(i); var st := StyleBoxFlat.new(); st.bg_color = Color(NACHT, 0.62); st.set_corner_radius_all(30); st.set_border_width_all(2); st.border_color = Color(KNOCHEN, 0.45)
	_feld.draw_style_box(st, q); _t(text, q.get_center() + Vector2(0, 10), 29, KNOCHEN, true, true, false)

func _hinweis() -> String:
	if spiel.lenkung.an and (spiel.lenkung.sensor or (spiel.mobil() and spiel.zustand == spiel.START)): return "Neigen lenkt. Nach vorn kippen: Sturzflug"
	return "Mit dem Stick fliegen" if spiel.mobil() or not spiel.lenkung.an else "Mit den Pfeiltasten fliegen"

func _ton_mitte() -> Vector2: return Vector2(_feld.size.x - 46, _rand().x + 26)

## Liefert true, wenn die Berührung einem Knopf galt.
func beruehrt(p: Vector2) -> bool:
	if einstellungen:
		if _fertig().has_point(p): einstellungen = false; return true
		for i in 7:
			if _zeile(i).has_point(p) and (not spiel.lenkung.an or not (i in [2, 3, 4])): einstellung_gewuenscht.emit(i)
		return not (spiel.stick_da() and p.distance_to(stick_mitte()) < stick_radius() * 2.0)   # Stick darf hier ausprobiert werden
	match spiel.zustand:
		spiel.FLUG:
			if p.distance_to(schub_mitte()) < 66: schub_gewuenscht.emit(); return true
			if p.distance_to(rolle_mitte()) < 60: rolle_gewuenscht.emit(); return true
			if p.distance_to(_pause_mitte()) < 40: pause_gewuenscht.emit(); return true
			return false
		spiel.PAUSE:
			if p.distance_to(_ton_mitte()) < 40: ton_gewuenscht.emit()
			elif _schalter(0).has_point(p): einstellungen = true
			elif _schalter(1).has_point(p): landen_gewuenscht.emit()
			else: pause_gewuenscht.emit()
		spiel.START:
			if p.distance_to(_ton_mitte()) < 40: ton_gewuenscht.emit()
			elif _schalter(0).has_point(p): einstellungen = true
			elif _werkstatt_knopf().has_point(p): werkstatt_gewuenscht.emit()
			else: start_gewuenscht.emit()
		spiel.ENDE:
			if _seit > 0.8:
				if _end_knopf(0).has_point(p): werkstatt_gewuenscht.emit()
				elif _end_knopf(1).has_point(p): start_gewuenscht.emit()
		spiel.WERKSTATT: _tippe_werkstatt(p)
	return true

func _werkstatt_knopf() -> Rect2:
	return Rect2(_feld.size.x * 0.5 - 170, _feld.size.y - _rand().y - 348.0, 340, 72)
func _end_knopf(i: int) -> Rect2:
	return Rect2(_feld.size.x * 0.5 - 200, _feld.size.y - _rand().y - 208.0 + i * 96, 400, 82)

func _taste(q: Rect2, text: String, stark: bool, marke := 0) -> void:
	var st := StyleBoxFlat.new(); st.bg_color = GLUT if stark else Color(NACHT, 0.72); st.set_corner_radius_all(int(q.size.y * 0.5))
	if not stark: st.set_border_width_all(2); st.border_color = Color(KNOCHEN, 0.6)
	_feld.draw_style_box(st, q); _t(text, q.get_center() + Vector2(0, 13), 38, NACHT if stark else KNOCHEN, true, true, false)
	if marke > 0:
		var c := q.position + Vector2(q.size.x - 34, q.size.y * 0.5); _feld.draw_circle(c, 19, NACHT if stark else GOLD, true, -1, true); _t(str(marke), c + Vector2(0, 9), 26, GOLD if stark else NACHT, true, true, false)

func _muenze(c: Vector2, gr: float) -> void:
	_feld.draw_circle(c, gr, Color(0.72, 0.42, 0.05), true, -1, true); _feld.draw_circle(c, gr * 0.84, GOLD, true, -1, true); _feld.draw_arc(c, gr * 0.52, 0, TAU, 24, Color(0.72, 0.42, 0.05), gr * 0.14, true)

## Betrag mit Münze, mittig um p oder ab p nach rechts
func _betrag(n: int, p: Vector2, gr: int, farbe := KNOCHEN, mitte := false) -> void:
	var b := _fett.get_string_size(zahl(n), HORIZONTAL_ALIGNMENT_LEFT, -1, gr).x; var m := gr * 0.36
	if mitte: p.x -= (b + m * 2.6) * 0.5
	_muenze(p + Vector2(m, -gr * 0.33), m); _t(zahl(n), p + Vector2(m * 2.6, 0), gr, farbe)

# ---------------------------------------------------------------- Werkstatt, entworfen für 540 x 1120 und auf den Bildschirm skaliert
const KARTE := Vector2(248, 146)
func _wt() -> Transform2D:
	var g := _feld.size; var r := _rand(); var k := minf(g.x / 540.0, (g.y - r.x - r.y + 24.0) / 1120.0)
	return Transform2D(0.0, Vector2(k, k), 0.0, Vector2((g.x - 540.0 * k) * 0.5, r.x - 14.0))
func _karte(i: int) -> Rect2: return Rect2(Vector2(17 + (i % 2) * 258, 92 + (i / 2) * 156), KARTE)
func _tippe_werkstatt(p0: Vector2) -> void:
	var p := _wt().affine_inverse() * p0; var namen := Laden.WAREN.keys()
	for i in namen.size():
		if _karte(i).has_point(p):
			if spiel.laden.kaufbar(namen[i]): _gekauft = namen[i]; _gekauft_zeit = 0.0
			kauf_gewuenscht.emit(namen[i]); return
	for i in Laden.ANZUEGE.size():
		if p.distance_to(Vector2(62 + i * 83, 768)) < 38:
			if spiel.laden.rekord >= Laden.ANZUEGE[i].ab: anzug_gewuenscht.emit(i)
			return
	if Rect2(17, 1022, 506, 88).has_point(p): start_gewuenscht.emit()
	elif p.distance_to(Vector2(42, 48)) < 44: start_bild_gewuenscht.emit()

func _symbol(k: String, c: Vector2, f: Color) -> void:
	match k:
		"kraft": _feld.draw_colored_polygon(PackedVector2Array([c + Vector2(4, -17), c + Vector2(-11, 3), c + Vector2(-1, 3), c + Vector2(-4, 17), c + Vector2(11, -4), c + Vector2(1, -4)]), f)
		"tempo": _feld.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -12), c + Vector2(19, 2), c + Vector2(6, 5), c + Vector2(4, 13), c + Vector2(-4, 13), c + Vector2(-6, 5), c + Vector2(-19, 2)]), f)
		"wendig":
			_feld.draw_arc(c, 13, PI * 1.05, PI * 1.95, 20, f, 4, true)
			for x in [-1.0, 1.0]: _feld.draw_colored_polygon(PackedVector2Array([c + Vector2(x * 19, -4), c + Vector2(x * 6, -4), c + Vector2(x * 13, 9)]), f)
		"schutz": _feld.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -17), c + Vector2(14, -11), c + Vector2(12, 5), c + Vector2(0, 17), c + Vector2(-12, 5), c + Vector2(-14, -11)]), f)
		"magnet":
			_feld.draw_arc(c + Vector2(0, 2), 12, 0, PI, 20, f, 8, true)
			for x in [-12.0, 12.0]: _feld.draw_line(c + Vector2(x, 2), c + Vector2(x, -7), f, 8); _feld.draw_line(c + Vector2(x, -9), c + Vector2(x, -15), GLUT, 8)
		"schub": _feld.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -18), c + Vector2(9, -4), c + Vector2(12, 6), c + Vector2(6, 16), c + Vector2(-6, 16), c + Vector2(-12, 6), c + Vector2(-7, -3), c + Vector2(-3, 2)]), f)
		"wert": _muenze(c, 16)
		"start":
			for i in 3: var y := -12.0 + i * 11.0; _feld.draw_polyline(PackedVector2Array([c + Vector2(-13, y + 8), c + Vector2(0, y), c + Vector2(13, y + 8)]), f, 5, true)

func _kasten(q: Rect2, farbe: Color, rand: Color, dicke := 2, rund := 16) -> void:
	var st := StyleBoxFlat.new(); st.bg_color = farbe; st.set_corner_radius_all(rund); st.set_border_width_all(dicke); st.border_color = rand; _feld.draw_style_box(st, q)

func _zeichne_werkstatt() -> void:
	var g := _feld.size; var l: Laden = spiel.laden
	_feld.draw_rect(Rect2(Vector2.ZERO, g), Color(NACHT, 0.80)); var w := _wt(); _feld.draw_set_transform_matrix(w)
	_feld.draw_polyline(PackedVector2Array([Vector2(48, 32), Vector2(30, 48), Vector2(48, 64)]), KNOCHEN, 5, true)
	_t("WERKSTATT", Vector2(76, 65), 52); var gb := _fett.get_string_size(zahl(l.geld), HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	_betrag(l.geld, Vector2(523 - gb - 41, 63), 44, GOLD)
	var i := 0
	for k in Laden.WAREN:
		var q := _karte(i); i += 1; var an := l.kaufbar(k); var voll := l.voll(k); var neu: bool = k == _gekauft and _gekauft_zeit < 0.5
		_kasten(q, Color(0.30, 0.13, 0.07, 0.95) if an else Color(0.17, 0.09, 0.07, 0.95), GOLD if neu else GLUT if an else Color(KNOCHEN, 0.16), 4 if neu else 2)
		_symbol(k, q.position + Vector2(32, 32), KNOCHEN if an or voll else Color(KNOCHEN, 0.6)); _t(Laden.WAREN[k].name, q.position + Vector2(60, 42), 30, KNOCHEN, false, true, false)
		if voll: _t(l.text(k), q.position + Vector2(16, 80), 28, GOLD, false, true, false)
		else:
			var b := _t(l.text(k), q.position + Vector2(16, 80), 26, Color(KNOCHEN, 0.75), false, false, false); var x := q.position + Vector2(16 + b + 10, 71)
			_feld.draw_polyline(PackedVector2Array([x + Vector2(0, -6), x + Vector2(7, 0), x + Vector2(0, 6)]), GOLD, 3, true); _t(l.text(k, 1), q.position + Vector2(16 + b + 28, 80), 28, GOLD, false, true, false)
		# Stufenbalken
		var mx: int = Laden.WAREN[k].max; var br := q.size.x - 32; _feld.draw_rect(Rect2(q.position + Vector2(16, 92), Vector2(br, 6)), Color(KNOCHEN, 0.16)); _feld.draw_rect(Rect2(q.position + Vector2(16, 92), Vector2(br * l.stufen[k] / mx, 6)), GOLD if voll else GLUT)
		if voll: _t("Voll ausgebaut", q.position + Vector2(16, 130), 26, Color(KNOCHEN, 0.7), false, false, false)
		else: _betrag(l.preis(k), q.position + Vector2(16, 132), 30, KNOCHEN if an else Color(KNOCHEN, 0.5)); var sx := "Stufe %d" % l.stufen[k]; _t(sx, q.position + Vector2(q.size.x - 16 - _leicht.get_string_size(sx, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x, 130), 23, Color(KNOCHEN, 0.6), false, false, false)
	# Anzüge
	for j in Laden.ANZUEGE.size():
		var c := Vector2(62 + j * 83, 768); var frei: bool = l.rekord >= Laden.ANZUEGE[j].ab
		if l.anzug == j: _feld.draw_circle(c, 33, GOLD, true, -1, true)
		_feld.draw_circle(c, 28, Laden.ANZUEGE[j].farbe if frei else Color(0.22, 0.15, 0.13), true, -1, true)
		if frei: _symbol("tempo", c, Color(1, 1, 1, 0.9))
		else: _t("%s km" % String.num(Laden.ANZUEGE[j].ab / 1000.0, 1).replace(".", ","), c + Vector2(0, 8), 22, Color(KNOCHEN, 0.7), true, false, false)
	# Aufträge
	_t("AUFTRÄGE", Vector2(20, 846), 26, GOLD, false, true, false); var hz := "in einem Flug"; _t(hz, Vector2(520 - _leicht.get_string_size(hz, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x, 845), 23, Color(KNOCHEN, 0.6), false, false, false)
	for j in l.auftraege.size():
		var y := 858.0 + j * 50.0; _kasten(Rect2(17, y, 506, 44), Color(0.17, 0.09, 0.07, 0.95), Color(KNOCHEN, 0.12), 1, 10); _t(l.auftragstext(l.auftraege[j]), Vector2(32, y + 31), 27, KNOCHEN, false, false, false)
		var lb := _fett.get_string_size(zahl(l.auftraege[j].lohn), HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x; _betrag(l.auftraege[j].lohn, Vector2(508 - lb - 25, y + 31), 27, GOLD)
	_taste(Rect2(17, 1022, 506, 84), "ABSPRINGEN", true); _feld.draw_set_transform_matrix(Transform2D.IDENTITY)

func _t(text: String, p: Vector2, gr: int, farbe := KNOCHEN, mitte := false, fett := true, schatten := true) -> float:
	var f := _fett if fett else _leicht
	var b := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, gr).x
	if mitte: p.x -= b * 0.5
	if schatten: _feld.draw_string_outline(f, p + Vector2(0, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, gr, 7, Color(NACHT, 0.32 * farbe.a))
	_feld.draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, gr, farbe)
	return b

static func zahl(n: int) -> String:
	var s := str(n); var o := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0: o += "."
		o += s[i]
	return o

func _schirme(p: Vector2, n: int) -> void:   # Leben als kleine Fallschirme
	for i in int(spiel.laden.wirkung("schutz")):
		var c := p + Vector2(i * 40, 0); var f := KNOCHEN if i < n else Color(NACHT, 0.45)
		var k := PackedVector2Array()
		for j in 13: var w := PI + PI * j / 12.0; k.append(c + Vector2(cos(w) * 15, sin(w) * 12))
		_feld.draw_colored_polygon(k, GLUT if i < n else f)
		for x in [-15.0, -5.0, 5.0, 15.0]: _feld.draw_line(c + Vector2(x, 0), c + Vector2(0, 14), f, 1.6, true)

func _tempolinien(g: Vector2) -> void:
	var st = clampf((spiel.tempo - 50.0) / 30.0, 0.0, 1.0)
	if st <= 0: return
	var m := Vector2(g.x * 0.5, g.y * 0.52)
	for i in 34:
		var w := i * 2.39996; var t := fposmod(_seit * (1.6 + (i % 5) * 0.25) + i * 0.37, 1.0); var d := Vector2(cos(w), sin(w)); var l := g.y * (0.33 + 0.42 * t)
		_feld.draw_line(m + d * l, m + d * (l + 34 + 60 * t), Color(1, 0.97, 0.9, 0.55 * st * t), 2.5, true)

func _knopf_ton(c: Vector2) -> void:
	_feld.draw_circle(c, 26, Color(NACHT, 0.38), true, -1, true)
	_feld.draw_colored_polygon(PackedVector2Array([c + Vector2(-11, -4), c + Vector2(-5, -4), c + Vector2(2, -10), c + Vector2(2, 10), c + Vector2(-5, 4), c + Vector2(-11, 4)]), KNOCHEN)
	if spiel.ton_an:
		for r in [7.0, 12.0]: _feld.draw_arc(c + Vector2(2, 0), r, -0.8, 0.8, 14, KNOCHEN, 2.5, true)
	else:
		_feld.draw_line(c + Vector2(6, -5), c + Vector2(14, 5), KNOCHEN, 2.5, true); _feld.draw_line(c + Vector2(14, -5), c + Vector2(6, 5), KNOCHEN, 2.5, true)

func _verlauf(y0: float, y1: float, a0: float, a1: float) -> void:
	var b := _feld.size.x
	_feld.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(b, y0), Vector2(b, y1), Vector2(0, y1)]), PackedColorArray([Color(NACHT, a0), Color(NACHT, a0), Color(NACHT, a1), Color(NACHT, a1)]))

func _zeichne() -> void:
	var g := _feld.size; var r := _rand(); var m := g.x * 0.5
	if _blitz > 0: _feld.draw_rect(Rect2(Vector2.ZERO, g), Color(0.75, 0.08, 0.03, _blitz * 0.35))
	match spiel.zustand:
		spiel.START:
			_verlauf(0, g.y * 0.42, 0.55, 0.0); _verlauf(g.y * 0.74, g.y, 0.0, 0.7)
			var y := maxf(r.x + 110, g.y * 0.15)
			_t("WINGSUIT", Vector2(m, y), 118, KNOCHEN, true); _t("CANYON", Vector2(m, y + 108), 134, GLUT, true)
			var a := 0.72 + 0.28 * sin(_seit * 3.2)
			_taste(_werkstatt_knopf(), "WERKSTATT", spiel.laden.anzahl_kaufbar() > 0, spiel.laden.anzahl_kaufbar()); _betrag(spiel.laden.geld, Vector2(24, r.x + 40), 38, GOLD)
			_t("Tippen zum Abspringen", Vector2(m, g.y - r.y - 118), 40, Color(KNOCHEN, a), true)
			_t(_hinweis(), Vector2(m, g.y - r.y - 76), 26, KNOCHEN, true, false)
			_zeige_schalter(0, "Einstellungen")
			if spiel.rekord > 0: _t("Bestweite " + zahl(spiel.rekord) + " m", Vector2(m, g.y - r.y - 24), 26, GOLD, true)
			_knopf_ton(_ton_mitte())
		spiel.FLUG, spiel.PAUSE:
			_verlauf(0, r.x + 130, 0.36, 0.0)
			var b = _t(zahl(int(spiel.strecke)), Vector2(24, r.x + 50), 62)
			_t("m", Vector2(30 + b, r.x + 50), 32, KNOCHEN, false, false)
			_betrag(int(spiel.fang * spiel.laden.wirkung("wert")), Vector2(25, r.x + 84), 32, GOLD)
			_schirme(Vector2(41, r.x + 112), spiel.leben)
			_tempolinien(g)
			if spiel.topf > 0 and spiel.zustand == spiel.FLUG:   # Nahflug-Topf
				var f = clampf(1.0 - spiel.naehe / spiel.NAH, 0.0, 1.0); var fa := KNOCHEN.lerp(GOLD, minf(1.0, f * 2.0)).lerp(GLUT, clampf(f * 2.0 - 1.0, 0.0, 1.0))
				_t("+" + zahl(int(spiel.topf)), Vector2(m, r.x + 152), 58, fa, true)
				_t("NAHFLUG ×%d" % spiel.kombo, Vector2(m, r.x + 186), 30, KNOCHEN, true)
				if spiel.weg_zeit > 0: _feld.draw_line(Vector2(m - 70, r.x + 200), Vector2(m - 70 + 140 * (1.0 - spiel.weg_zeit / 1.3), r.x + 200), KNOCHEN, 4.0)
				else: _t("%s m" % String.num(maxf(spiel.naehe, 0.0), 1).replace(".", ","), Vector2(m, r.x + 216), 28, fa, true)
				for k in 2:   # Glut am Bildrand
					var x0 := 0.0 if k == 0 else g.x; var x1 := 60.0 if k == 0 else g.x - 60.0; var c0 := Color(GLUT, 0.38 * f); var c1 := Color(GLUT, 0.0)
					_feld.draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, g.y), Vector2(x0, g.y)]), PackedColorArray([c0, c1, c1, c0]))
			if spiel.zustand == spiel.FLUG:
				var c := _pause_mitte(); _feld.draw_circle(c, 26, Color(NACHT, 0.38), true, -1, true)
				for x in [-7.0, 7.0]: _feld.draw_line(c + Vector2(x, -9), c + Vector2(x, 9), KNOCHEN, 5.0)
				# Schub-Knopf mit Ladering
				c = schub_mitte(); var voll: bool = spiel.ladung >= 1.0; var puls := 1.0 + (0.05 * sin(_seit * 7.0) if voll else 0.0)
				_feld.draw_circle(c, 50 * puls, Color(GLUT, 0.9) if voll or spiel.schub_zeit > 0 else Color(NACHT, 0.45), true, -1, true)
				_feld.draw_arc(c, 52 * puls, 0, TAU, 60, Color(KNOCHEN, 0.28), 6, true)
				_feld.draw_arc(c, 52 * puls, -PI / 2, -PI / 2 + TAU * clampf(spiel.ladung, 0.0, 1.0), 60, KNOCHEN, 6, true)
				_t("SCHUB", c + Vector2(0, 11), 30, NACHT if voll else Color(KNOCHEN, 0.8), true, true, false)
				# Kraftbalken
				var platz: float = stick_radius() * 2.0 + 48.0 if spiel.stick_da() else 146.0; var kb := minf(g.x - platz - 150.0, 300.0); var kmi := m + _seite() * -(platz - 146.0) * 0.5; var kx := kmi - kb * 0.5; var ky := g.y - r.y - 96.0; var anteil: float = clampf(spiel.kraft / spiel.kraft_max, 0.0, 1.0); var knapp: bool = spiel.kraft < 5.0
				var kf := GLUT.lerp(Color(0.95, 0.1, 0.05), 0.5 + 0.5 * sin(_seit * 12.0)) if knapp else GOLD
				_kasten(Rect2(kx - 5, ky - 5, kb + 10, 26), Color(NACHT, 0.6), Color(KNOCHEN, 0.5), 2, 13)
				if anteil > 0.03: _kasten(Rect2(kx, ky, maxf(kb * anteil, 14.0), 16), kf, kf, 0, 8)
				_t("KRAFT %d s" % ceili(spiel.kraft) if spiel.katapult <= 0 else "KATAPULT", Vector2(kmi, ky - 14), 27, kf if knapp else KNOCHEN, true)
				_t("%d km/h" % int(spiel.tempo * 3.6), Vector2(kmi, g.y - r.y - 30), 36, KNOCHEN, true)
				if spiel.bodenhoehe < 6.0 and spiel.katapult <= 0:   # Bodenwarnung
					var bw := clampf((6.0 - spiel.bodenhoehe) / 4.0, 0.0, 1.0); _feld.draw_polygon(PackedVector2Array([Vector2(0, g.y * 0.80), Vector2(g.x, g.y * 0.80), Vector2(g.x, g.y), Vector2(0, g.y)]), PackedColorArray([Color(0.9, 0.08, 0.02, 0), Color(0.9, 0.08, 0.02, 0), Color(0.9, 0.08, 0.02, 0.6 * bw), Color(0.9, 0.08, 0.02, 0.6 * bw)]))
					_t("BODEN %d m" % maxi(0, int(spiel.bodenhoehe)), Vector2(m, g.y * 0.80), 40, Color(1, 0.35, 0.2, 0.6 + 0.4 * sin(_seit * 18.0)), true)
				# Weg zum Rekord oder zur nächsten Etappe
				if spiel.rekord > 300 and not spiel._rekord_da and spiel._rekord_alt - spiel.strecke < 400: _t("Rekord in %d m" % int(spiel._rekord_alt - spiel.strecke), Vector2(m, r.x + 40), 32, GOLD, true)
				c = rolle_mitte(); var frei: bool = spiel._rolle_pause <= 0
				_feld.draw_circle(c, 44, Color(NACHT, 0.45), true, -1, true); _feld.draw_arc(c, 45, 0, TAU, 50, Color(KNOCHEN, 0.85 if frei else 0.25), 4, true)
				_t("ROLLE", c + Vector2(0, 9), 25, Color(KNOCHEN, 0.95 if frei else 0.4), true, true, false)
				if spiel.stick_da(): _zeichne_stick()
				if _titel_zeit > 3.2 and spiel.strecke < 700:
					_t(_hinweis() if spiel.strecke < 330 else "Bodenkontakt kostet das halbe Geld!", Vector2(m, g.y * 0.44), 31, KNOCHEN, true)
			if _titel_zeit < 3.0:
				var a := smoothstep(0.0, 0.3, _titel_zeit) * smoothstep(3.0, 2.4, _titel_zeit)
				_t(_titel, Vector2(m, g.y * 0.27), 66, Color(KNOCHEN, a), true); _t(_unter, Vector2(m, g.y * 0.27 + 38), 30, Color(KNOCHEN, a), true, false)
			for i in (_texte.size() if spiel.zustand == spiel.FLUG else 0):
				var t = _texte[i]; var a: float = 1.0 - smoothstep(0.7, 1.2, t[2])
				_t(t[0], Vector2(m, g.y * 0.42 - t[2] * 46 - (_texte.size() - 1 - i) * 44), 42, Color(t[1], a), true)
			if spiel.zustand == spiel.PAUSE:
				_feld.draw_rect(Rect2(Vector2.ZERO, g), Color(NACHT, 0.55)); _t("PAUSE", Vector2(m, g.y * 0.44), 96, KNOCHEN, true); _t("Tippen zum Weiterfliegen", Vector2(m, g.y * 0.44 + 50), 32, KNOCHEN, true, false)
				_zeige_schalter(0, "Einstellungen")
				_zeige_schalter(1, "Jetzt landen")
				_knopf_ton(_ton_mitte())
		spiel.WERKSTATT: _zeichne_werkstatt()
		spiel.ENDE:
			_feld.draw_rect(Rect2(Vector2.ZERO, g), Color(NACHT, 0.66 * smoothstep(0.0, 0.6, _seit)))
			var y := maxf(r.x + 90, g.y * 0.12); var e: Dictionary = spiel.ergebnis
			_t("GELANDET" if spiel.gelandet else "BODENKONTAKT" if spiel.am_boden else "NOTSCHIRM!", Vector2(m, y), 84, KNOCHEN, true)
			_t(zahl(int(spiel.strecke)) + " m", Vector2(m, y + 98), 100, GLUT, true)
			_t("Neue Bestweite!" if spiel.neuer_rekord else "Bestweite " + zahl(spiel.rekord) + " m", Vector2(m, y + 138), 31, GOLD if spiel.neuer_rekord else KNOCHEN, true, false)
			var z := [["Gesammelt", e.gesammelt], ["Strecke", e.strecke]]
			if e.praemie > 0: z.append(["Neue Etappe erreicht", e.praemie])
			for a in e.auftraege: z.append([spiel.laden.auftragstext(a), a.lohn])
			if e.abzug > 0: z.append(["Fehlversuch: halbes Geld", -e.abzug])
			for i in z.size():
				var ein := smoothstep(0.0, 0.25, _seit - 0.3 - i * 0.18); var yy := y + 196 + i * 42
				_t(z[i][0], Vector2(m - 190, yy), 29, Color(KNOCHEN, ein), false, false); var tx: String = ("+" if z[i][1] >= 0 else "−") + zahl(absi(z[i][1])); var tf := GOLD if z[i][1] >= 0 else GLUT; _t(tx, Vector2(m + 190 - _fett.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x, yy), 30, Color(tf, ein))
			var ys := y + 196 + z.size() * 42 + 48; var zaehl := smoothstep(0.0, 1.0, (_seit - 0.7) / 0.9)
			_betrag(int(e.gesamt * zaehl), Vector2(m, ys), 74, GOLD, true); _t("Kontostand " + zahl(spiel.laden.geld), Vector2(m, ys + 38), 28, KNOCHEN, true, false)
			if _seit > 0.8: var n: int = spiel.laden.anzahl_kaufbar(); _taste(_end_knopf(0), "WERKSTATT", n > 0, n); _taste(_end_knopf(1), "NOCHMAL SPRINGEN", n == 0)
	if einstellungen: _zeichne_einstellungen()
	if blende > 0: _feld.draw_rect(Rect2(Vector2.ZERO, g), Color(NACHT, blende))
