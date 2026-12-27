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
signal level_gewuenscht(nr: int)
signal levelwahl_gewuenscht
signal neustart_gewuenscht
signal kauf_gewuenscht(ware: String)
signal nehmen_gewuenscht(art: String, nr: int)
signal jagd_gewuenscht
signal shop_gewuenscht
signal film_gewuenscht
signal film_ende_gewuenscht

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
	_titel_zeit += dt; _gekauft_zeit += dt; _blitz = maxf(0.0, _blitz - dt * 2.5); _leuchte.a = maxf(0.0, _leuchte.a - dt * 2.6); _shop_zeit += dt; _dicht = move_toward(_dicht, 1.0 if spiel.zustand == spiel.ENDE and spiel.film.da() and (spiel.ende_zeit > 1.8 or spiel.fenster) else 0.0, dt * 2.5); _seit += dt
	for t in _texte: t[2] += dt
	_texte = _texte.filter(func(t): return t[2] < 1.2)
	_feld.queue_redraw()

func melde(text: String, farbe := KNOCHEN) -> void:
	_texte.append([text, farbe, 0.0])
	if _texte.size() > 3: _texte.pop_front()
func ansage(titel: String, unter: String) -> void: _titel = titel; _unter = unter; _titel_zeit = 0.0
func treffer() -> void: _blitz = 1.0
var _leuchte := Color(1, 1, 1, 0)   ## kurzer Lichtschein über das ganze Bild
func leuchte(f: Color) -> void: _leuchte = Color(f, 1.0)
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
			elif _schalter(1).has_point(p):
				if spiel.modus != spiel.ENDLOS: neustart_gewuenscht.emit()
				else: landen_gewuenscht.emit()
			elif spiel.modus == spiel.PARKOUR and _schalter(2).has_point(p): levelwahl_gewuenscht.emit()
			elif _schalter(3 if spiel.modus == spiel.PARKOUR else 2).has_point(p):
				if spiel.modus == spiel.ENDLOS: landen_gewuenscht.emit()   # Geld und Rekord des Flugs gutschreiben
				start_bild_gewuenscht.emit()
			else: pause_gewuenscht.emit()
		spiel.START:
			if p.distance_to(_ton_mitte()) < 40: ton_gewuenscht.emit()
			elif _menue_karte(0).has_point(p): start_gewuenscht.emit()
			elif _menue_karte(1).has_point(p): levelwahl_gewuenscht.emit()
			elif _menue_karte(2).has_point(p): jagd_gewuenscht.emit()
			elif _menue_karte(3).has_point(p): werkstatt_gewuenscht.emit()
			elif _menue_karte(4).has_point(p): shop_gewuenscht.emit()
			elif _menue_karte(5).has_point(p): einstellungen = true
		spiel.LEVELWAHL: _tippe_level(p)
		spiel.ENDE:
			if spiel.fenster and film_fenster().has_point(p): film_gewuenscht.emit()
			elif _seit > 0.8 and spiel.modus == spiel.JAGD:
				if _end_knopf(0).has_point(p): neustart_gewuenscht.emit()
				elif _end_knopf(1).has_point(p): start_bild_gewuenscht.emit()
			elif _seit > 0.8 and spiel.modus == spiel.PARKOUR:
				var weiter: bool = spiel.geschafft and spiel.kurs.nr < 9
				if _end_knopf(0).has_point(p): level_gewuenscht.emit(spiel.kurs.nr + int(weiter))
				elif _end_knopf(1).has_point(p):
					if weiter: neustart_gewuenscht.emit()
					else: levelwahl_gewuenscht.emit()
				elif weiter and absf(p.y - _end_knopf(0).position.y + 32) < 32: levelwahl_gewuenscht.emit()
			elif _seit > 0.8:
				if _end_knopf(0).has_point(p): werkstatt_gewuenscht.emit()
				elif _end_knopf(1).has_point(p): start_gewuenscht.emit()
		spiel.WERKSTATT: _tippe_werkstatt(p)
		spiel.SHOP: _tippe_shop(p)
		spiel.FILM: if _seit > 0.6: film_ende_gewuenscht.emit()
	return true

func _werkstatt_knopf() -> Rect2:
	return Rect2(_feld.size.x * 0.5 - 170, _feld.size.y - _rand().y - 348.0, 340, 72)
func _end_knopf(i: int) -> Rect2:
	return Rect2(_feld.size.x * 0.5 - 200, _feld.size.y - _rand().y - 186.0 + i * 88, 400, 76)
## Wiederholung im kleinen Fenster, zwischen Ergebnis und Knöpfen
var _unten := 600.0; var _dicht := 0.0      ## Unterkante des Ergebnisses; wie weit der Hintergrund zugezogen ist
func hell() -> void: _dicht = 0.0
func film_fenster() -> Rect2:
	var bis := _end_knopf(0).position.y - (66.0 if spiel.modus == spiel.PARKOUR and spiel.geschafft and spiel.kurs.nr < 9 else 18.0); var von := _unten + 18.0; var h := clampf(bis - von, 100.0, 262.0); var b := minf(h * 1.72, _feld.size.x - 48.0); h = b / 1.72
	return Rect2(_feld.size.x * 0.5 - b * 0.5, (von + bis - h) * 0.5, b, h)
func _zeichne_fenster() -> void:
	if not spiel.film.da(): return
	var q := film_fenster(); var a := smoothstep(0.55, 1.0, _dicht)
	if a <= 0: return
	_kasten(q.grow(4), Color(0.05, 0.03, 0.03, a), Color(KNOCHEN, 0.75 * a), 3, 10)
	if spiel.fenster and not spiel._film_laedt: _feld.draw_texture_rect(spiel.fensterbild.get_texture(), q, false)
	var p := q.position + Vector2(20, 24); _feld.draw_circle(p, 6, Color(1.0, 0.15, 0.08, a * (1.0 if fmod(_seit, 1.0) < 0.6 else 0.4)), true, -1, true); _t("ZEITLUPE" if spiel.film.lupe and spiel.fenster else "WIEDERHOLUNG", p + Vector2(14, 8), 22, Color(KNOCHEN, a))
	if spiel.fenster and not spiel._film_laedt: _feld.draw_line(Vector2(q.position.x, q.end.y - 2), Vector2(q.position.x + q.size.x * spiel.film.anteil(), q.end.y - 2), GLUT, 4)
	var c := q.end - Vector2(24, 26)   # Zeichen für „groß zeigen“
	for d in [Vector2(1, -1), Vector2(-1, 1)]: _feld.draw_polyline(PackedVector2Array([c + d * 9 - Vector2(d.x * 9, 0), c + d * 9, c + d * 9 - Vector2(0, d.y * 9)]), Color(KNOCHEN, a), 3, true)

## Ergebnis auf kurzen Bildschirmen etwas kleiner, damit das Fenster Platz hat
func _ergebnis_anfang(g: Vector2) -> float:
	var k := clampf(g.y / 1130.0, 0.74, 1.0); _feld.draw_set_transform(Vector2(g.x * 0.5 * (1.0 - k), 0), 0.0, Vector2(k, k)); return k
func _ergebnis_ende(unten: float, k: float) -> void: _feld.draw_set_transform_matrix(Transform2D.IDENTITY); _unten = unten * k

func _taste(q: Rect2, text: String, stark: bool, marke := 0) -> void:
	var st := StyleBoxFlat.new(); st.bg_color = GLUT if stark else Color(NACHT, 0.72); st.set_corner_radius_all(int(q.size.y * 0.5))
	if not stark: st.set_border_width_all(2); st.border_color = Color(KNOCHEN, 0.6)
	_feld.draw_style_box(st, q); _t(text, q.get_center() + Vector2(0, 13), 38, NACHT if stark else KNOCHEN, true, true, false)
	if marke > 0:
		var c := q.position + (Vector2(q.size.x - 34, q.size.y * 0.5) if q.size.x > 260 else Vector2(q.size.x - 16, 10)); _feld.draw_circle(c, 19, NACHT if stark else GOLD, true, -1, true); _t(str(marke), c + Vector2(0, 9), 26, GOLD if stark else NACHT, true, true, false)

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
	if Rect2(17, 730, 506, 74).has_point(p): shop_gewuenscht.emit(); return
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
	_taste(Rect2(17, 730, 506, 72), "Shop: Helme, Anzüge, Rauch", false)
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
			_zeichne_menue(g, r, m)
		spiel.LEVELWAHL: _zeichne_levelwahl()
		spiel.FLUG, spiel.PAUSE:
			if spiel.modus == spiel.PARKOUR: _zeichne_parkour(g, r, m)
			elif spiel.modus == spiel.JAGD: _zeichne_jagd(g, r, m)
			else: _zeichne_endlos(g, r, m)
			_zeichne_meldungen(g, r, m)
		spiel.WERKSTATT: _zeichne_werkstatt()
		spiel.SHOP: _zeichne_shop()
		spiel.FILM: _zeichne_film(g, r, m)
		spiel.ENDE:
			if spiel.modus == spiel.PARKOUR: _zeichne_parkour_ende(g, r, m)
			elif spiel.modus == spiel.JAGD: _zeichne_jagd_ende(g, r, m)
			else: _zeichne_endlos_ende(g, r, m)
	if _leuchte.a > 0: _feld.draw_rect(Rect2(Vector2.ZERO, g), Color(_leuchte, _leuchte.a * _leuchte.a))
	if einstellungen: _zeichne_einstellungen()
	if blende > 0: _feld.draw_rect(Rect2(Vector2.ZERO, g), Color(NACHT, blende))

func _zeichne_endlos(g: Vector2, r: Vector2, m: float) -> void:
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
	if spiel.zustand == spiel.FLUG and spiel.ueber <= 0:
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

func _zeichne_meldungen(g: Vector2, r: Vector2, m: float) -> void:
	if _titel_zeit < 3.0:
		var a := smoothstep(0.0, 0.3, _titel_zeit) * smoothstep(3.0, 2.4, _titel_zeit)
		_t(_titel, Vector2(m, g.y * 0.27), 66, Color(KNOCHEN, a), true); _t(_unter, Vector2(m, g.y * 0.27 + 38), 30, Color(KNOCHEN, a), true, false)
	for i in (_texte.size() if spiel.zustand == spiel.FLUG else 0):
		var t = _texte[i]; var a: float = 1.0 - smoothstep(0.7, 1.2, t[2])
		_t(t[0], Vector2(m, g.y * 0.42 - t[2] * 46 - (_texte.size() - 1 - i) * 44), 42, Color(t[1], a), true)
	if spiel.zustand == spiel.PAUSE:
		_feld.draw_rect(Rect2(Vector2.ZERO, g), Color(NACHT, 0.55)); _t("PAUSE", Vector2(m, g.y * 0.40), 96, KNOCHEN, true); _t("Tippen zum Weiterfliegen", Vector2(m, g.y * 0.40 + 50), 32, KNOCHEN, true, false)
		_zeige_schalter(0, "Einstellungen")
		_zeige_schalter(1, "Jetzt landen" if spiel.modus == spiel.ENDLOS else "Level neu starten" if spiel.modus == spiel.PARKOUR else "Neu starten")
		if spiel.modus == spiel.PARKOUR: _zeige_schalter(2, "Zur Levelauswahl")
		_zeige_schalter(3 if spiel.modus == spiel.PARKOUR else 2, "Hauptmenü")
		_knopf_ton(_ton_mitte())

func _zeichne_endlos_ende(g: Vector2, r: Vector2, m: float) -> void:
	_feld.draw_rect(Rect2(Vector2.ZERO, g), Color(NACHT, maxf(0.66 * smoothstep(0.0, 0.6, _seit), _dicht)))
	var k := _ergebnis_anfang(g); var y := maxf(r.x + 90, g.y * 0.12); var e: Dictionary = spiel.ergebnis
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
	_ergebnis_ende(ys + 44, k); _zeichne_fenster()
	if _seit > 0.8: var n: int = spiel.laden.anzahl_kaufbar(); _taste(_end_knopf(0), "WERKSTATT", n > 0, n); _taste(_end_knopf(1), "NOCHMAL SPRINGEN", n == 0)

# ---------------------------------------------------------------- Hauptmenü
## 0 Endlosflug, 1 Parkour, 2 Jagd, 3 Werkstatt, 4 Shop, 5 Einstellungen (Zahnrad)
func _menue_karte(i: int) -> Rect2:
	var y := _feld.size.y - _rand().y - 574.0; var m := _feld.size.x * 0.5
	if i == 5: return Rect2(_feld.size.x - 132, _rand().x, 52, 52)
	return Rect2(m - 235, y + i * 136, 470, 126) if i < 3 else Rect2(m - 235 + (i - 3) * 240, y + 412, 230, 80)

func _zeichne_menue(g: Vector2, r: Vector2, m: float) -> void:
	var l: Laden = spiel.laden; _verlauf(0, g.y * 0.42, 0.55, 0.0); _verlauf(g.y * 0.40, g.y, 0.0, 0.88); var y := maxf(r.x + 112, g.y * 0.15)
	_t("WINGSUIT", Vector2(m, y), 118, KNOCHEN, true); _t("CANYON", Vector2(m, y + 108), 134, GLUT, true); _betrag(l.geld, Vector2(24, r.x + 40), 38, GOLD); _knopf_ton(_ton_mitte()); _zahnrad(_menue_karte(5).get_center())
	var n: int = l.level_frei()
	var z := [["endlos", GLUT, "ENDLOSFLUG", "Flieg durch zehn Welten" if l.rekord == 0 else "Bestweite %s m" % zahl(l.rekord)], ["karte_%d" % (n + 1), GOLD, "PARKOUR", "Level %d von 10: %s" % [n + 1, Karten.LEVEL[n].name]], ["jagd", Color(0.95, 0.20, 0.10), "VERFOLGUNGSJAGD", "Lawine, Lava, Drache" if l.jagd_rekord == 0 else "Rekord %s m" % zahl(l.jagd_rekord)]]
	for i in 3: var q := _menue_karte(i); _bild_karte(q, _bild(z[i][0]), z[i][1]); _t(z[i][2], q.position + Vector2(20, 78), 50); _t(z[i][3], q.position + Vector2(20, 110), 26, KNOCHEN, false, false)
	var qp := _menue_karte(1); _stern(qp.position + Vector2(qp.size.x - 104, 34), 13, GOLD); _t("%d/30" % l.alle_sterne(), qp.position + Vector2(qp.size.x - 84, 44), 28, KNOCHEN)
	_taste(_menue_karte(3), "Werkstatt", false, l.anzahl_kaufbar()); _taste(_menue_karte(4), "Shop", false); _t(_hinweis(), Vector2(m, g.y - r.y - 46), 26, Color(KNOCHEN, 0.85), true, false)

func _zahnrad(c: Vector2) -> void:
	_feld.draw_circle(c, 26, Color(NACHT, 0.38), true, -1, true)
	for i in 8: var d := Vector2.RIGHT.rotated(i * PI / 4); _feld.draw_line(c + d * 8, c + d * 14.5, KNOCHEN, 5.5, true)
	_feld.draw_arc(c, 8, 0, TAU, 30, KNOCHEN, 5, true)

# ---------------------------------------------------------------- Shop, entworfen für 540 x 1120
const REITER := [["helm", "Helme"], ["anzug", "Anzüge"], ["rauch", "Rauch"], ["schirm", "Schirme"]]
var _reiter := 0; var _wahl := 0; var _shop_zeit := 9.0; var _shop_nein := false
const BUEHNE := Rect2(17, 84, 506, 412)
func oeffne_shop() -> void: _seit = 0.0; _waehle_reiter(_reiter)
func _art() -> String: return REITER[_reiter][0]
func _waehle_reiter(i: int) -> void: _reiter = i; _wahl = spiel.laden.getragen(_art()); _probe(); spiel.buehne.zeige(_art(), true)
func _probe() -> void:   # Vorschau: die Auswahl, sonst was gerade getragen wird
	var w := {}
	for a in ["helm", "anzug", "rauch", "schirm"]: w[a] = _wahl if a == _art() else spiel.laden.getragen(a)
	spiel.buehne.zieh_an(w.helm, w.anzug, w.rauch, w.schirm)
func auf_buehne(p: Vector2) -> bool: return BUEHNE.has_point(_wt().affine_inverse() * p)
func _reiter_feld(i: int) -> Rect2: return Rect2(17 + i * 127.5, 510, 123, 56)
func _ware(i: int) -> Rect2: return Rect2(17 + (i % 3) * 171.5, 580 + (i / 3) * 214, 163, 204)
func _tippe_shop(p0: Vector2) -> void:
	var p := _wt().affine_inverse() * p0
	if p.distance_to(Vector2(42, 48)) < 44: start_bild_gewuenscht.emit(); return
	for i in 4: if _reiter_feld(i).has_point(p): _waehle_reiter(i); return
	for i in 6: if _ware(i).has_point(p): _wahl = i; _probe(); return
	if Rect2(17, 1022, 506, 88).has_point(p) and spiel.laden.getragen(_art()) != _wahl:
		var vor: int = spiel.laden.geld; nehmen_gewuenscht.emit(_art(), _wahl); _shop_nein = spiel.laden.getragen(_art()) != _wahl; _shop_zeit = 0.0
		if spiel.laden.geld < vor: _texte.clear()

func _bedingung(w: Dictionary) -> String: return "ab %s m Bestweite" % zahl(w.ab) if w.has("ab") else "ab %d Sternen" % w.sterne if w.has("sterne") else zahl(w.geld)
func _haken(c: Vector2, f: Color) -> void: _feld.draw_circle(c, 15, f, true, -1, true); _feld.draw_polyline(PackedVector2Array([c + Vector2(-7, 0), c + Vector2(-2, 6), c + Vector2(7, -6)]), NACHT, 4, true)
func _zeichne_shop() -> void:
	var l: Laden = spiel.laden; var g := _feld.size; _feld.draw_rect(Rect2(Vector2.ZERO, g), Color(0.105, 0.055, 0.045)); _feld.draw_set_transform_matrix(_wt())
	_feld.draw_polyline(PackedVector2Array([Vector2(48, 32), Vector2(30, 48), Vector2(48, 64)]), KNOCHEN, 5, true); _t("SHOP", Vector2(76, 65), 52)
	var gb := _fett.get_string_size(zahl(l.geld), HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x; _betrag(l.geld, Vector2(523 - gb - 36, 61), 38, GOLD); var sx := "%d" % l.alle_sterne(); var sb := _fett.get_string_size(sx, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x; var x0 := 523 - gb - 62 - sb; _t(sx, Vector2(x0, 61), 38, GOLD); _stern(Vector2(x0 - 20, 48), 15, GOLD)
	# Bühne mit drehbarem Modell
	_kasten(BUEHNE, Color(0.25, 0.13, 0.10), Color(KNOCHEN, 0.18), 2, 18); var mi := BUEHNE.get_center()
	for i in 7: _feld.draw_circle(mi, 200.0 - i * 26.0, Color(1.0, 0.52, 0.25, 0.035), true, -1, true)
	_feld.draw_texture_rect_region(spiel.buehne.get_texture(), BUEHNE.grow(-2), Rect2(0, 0, 620, 620.0 * (BUEHNE.size.y - 4) / (BUEHNE.size.x - 4)))
	var w: Dictionary = Laden.SHOP[_art()][_wahl]; _t(w.name, Vector2(38, 134), 46); _t(REITER[_reiter][1], Vector2(38, 162), 25, Color(KNOCHEN, 0.65), false, false)
	if _seit < 6.0: _t("Ziehen zum Drehen", Vector2(mi.x, 482), 24, Color(KNOCHEN, 0.6 * smoothstep(6.0, 5.0, _seit)), true, false)
	for i in 4: var q := _reiter_feld(i); var an := i == _reiter; _kasten(q, GLUT if an else Color(0.20, 0.10, 0.08), GLUT if an else Color(KNOCHEN, 0.18), 2, 14); _t(REITER[i][1], q.get_center() + Vector2(0, 10), 29, NACHT if an else KNOCHEN, true, true, false)
	for i in 6:
		var q := _ware(i); var v: Dictionary = Laden.SHOP[_art()][i]; var hat := l.gehoert(_art(), i); var traegt: bool = l.getragen(_art()) == i; var an := i == _wahl; var kann: bool = hat or (v.has("geld") and l.geld >= v.geld)
		_kasten(q, Color(0.30, 0.15, 0.10) if an else Color(0.19, 0.10, 0.08), GOLD if an else Color(KNOCHEN, 0.16), 4 if an else 2, 16); var b := _bild("shop_%s_%d" % [_art(), i]); if b != null: _feld.draw_texture_rect(b, Rect2(q.position + Vector2(6, 6), Vector2(151, 124)), false, Color.WHITE if hat or v.has("geld") else Color(0.55, 0.55, 0.6))
		_t(v.name, q.position + Vector2(81, 158), 26, KNOCHEN, true, true, false); var c := q.position + Vector2(81, 189)
		if traegt: _t("angelegt", c, 23, GOLD, true, false, false); _haken(q.position + Vector2(141, 24), GOLD)
		elif hat: _t("gehört dir", c, 23, Color(KNOCHEN, 0.7), true, false, false)
		elif v.has("geld"): _betrag(v.geld, c, 26, GOLD if kann else Color(KNOCHEN, 0.55), true)
		elif v.has("sterne"): _stern(c + Vector2(-20, -8), 11, GOLD); _t("%d" % v.sterne, c + Vector2(-4, 1), 26, KNOCHEN, false, true, false); _schloss(q.position + Vector2(141, 24))
		else: _t("ab %s m" % zahl(v.ab), c, 24, KNOCHEN, true, false, false); _schloss(q.position + Vector2(141, 24))
	var kq := Rect2(17, 1022, 506, 84); var hat2 := l.gehoert(_art(), _wahl); var wackel := 6.0 * sin(_shop_zeit * 45.0) * maxf(0.0, 1.0 - _shop_zeit * 3.0) if _shop_nein else 0.0; kq.position.x += wackel
	if l.getragen(_art()) == _wahl: _taste(kq, "ANGELEGT", false)
	elif hat2: _taste(kq, "ANLEGEN", true)
	elif w.has("geld"):
		var geht: bool = l.geld >= w.geld; _taste(kq, "KAUFEN FÜR " + zahl(w.geld) if geht else "NOCH %s MÜNZEN" % zahl(w.geld - l.geld), geht)
	elif w.has("sterne"): _taste(kq, "NOCH %d STERNE IM PARKOUR" % (w.sterne - l.alle_sterne()), false)
	else: _taste(kq, _bedingung(w).to_upper(), false)
	_feld.draw_set_transform_matrix(Transform2D.IDENTITY)

# ---------------------------------------------------------------- Verfolgungsjagd
func _zeichne_jagd(g: Vector2, r: Vector2, m: float) -> void:
	_verlauf(0, r.x + 150, 0.42, 0.0); var b := _t(zahl(int(spiel.strecke)), Vector2(24, r.x + 46), 54); _t("m", Vector2(30 + b, r.x + 46), 30, KNOCHEN, false, false); _tempolinien(g)
	var v: float = spiel.vorsprung; var nah := clampf(1.0 - v / 45.0, 0.0, 1.0); var puls := 0.5 + 0.5 * sin(_seit * (6.0 + 12.0 * nah)); var rot := Color(1.0, 0.16, 0.06)
	if spiel.ueber <= 0 and spiel.vorspann <= 0:
		# Rückspiegel, seitenverkehrt wie ein echter
		var q := Rect2(m - 154, r.x + 74, 308, 112); _kasten(q.grow(6), Color(0.07, 0.05, 0.05), KNOCHEN.lerp(rot, nah), 3, 20); _feld.draw_set_transform(Vector2(q.end.x, q.position.y), 0.0, Vector2(-1, 1)); _feld.draw_texture_rect(spiel.rueckspiegel.get_texture(), Rect2(Vector2.ZERO, q.size), false); _feld.draw_set_transform_matrix(Transform2D.IDENTITY)
		_t("%d m Vorsprung" % maxi(0, ceili(v)), Vector2(m, q.end.y + 38), 32, KNOCHEN.lerp(rot, nah * (0.6 + 0.4 * puls)), true)
		if nah > 0.25:
			var a := (nah - 0.25) * (0.35 + 0.25 * puls)
			for k in 2: var x0 := 0.0 if k == 0 else g.x; var x1 := 90.0 if k == 0 else g.x - 90.0; _feld.draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, g.y), Vector2(x0, g.y)]), PackedColorArray([Color(rot, a), Color(rot, 0), Color(rot, 0), Color(rot, a)]))
			_feld.draw_polygon(PackedVector2Array([Vector2(0, g.y), Vector2(g.x, g.y), Vector2(g.x, g.y - 190), Vector2(0, g.y - 190)]), PackedColorArray([Color(rot, a), Color(rot, a), Color(rot, 0), Color(rot, 0)]))
		if v < 14.0 and spiel.zustand == spiel.FLUG: _t("ER HAT DICH GLEICH!" if spiel.jaeger.art == "drache" else "SCHNELLER!", Vector2(m, g.y * 0.36), 52, Color(rot, 0.55 + 0.45 * puls), true)
		if not spiel._ball.is_empty() and spiel._ball.t < 1.0:   # hier schlägt der Feuerball ein
			var bl: Dictionary = spiel._ball; var o: Vector3 = spiel._ort(spiel._s + 2.0, bl.x, bl.h); var k: Camera3D = spiel.kamera
			if not k.is_position_behind(o):
				var p := k.unproject_position(o) * (g / get_viewport().get_visible_rect().size); var gr := lerpf(150.0, 74.0, bl.t); _feld.draw_arc(p, gr, 0, TAU, 50, Color(rot, 0.9), 6, true)
				for i in 4: var d := Vector2.RIGHT.rotated(i * PI / 2 + PI / 4); _feld.draw_line(p + d * gr * 0.8, p + d * gr * 1.2, Color(rot, 0.9), 6, true)
	_zeichne_knoepfe(g, r, m)

func _zeichne_jagd_ende(g: Vector2, r: Vector2, m: float) -> void:
	_feld.draw_rect(Rect2(Vector2.ZERO, g), Color(NACHT, maxf(0.66 * smoothstep(0.0, 0.6, _seit), _dicht))); var k := _ergebnis_anfang(g); var y := maxf(r.x + 100, g.y * 0.14); var e: Dictionary = spiel.ergebnis
	_t("ERWISCHT!", Vector2(m, y), 92, KNOCHEN, true); _t({lawine = "Von der Lawine verschluckt", lava = "Von der Lavawelle überrollt", drache = "Vom Drachen geschnappt"}[spiel.jaeger.art], Vector2(m, y + 42), 32, GOLD, true, false)
	_t(zahl(int(spiel.strecke)) + " m", Vector2(m, y + 162), 110, GLUT, true); _t("Neuer Rekord!" if spiel.neuer_rekord else "Rekord %s m" % zahl(spiel.laden.jagd_rekord), Vector2(m, y + 204), 32, GOLD if spiel.neuer_rekord else KNOCHEN, true, false)
	var z := [["Strecke", e.strecke], ["%d Ringe" % spiel.ringe_ok, e.ringe]]
	for i in 2: var yy := y + 268 + i * 44; _t(z[i][0], Vector2(m - 190, yy), 30, KNOCHEN, false, false); var tx: String = "+" + zahl(z[i][1]); _t(tx, Vector2(m + 190 - _fett.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x, yy), 30, GOLD)
	_betrag(int(e.gesamt * smoothstep(0.0, 1.0, (_seit - 0.5) / 0.9)), Vector2(m, y + 400), 70, GOLD, true); _t("Kontostand " + zahl(spiel.laden.geld), Vector2(m, y + 440), 28, KNOCHEN, true, false)
	_ergebnis_ende(y + 446, k); _zeichne_fenster()
	if _seit > 0.8: _taste(_end_knopf(0), "NOCHMAL", true); _taste(_end_knopf(1), "HAUPTMENÜ", false)

# ---------------------------------------------------------------- Wiederholung
func _zeichne_film(g: Vector2, r: Vector2, m: float) -> void:
	var h := g.y * 0.105; var a := smoothstep(0.0, 0.5, _seit) * h
	_feld.draw_rect(Rect2(0, 0, g.x, a), Color.BLACK); _feld.draw_rect(Rect2(0, g.y - a, g.x, a), Color.BLACK)
	if spiel._film_laedt: return
	var y := h + 44.0; _feld.draw_circle(Vector2(38, y - 11), 9, Color(1.0, 0.15, 0.08, 0.45 + 0.55 * float(fmod(_seit, 1.0) < 0.6)), true, -1, true); _t("WIEDERHOLUNG", Vector2(58, y), 32)
	if spiel.film.lupe: _t("ZEITLUPE", Vector2(m, g.y - h - 34), 40, GOLD, true)
	_feld.draw_line(Vector2(24, g.y - h + 22), Vector2(g.x - 24, g.y - h + 22), Color(KNOCHEN, 0.25), 5, true); _feld.draw_line(Vector2(24, g.y - h + 22), Vector2(24 + (g.x - 48) * spiel.film.anteil(), g.y - h + 22), GLUT, 5, true); _t("Tippen zum Überspringen", Vector2(m, g.y - h + 66), 27, Color(KNOCHEN, 0.8), true, false)

var _bilder := {}
func _bild(n: String) -> Texture2D:
	if not _bilder.has(n): var p := "res://assets/bild_%s.jpg" % n; _bilder[n] = load(p) if ResourceLoader.exists(p) else null
	return _bilder[n]
## Karte mit Vorschaubild, unten abgedunkelt für die Schrift
func _bild_karte(q: Rect2, b: Texture2D, rand: Color, hell := 1.0) -> void:
	_kasten(q.grow(3), rand, rand, 0, 18)
	if b == null: _feld.draw_rect(q, Color(0.3, 0.16, 0.1))
	else:
		var s := b.get_size(); var v := q.size.x / q.size.y; var aus := Rect2(0, (s.y - s.x / v) * 0.5, s.x, s.x / v) if s.x / s.y < v else Rect2((s.x - s.y * v) * 0.5, 0, s.y * v, s.y); _feld.draw_texture_rect_region(b, q, aus, Color(hell, hell, hell))
	var h := q.size.y; _feld.draw_polygon(PackedVector2Array([q.position + Vector2(0, h * 0.25), q.position + Vector2(q.size.x, h * 0.25), q.end, q.position + Vector2(0, h)]), PackedColorArray([Color(NACHT, 0), Color(NACHT, 0), Color(NACHT, 0.92), Color(NACHT, 0.92)]))

func _stern(c: Vector2, r: float, f: Color) -> void:
	var p := PackedVector2Array()
	for i in 10: p.append(c + Vector2.UP.rotated(i * PI / 5) * (r if i % 2 == 0 else r * 0.46))
	_feld.draw_colored_polygon(p, f)
func _herz(c: Vector2, r: float, f: Color) -> void:
	var p := PackedVector2Array()
	for i in 24: var w := TAU * i / 24; p.append(c + Vector2(16.0 * pow(sin(w), 3), -(13.0 * cos(w) - 5.0 * cos(2 * w) - 2.0 * cos(3 * w) - cos(4 * w))) * r / 16.0)
	_feld.draw_colored_polygon(p, f)
static func uhr(s: float) -> String: return "%d:%02d,%d" % [int(s) / 60, int(s) % 60, int(s * 10.0) % 10]

# ---------------------------------------------------------------- Levelauswahl, entworfen für 540 x 1120
func _level_karte(i: int) -> Rect2: return Rect2(17 + (i % 2) * 258, 92 + (i / 2) * 200, 248, 188)
func _zeichne_levelwahl() -> void:
	var l: Laden = spiel.laden; _feld.draw_rect(Rect2(Vector2.ZERO, _feld.size), Color(NACHT, 0.86)); _feld.draw_set_transform_matrix(_wt())
	_feld.draw_polyline(PackedVector2Array([Vector2(48, 32), Vector2(30, 48), Vector2(48, 64)]), KNOCHEN, 5, true); _t("PARKOUR", Vector2(76, 65), 52)
	_stern(Vector2(432, 46), 15, GOLD); _t("%d/30" % l.alle_sterne(), Vector2(454, 58), 34, GOLD); var frei: int = l.level_frei()
	for i in 10:
		var q := _level_karte(i); var an := i <= frei; _bild_karte(q, _bild("karte_%d" % (i + 1)), (GLUT if i == frei and l.sterne_in(i) == 0 else Color(KNOCHEN, 0.55)) if an else Color(KNOCHEN, 0.12), 1.0 if an else 0.32)
		_t(str(i + 1), q.position + Vector2(12, 42), 42, KNOCHEN if an else Color(KNOCHEN, 0.6)); _t(Karten.LEVEL[i].name, q.position + Vector2(12, 146), 28, KNOCHEN if an else Color(KNOCHEN, 0.6))
		if an:
			for k in 3: _stern(q.position + Vector2(24 + k * 30, 168), 12, GOLD if l.sterne.get(i, [false, false, false])[k] else Color(KNOCHEN, 0.25))
			if l.zeiten.has(i): var z := uhr(l.zeiten[i]); _t(z, q.position + Vector2(236 - _fett.get_string_size(z, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x, 177), 25)
		else: _schloss(q.position + Vector2(218, 30))
	_feld.draw_set_transform_matrix(Transform2D.IDENTITY)
func _schloss(c: Vector2) -> void:
	_feld.draw_arc(c + Vector2(0, -4), 8, PI, TAU, 16, Color(KNOCHEN, 0.7), 4, true); _feld.draw_rect(Rect2(c + Vector2(-12, -4), Vector2(24, 18)), Color(KNOCHEN, 0.7))
func _tippe_level(p0: Vector2) -> void:
	var p := _wt().affine_inverse() * p0
	if p.distance_to(Vector2(42, 48)) < 48: start_bild_gewuenscht.emit(); return
	for i in 10:
		if _level_karte(i).has_point(p) and i <= spiel.laden.level_frei(): level_gewuenscht.emit(i); return

# ---------------------------------------------------------------- Parkour im Flug
func _zeichne_parkour(g: Vector2, r: Vector2, m: float) -> void:
	_verlauf(0, r.x + 140, 0.42, 0.0)
	for i in Parkour.HERZEN: _herz(Vector2(40 + i * 37, r.x + 28), 15, Color(0.95, 0.16, 0.12) if i < spiel.herzen else Color(NACHT, 0.5))
	_t(uhr(spiel.pzeit), Vector2(24, r.x + 84), 36, KNOCHEN if spiel.pzeit <= spiel.kurs.zielzeit() else Color(KNOCHEN, 0.6)); _t("Ziel " + uhr(spiel.kurs.zielzeit()), Vector2(122, r.x + 82), 24, Color(KNOCHEN, 0.75), false, false)
	var tx := "Ring %d/%d" % [spiel.ringe_ok, spiel.kurs.ringe]; _t(tx, Vector2(g.x - 92 - _fett.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x, r.x + 38), 36, GOLD if spiel.ringe_weg == 0 else KNOCHEN)
	var x0 := 24.0; var br := g.x - 48.0; var y := r.x + 106.0; var k: Parkour = spiel.kurs; _feld.draw_line(Vector2(x0, y), Vector2(x0 + br, y), Color(NACHT, 0.6), 8, true)
	var an := func(s: float) -> float: return clampf((s - 60.0) / (k.ziel - 60.0), 0.0, 1.0)
	_feld.draw_line(Vector2(x0, y), Vector2(x0 + br * an.call(spiel._s), y), GOLD, 5, true)
	for d in k.dinge: if d.art == "kontrolle": _feld.draw_circle(Vector2(x0 + br * an.call(d.s), y), 6, Color(0.3, 0.7, 1.0) if spiel._kp >= d.s else Color(KNOCHEN, 0.7), true, -1, true)
	_stern(Vector2(x0 + br, y), 11, KNOCHEN); _tempolinien(g)
	_zeichne_knoepfe(g, r, m)

## Knöpfe und Warnungen, die Parkour und Jagd gemeinsam haben
func _zeichne_knoepfe(g: Vector2, r: Vector2, m: float) -> void:
	if spiel.zustand != spiel.FLUG or spiel.ueber > 0 or spiel.vorspann > 0: return
	var c := _pause_mitte(); _feld.draw_circle(c, 26, Color(NACHT, 0.38), true, -1, true)
	for x in [-7.0, 7.0]: _feld.draw_line(c + Vector2(x, -9), c + Vector2(x, 9), KNOCHEN, 5.0)
	_wegweiser(g); c = schub_mitte(); var voll: bool = spiel.ladung >= 1.0; var puls := 1.0 + (0.05 * sin(_seit * 7.0) if voll else 0.0); _feld.draw_circle(c, 50 * puls, Color(GLUT, 0.9) if voll or spiel.schub_zeit > 0 else Color(NACHT, 0.45), true, -1, true)
	_feld.draw_arc(c, 52 * puls, 0, TAU, 60, Color(KNOCHEN, 0.28), 6, true); _feld.draw_arc(c, 52 * puls, -PI / 2, -PI / 2 + TAU * clampf(spiel.ladung, 0.0, 1.0), 60, KNOCHEN, 6, true); _t("SCHUB", c + Vector2(0, 11), 30, NACHT if voll else Color(KNOCHEN, 0.8), true, true, false)
	c = rolle_mitte(); var frei: bool = spiel._rolle_pause <= 0; _feld.draw_circle(c, 44, Color(NACHT, 0.45), true, -1, true); _feld.draw_arc(c, 45, 0, TAU, 50, Color(KNOCHEN, 0.85 if frei else 0.25), 4, true); _t("ROLLE", c + Vector2(0, 9), 25, Color(KNOCHEN, 0.95 if frei else 0.4), true, true, false)
	if spiel.stick_da(): _zeichne_stick()
	_t("%d km/h" % int(spiel.tempo * 3.6), Vector2(m, g.y - r.y - 30), 36, KNOCHEN, true)
	if spiel.bodenhoehe < 5.0:
		var bw := clampf((5.0 - spiel.bodenhoehe) / 4.0, 0.0, 1.0); _feld.draw_polygon(PackedVector2Array([Vector2(0, g.y * 0.80), Vector2(g.x, g.y * 0.80), Vector2(g.x, g.y), Vector2(0, g.y)]), PackedColorArray([Color(0.9, 0.08, 0.02, 0), Color(0.9, 0.08, 0.02, 0), Color(0.9, 0.08, 0.02, 0.6 * bw), Color(0.9, 0.08, 0.02, 0.6 * bw)]))
	if absf(spiel.wind) > 2.0:
		var se := signf(spiel.wind); var a := 0.6 + 0.4 * sin(_seit * 10.0); _t("SEITENWIND", Vector2(m, g.y * 0.35), 38, Color(KNOCHEN, a), true)
		for i in 3: var p := Vector2(m + se * (-30 + i * 30), g.y * 0.35 + 28); _feld.draw_polyline(PackedVector2Array([p + Vector2(-se * 9, -13), p + Vector2(se * 6, 0), p + Vector2(-se * 9, 13)]), Color(GOLD, a), 6, true)

## Zeigt, wo der nächste Ring liegt: Klammern um den Ring oder ein Pfeil am Bildrand
func _wegweiser(g: Vector2) -> void:
	if spiel.naechster.is_empty(): return
	var k: Camera3D = spiel.kamera; var o: Vector3 = spiel.naechster.knoten.global_position; var hinten := k.is_position_behind(o); var s := get_viewport().get_visible_rect().size; var p := k.unproject_position(o) * (g / s) if not hinten else Vector2(g.x * 0.5, g.y)
	var rahmen := Rect2(44, g.y * 0.16, g.x - 88, g.y * 0.60)
	if not hinten and k.global_position.distance_to(o) < 30.0: return
	if not hinten and rahmen.has_point(p):
		var w := clampf(1500.0 / maxf(k.global_position.distance_to(o), 8.0), 13.0, 90.0)
		for i in 4: var d := Vector2(1, 1).rotated(i * PI / 2); var e := p + d * w; _feld.draw_polyline(PackedVector2Array([e - Vector2(d.x * w * 0.4, 0), e, e - Vector2(0, d.y * w * 0.4)]), Color(0.6, 1.0, 0.35, 0.9), 3.5, true)
		return
	var z := p.clamp(rahmen.position, rahmen.end); var r := (p - z).normalized(); var q := r.orthogonal(); _feld.draw_colored_polygon(PackedVector2Array([z + r * 26, z - r * 10 + q * 20, z - r * 10 - q * 20]), Color(0.6, 1.0, 0.35, 0.95))

func _zeichne_parkour_ende(g: Vector2, r: Vector2, m: float) -> void:
	_feld.draw_rect(Rect2(Vector2.ZERO, g), Color(NACHT, maxf(0.66 * smoothstep(0.0, 0.6, _seit), _dicht))); var k := _ergebnis_anfang(g); var y := maxf(r.x + 100, g.y * 0.14); var n: int = spiel.kurs.nr
	_t("GESCHAFFT!" if spiel.geschafft else "KEINE HERZEN MEHR", Vector2(m, y), 88 if spiel.geschafft else 66, KNOCHEN, true); _t("Level %d: %s" % [n + 1, Karten.LEVEL[n].name], Vector2(m, y + 44), 32, GOLD, true, false)
	if spiel.geschafft:
		for i in 3: var auf := smoothstep(0.0, 1.0, (_seit - 0.35 - i * 0.3) / 0.25); var c := Vector2(m + (i - 1) * 124, y + 134 - (16 if i == 1 else 0)); _stern(c, 50, Color(NACHT, 0.6)); if spiel.sterne_neu[i]: _stern(c, 50 * auf, GOLD)
		var z := [["Ziel erreicht", ""], ["Kein Ring verpasst", "%d/%d" % [spiel.ringe_ok, spiel.kurs.ringe]], ["Unter " + uhr(spiel.kurs.zielzeit()), uhr(spiel.ende_pzeit)]]
		for i in 3: var yy := y + 256 + i * 50; var f := KNOCHEN if spiel.sterne_neu[i] else Color(KNOCHEN, 0.5); _stern(Vector2(m - 186, yy - 10), 14, GOLD if spiel.sterne_neu[i] else Color(KNOCHEN, 0.25)); _t(z[i][0], Vector2(m - 158, yy), 31, f, false, false); _t(z[i][1], Vector2(m + 195 - _fett.get_string_size(z[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 31).x, yy), 31, f)
		if spiel.preisgeld > 0: _betrag(spiel.preisgeld, Vector2(m, y + 460), 60, GOLD, true)
		if n < 9: _t("Level %d ist jetzt frei" % (n + 2) if spiel.laden.sterne_in(n + 1) == 0 else "", Vector2(m, y + 505), 30, KNOCHEN, true, false)
		else: _t("Du hast alle Level geschafft!", Vector2(m, y + 505), 32, GOLD, true)
	else:
		_t("%d %%" % int(spiel.ende_anteil * 100.0), Vector2(m, y + 190), 130, GLUT, true); _t("der Strecke geschafft", Vector2(m, y + 234), 32, KNOCHEN, true, false); _t(Karten.LEVEL[n].tipp, Vector2(m, y + 310), 34, KNOCHEN, true)
	_ergebnis_ende((y + 514) if spiel.geschafft else (y + 322), k); _zeichne_fenster()
	if _seit > 0.8: var weiter: bool = spiel.geschafft and n < 9; _taste(_end_knopf(0), "NÄCHSTES LEVEL" if weiter else "NOCHMAL", true); _taste(_end_knopf(1), "NOCHMAL" if weiter else "LEVELAUSWAHL", false); _t("Zur Levelauswahl" if weiter else "", Vector2(m, _end_knopf(0).position.y - 22), 30, Color(KNOCHEN, 0.85), true, false)
