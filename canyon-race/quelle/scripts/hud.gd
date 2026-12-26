class_name Hud
extends CanvasLayer
## Anzeige, Menüs und Knöpfe. Alles wird selbst gezeichnet und passt sich an Kamera-Aussparungen an.

signal start_gewuenscht
signal uebung_gewuenscht(etappe: int)
signal pause_gewuenscht
signal menue_gewuenscht
signal rennen_gewuenscht(richtung: int)
signal ton_gewuenscht
signal einstellung_gewuenscht(nr: int)

const KNOCHEN := Color(0.98, 0.94, 0.86)
const GLUT := Color(1.0, 0.45, 0.16)
const GOLD := Color(1.0, 0.80, 0.30)
const NACHT := Color(0.12, 0.06, 0.045)
const GRUEN := Color(0.62, 0.90, 0.05)
const FARBE := [Color(0.93, 0.62, 0.30), Color(0.62, 0.78, 0.30), Color(0.55, 0.78, 0.95), Color(0.20, 0.72, 0.72)]

var spiel   # spiel.gd
var _fett: FontFile = preload("res://assets/schrift.ttf")
var _leicht: FontFile = preload("res://assets/schrift_leicht.ttf")
var _feld: Control
var _texte := []       # [Text, Farbe, Alter]
var _titel := ""; var _unter := ""; var _titel_zeit := 99.0
var _blitz := 0.0; var _seit := 0.0
var einstellungen := false
var blende := 0.0; var blende_aus := false
var bodenhoehe := 99.0

func _ready() -> void:
	_feld = Control.new(); _feld.set_anchors_preset(Control.PRESET_FULL_RECT); _feld.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feld); _feld.draw.connect(_zeichne)

func _process(dt: float) -> void:
	if blende_aus: blende = maxf(0.0, blende - dt * 3.0)
	_titel_zeit += dt; _blitz = maxf(0.0, _blitz - dt * 2.5); _seit += dt
	for t in _texte: t[2] += dt
	_texte = _texte.filter(func(t): return t[2] < 1.2)
	_feld.queue_redraw()

func melde(text: String, farbe := KNOCHEN) -> void:
	_texte.append([text, farbe, 0.0])
	if _texte.size() > 3: _texte.pop_front()
func ansage(titel: String, unter: String) -> void: _titel = titel; _unter = unter; _titel_zeit = 0.0
func treffer(stark := 1.0) -> void: _blitz = stark
func neu() -> void: _seit = 0.0; bodenhoehe = 99.0
func seit() -> float: return _seit

func _rand() -> Vector2:  # oben, unten
	var g := _feld.size; var f := Vector2(DisplayServer.window_get_size())
	if not OS.has_feature("mobile") or f.y <= 0: return Vector2(24, 24)
	var s := DisplayServer.get_display_safe_area(); var k := g.y / f.y
	return Vector2(maxf(24.0, s.position.y * k + 10.0), maxf(24.0, (f.y - s.end.y) * k + 10.0))

# Schub und Aktion liegen übereinander am freien Daumen; beim Neigen liegt die Aktion links
func _seite() -> float: return 1.0 if spiel.stick_da() and spiel.stand.stick_rechts else -1.0
func nitro_mitte() -> Vector2: return Vector2(_feld.size.x * 0.5 - _seite() * (_feld.size.x * 0.5 - 80), _feld.size.y - 96 - _rand().y)
func aktion_mitte() -> Vector2:
	if spiel.stick_da(): return nitro_mitte() - Vector2(0, 134)
	return Vector2(80, _feld.size.y - 96 - _rand().y)
func stick_radius() -> float: return [50.0, 64.0, 80.0][spiel.stand.stick_groesse]
func stick_mitte() -> Vector2:
	var a: float = stick_radius() + 30.0; var x := _feld.size.x - a if spiel.stand.stick_rechts else a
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
	var l: Stand = spiel.stand; var stick: bool = not spiel.lenkung.an; var m := _feld.size.x * 0.5
	_feld.draw_rect(Rect2(Vector2.ZERO, _feld.size), Color(NACHT, 0.84)); _t("EINSTELLUNGEN", Vector2(m, _rand().x + 84), 60, KNOCHEN, true)
	var z := [["Steuerung", "Analogstick" if stick else "Handy neigen"], ["Empfindlichkeit", Lenkung.NAMEN[spiel.lenkung.stufe]], ["Stick-Seite", "rechts" if l.stick_rechts else "links"], ["Stick-Größe", ["klein", "mittel", "groß"][l.stick_groesse]], ["Im Flug: Stick hoch", "sinken" if l.stick_umgekehrt else "steigen"], ["Ton", "an" if l.ton else "aus"], ["Grafik", ["automatisch", "flüssig", "schön"][l.grafik]]]
	for i in z.size():
		var q := _zeile(i); var an := stick or not (i in [2, 3, 4]); var a := 1.0 if an else 0.38
		_kasten(q, Color(0.17, 0.09, 0.07, 0.95), Color(KNOCHEN, 0.22 * a), 2, 16); _t(z[i][0], q.position + Vector2(22, 42), 31, Color(KNOCHEN, a), false, false, false)
		var b := _fett.get_string_size(z[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 31).x; _t(z[i][1], q.position + Vector2(q.size.x - 22 - b, 42), 31, Color(GOLD, a), false, true, false)
	_taste(_fertig(), "FERTIG", true)
	if stick: _zeichne_stick()


func _ecke() -> Vector2: return Vector2(_feld.size.x - 46, _rand().x + 26)
func _knopf(i: int) -> Rect2: return Rect2(_feld.size.x * 0.5 - 200, _feld.size.y - _rand().y - 96.0 - i * 92, 400, 78)
func _pfeil(r: float) -> Vector2: return Vector2(_feld.size.x * 0.5 + r * 215, _wahl_y() + 34)
func _wahl_y() -> float: return _feld.size.y - _rand().y - 560.0
func _uebung(i: int) -> Rect2: return Rect2(_feld.size.x * 0.5 - 244 + i * 124, _feld.size.y - _rand().y - 290.0, 116, 84)

## Liefert den Namen des getroffenen Knopfes, "" wenn die Berührung dem Rennen gilt.
func beruehrt(p: Vector2) -> String:
	if einstellungen:
		if _fertig().has_point(p): einstellungen = false; return "menue"
		for i in 7:
			if _zeile(i).has_point(p) and (not spiel.lenkung.an or not (i in [2, 3, 4])): einstellung_gewuenscht.emit(i)
		return "" if spiel.stick_da() and p.distance_to(stick_mitte()) < stick_radius() * 2.0 else "menue"   # Stick darf hier ausprobiert werden
	match spiel.zustand:
		spiel.RENNEN:
			if p.distance_to(_ecke()) < 40: pause_gewuenscht.emit(); return "menue"
			if p.distance_to(nitro_mitte()) < 66 and not spiel._kann_tippen(): return "nitro"
			if p.distance_to(aktion_mitte()) < 64: return "aktion"
			return ""
		spiel.PAUSE:
			if p.distance_to(_ecke()) < 40: ton_gewuenscht.emit()
			elif _knopf(1).has_point(p): einstellungen = true
			elif _knopf(0).has_point(p): menue_gewuenscht.emit()
			else: pause_gewuenscht.emit()
		spiel.START:
			if p.distance_to(_ecke()) < 40: ton_gewuenscht.emit()
			elif _knopf(0).has_point(p): einstellungen = true
			elif _knopf(1).has_point(p): if spiel.rennen < spiel.stand.frei: start_gewuenscht.emit()
			elif p.distance_to(_pfeil(-1)) < 48: rennen_gewuenscht.emit(-1)
			elif p.distance_to(_pfeil(1)) < 48: rennen_gewuenscht.emit(1)
			else:
				for i in 4:
					if _uebung(i).has_point(p) and i <= spiel.stand.etappe_frei: uebung_gewuenscht.emit(i); break
		spiel.ENDE:
			if _seit > 0.8:
				if _knopf(0).has_point(p): menue_gewuenscht.emit()
				elif _knopf(1).has_point(p):
					if spiel.uebung < 0 and spiel.freigeschaltet: rennen_gewuenscht.emit(1)
					if spiel.uebung < 0: start_gewuenscht.emit()
					else: uebung_gewuenscht.emit(spiel.uebung)
	return "menue"

func _taste(q: Rect2, text: String, stark: bool, an := true) -> void:
	var st := StyleBoxFlat.new(); st.bg_color = GLUT if stark and an else Color(NACHT, 0.72); st.set_corner_radius_all(int(q.size.y * 0.5))
	if not (stark and an): st.set_border_width_all(2); st.border_color = Color(KNOCHEN, 0.6 if an else 0.25)
	_feld.draw_style_box(st, q); _t(text, q.get_center() + Vector2(0, 13), 38, NACHT if stark and an else Color(KNOCHEN, 1.0 if an else 0.5), true, true, false)

func _kasten(q: Rect2, farbe: Color, rand: Color, dicke := 2, rund := 16) -> void:
	var st := StyleBoxFlat.new(); st.bg_color = farbe; st.set_corner_radius_all(rund); st.set_border_width_all(dicke); st.border_color = rand; _feld.draw_style_box(st, q)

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

static func uhr(s: float) -> String: return "%d:%02d,%d" % [int(s) / 60, int(s) % 60, int(s * 10.0) % 10]
func _rechts(text: String, x: float, y: float, gr: int, farbe := KNOCHEN, fett := true, schatten := true) -> void:
	_t(text, Vector2(x - (_fett if fett else _leicht).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, gr).x, y), gr, farbe, false, fett, schatten)

## Bildzeichen der vier Etappen
func _zeichen(e: int, c: Vector2, k: float, f: Color) -> void:
	match e:
		0:
			_feld.draw_colored_polygon(PackedVector2Array([c + Vector2(-17, 4) * k, c + Vector2(-14, -4) * k, c + Vector2(-5, -5) * k, c + Vector2(-1, -13) * k, c + Vector2(7, -13) * k, c + Vector2(9, -4) * k, c + Vector2(17, -1) * k, c + Vector2(17, 4) * k]), f)
			for x in [-10.0, 10.0]: _feld.draw_circle(c + Vector2(x, 6) * k, 6.5 * k, f, true, -1, true)
		1:
			for x in [-10.5, 10.5]: _feld.draw_arc(c + Vector2(x, 4) * k, 7.5 * k, 0, TAU, 24, f, 2.6 * k, true)
			_feld.draw_polyline(PackedVector2Array([c + Vector2(-10.5, 4) * k, c + Vector2(-5, -6) * k, c + Vector2(6, -6) * k, c + Vector2(0, 4) * k, c + Vector2(-5, -6) * k]), f, 2.6 * k, true)
			_feld.draw_polyline(PackedVector2Array([c + Vector2(10.5, 4) * k, c + Vector2(5, -11) * k, c + Vector2(10, -11) * k]), f, 2.6 * k, true)
		2: _feld.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -11) * k, c + Vector2(19, 3) * k, c + Vector2(6, 5) * k, c + Vector2(4, 13) * k, c + Vector2(-4, 13) * k, c + Vector2(-6, 5) * k, c + Vector2(-19, 3) * k]), f)
		3:
			_feld.draw_colored_polygon(PackedVector2Array([c + Vector2(-19, 0) * k, c + Vector2(19, 0) * k, c + Vector2(11, 8) * k, c + Vector2(-11, 8) * k]), f)
			_feld.draw_line(c + Vector2(-9, 5) * k, c + Vector2(9, -13) * k, f, 2.6 * k, true); _feld.draw_circle(c + Vector2(0, -8) * k, 3.6 * k, f, true, -1, true)

func _tempolinien(g: Vector2) -> void:
	var st: float = clampf((spiel.tempo / spiel.TEMPO[spiel.etappe] - 1.08) * 3.6, 0.0, 1.0)
	if st <= 0: return
	var m := Vector2(g.x * 0.5, g.y * 0.52)
	for i in 34:
		var w := i * 2.39996; var t := fposmod(_seit * (1.6 + (i % 5) * 0.25) + i * 0.37, 1.0); var d := Vector2(cos(w), sin(w)); var l := g.y * (0.33 + 0.42 * t)
		_feld.draw_line(m + d * l, m + d * (l + 34 + 60 * t), Color(1, 0.97, 0.9, 0.55 * st * t), 2.5, true)

func _knopf_ton(c: Vector2) -> void:
	_feld.draw_circle(c, 26, Color(NACHT, 0.38), true, -1, true)
	_feld.draw_colored_polygon(PackedVector2Array([c + Vector2(-11, -4), c + Vector2(-5, -4), c + Vector2(2, -10), c + Vector2(2, 10), c + Vector2(-5, 4), c + Vector2(-11, 4)]), KNOCHEN)
	if spiel.stand.ton:
		for r in [7.0, 12.0]: _feld.draw_arc(c + Vector2(2, 0), r, -0.8, 0.8, 14, KNOCHEN, 2.5, true)
	else:
		_feld.draw_line(c + Vector2(6, -5), c + Vector2(14, 5), KNOCHEN, 2.5, true); _feld.draw_line(c + Vector2(14, -5), c + Vector2(6, 5), KNOCHEN, 2.5, true)

func _verlauf(y0: float, y1: float, a0: float, a1: float) -> void:
	var b := _feld.size.x
	_feld.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(b, y0), Vector2(b, y1), Vector2(0, y1)]), PackedColorArray([Color(NACHT, a0), Color(NACHT, a0), Color(NACHT, a1), Color(NACHT, a1)]))

func _hinweis() -> String:
	if spiel.lenkung.an and (spiel.lenkung.sensor or (spiel.mobil() and spiel.zustand == spiel.START)): return "Neigen lenkt, zurückkippen bremst"
	return "Mit dem Stick lenken" if spiel.mobil() or not spiel.lenkung.an else "Pfeile lenken, Leertaste Schub, Umschalt Aktion"

func _fortschritt(g: Vector2, y: float) -> void:   # Streckenbalken mit den vier Etappen
	var x0 := 34.0; var b := g.x - 68.0
	for e in 4:
		var a: float = spiel.GRENZE_ANTEIL[e]; var z: float = spiel.GRENZE_ANTEIL[e + 1]; var hier: bool = e == spiel.etappe
		_feld.draw_line(Vector2(x0 + b * a + 3, y), Vector2(x0 + b * z - 3, y), Color(NACHT, 0.6), 9.0, true); _feld.draw_line(Vector2(x0 + b * a + 3, y), Vector2(x0 + b * z - 3, y), Color(FARBE[e], 1.0 if hier else 0.55), 5.0, true)
		_zeichen(e, Vector2(x0 + b * (a + z) * 0.5, y + 22), 0.72, Color(KNOCHEN, 1.0 if hier else 0.45))
	if spiel.uebung < 0:
		for o in spiel.gegner: _feld.draw_circle(Vector2(x0 + b * spiel.anteil(o.s), y), 5.0, spiel.GEGNERFARBEN[spiel.gegner.find(o)], true, -1, true)
	var p := Vector2(x0 + b * spiel.anteil(spiel._s), y); _feld.draw_circle(p, 10.0, NACHT, true, -1, true); _feld.draw_circle(p, 7.5, GRUEN, true, -1, true)

func _zeichne_rennen(g: Vector2, r: Vector2, m: float) -> void:
	_verlauf(0, r.x + 190, 0.42, 0.0); _tempolinien(g)
	var y := r.x
	if spiel.uebung < 0: var b := _t(str(spiel.platz), Vector2(24, y + 58), 78, GOLD if spiel.platz <= 3 else KNOCHEN); _t("/6", Vector2(28 + b, y + 58), 36, KNOCHEN, false, false)
	else: _t("ÜBUNG", Vector2(24, y + 46), 44)
	_t(uhr(spiel.zeit), Vector2(m, y + 38), 40, KNOCHEN, true); _fortschritt(g, y + 84)
	if spiel.zustand != spiel.RENNEN: return
	var c := _ecke(); _feld.draw_circle(c, 26, Color(NACHT, 0.38), true, -1, true)
	for x in [-7.0, 7.0]: _feld.draw_line(c + Vector2(x, -9), c + Vector2(x, 9), KNOCHEN, 5.0)
	var tipp: bool = spiel._kann_tippen(); c = nitro_mitte(); var voll: bool = spiel.ladung >= 1.0; var an: bool = spiel.nitro > 0; var puls := 1.0 + (0.05 * sin(_seit * 7.0) if voll else 0.0); var bl := 0.35 if tipp else 1.0
	_feld.draw_circle(c, 52 * puls, Color(GLUT, 0.9 * bl) if voll or an else Color(NACHT, 0.45 * bl), true, -1, true); _feld.draw_arc(c, 54 * puls, 0, TAU, 60, Color(KNOCHEN, 0.28 * bl), 6, true)
	_feld.draw_arc(c, 54 * puls, -PI / 2, -PI / 2 + TAU * clampf(spiel.nitro / spiel.NITRO_DAUER if an else spiel.ladung, 0.0, 1.0), 60, Color(KNOCHEN, bl), 6, true); _t("SCHUB", c + Vector2(0, 11), 30, Color(NACHT, bl) if voll or an else Color(KNOCHEN, 0.8 * bl), true, true, false)
	c = aktion_mitte(); var frei: bool = spiel._pause <= 0 and not tipp; _feld.draw_circle(c, 48, Color(GRUEN, 0.75) if spiel.aktion_an and spiel.etappe == 0 else Color(NACHT, 0.45 * bl), true, -1, true); _feld.draw_arc(c, 49, 0, TAU, 50, Color(KNOCHEN, 0.85 if frei else 0.25), 4, true)
	_t(spiel.AKTION[spiel.etappe], c + Vector2(0, 9), 25, Color(KNOCHEN, 0.95 if frei else 0.4), true, true, false)
	_t("%d km/h" % int(spiel.tempo * 3.6), Vector2(m, g.y - r.y - 30), 40, KNOCHEN, true)
	if spiel.stick_da(): _zeichne_stick(bl)
	if spiel.etappe == 2 and bodenhoehe < 6.0 and spiel.wechsel.is_empty():
		var bw := clampf((6.0 - bodenhoehe) / 4.0, 0.0, 1.0); _verlauf(g.y * 0.80, g.y, 0, 0); _feld.draw_polygon(PackedVector2Array([Vector2(0, g.y * 0.80), Vector2(g.x, g.y * 0.80), Vector2(g.x, g.y), Vector2(0, g.y)]), PackedColorArray([Color(0.9, 0.08, 0.02, 0), Color(0.9, 0.08, 0.02, 0), Color(0.9, 0.08, 0.02, 0.6 * bw), Color(0.9, 0.08, 0.02, 0.6 * bw)]))
		_t("BODEN %d m" % maxi(0, int(bodenhoehe)), Vector2(m, g.y * 0.78), 40, Color(1, 0.35, 0.2, 0.6 + 0.4 * sin(_seit * 18.0)), true)
	if spiel.countdown > 0 and spiel.countdown < 3.0:
		var n := ceili(spiel.countdown); var t: float = n - spiel.countdown; _t(str(n), Vector2(m, g.y * 0.44), int(230 - 70 * t), Color(GOLD, 1.0 - t * 0.6), true)
	elif spiel.zeit > 0 and spiel.zeit < 0.8 and spiel.uebung <= 0: _t("LOS!", Vector2(m, g.y * 0.42), 150, Color(GRUEN, 1.0 - spiel.zeit), true)
	if spiel.zeit > 0.8 and spiel.zeit < 5.0 and _titel_zeit > 3.4: _t(_hinweis(), Vector2(m, g.y * 0.40), 29, KNOCHEN, true)
	if tipp: _zeichne_tipp(g, m)
	elif _titel_zeit < 3.4:
		var a := smoothstep(0.0, 0.3, _titel_zeit) * smoothstep(3.4, 2.8, _titel_zeit); var gr := 66; while _fett.get_string_size(_titel, HORIZONTAL_ALIGNMENT_LEFT, -1, gr).x > g.x - 50: gr -= 2
		_t(_titel, Vector2(m, g.y * 0.195), gr, Color(KNOCHEN, a), true); var g2 := 30; while _leicht.get_string_size(_unter, HORIZONTAL_ALIGNMENT_LEFT, -1, g2).x > g.x - 40: g2 -= 1
		_t(_unter, Vector2(m, g.y * 0.195 + 40), g2, Color(KNOCHEN, a), true, false)
	for i in _texte.size():
		var t = _texte[i]; var a: float = 1.0 - smoothstep(0.7, 1.2, t[2]); _t(t[0], Vector2(m, g.y * 0.40 - t[2] * 46 - (_texte.size() - 1 - i) * 44), 44, Color(t[1], a), true)

func _zeichne_tipp(g: Vector2, m: float) -> void:   # Zeitleiste beim Fahrzeugwechsel
	var b := minf(g.x - 80.0, 440.0); var x := m - b * 0.5; var y := g.y * 0.34; var z: float = spiel.TIPP_ZIEL
	_t(spiel.wechsel.text, Vector2(m, y - 34), 56, KNOCHEN, true); _kasten(Rect2(x - 7, y - 7, b + 14, 48), Color(NACHT, 0.82), Color(KNOCHEN, 0.75), 3, 14)
	_feld.draw_rect(Rect2(x + b * (z - 0.14), y, b * 0.26, 34), Color(GOLD, 0.55)); _feld.draw_rect(Rect2(x + b * (z - 0.055), y, b * 0.11, 34), GRUEN)
	var p: float = x + b * spiel.wechsel.lauf; _feld.draw_line(Vector2(p, y - 12), Vector2(p, y + 46), KNOCHEN, 7.0, true)
	_t("Bei Grün tippen", Vector2(m, y + 82), 32, KNOCHEN, true, false)

func _zeichne_start(g: Vector2, r: Vector2, m: float) -> void:
	_verlauf(0, g.y * 0.40, 0.55, 0.0); _verlauf(g.y * 0.38, g.y, 0.0, 0.85); var y := maxf(r.x + 104, g.y * 0.13)
	_t("CANYON", Vector2(m, y), 118, KNOCHEN, true); _t("RACE", Vector2(m, y + 122), 152, GLUT, true)
	var n: int = spiel.rennen; var frei: bool = n < spiel.stand.frei; var wy := _wahl_y()
	_t("RENNEN %d VON 5" % (n + 1), Vector2(m, wy), 28, GOLD, true); _t(Plan.NAMEN[n], Vector2(m, wy + 50), 52, Color(KNOCHEN, 1.0 if frei else 0.6), true)
	var be = spiel.stand.beste.get(n, null); _t("Bestzeit %s, Platz %d" % [uhr(be.zeit), be.platz] if be else "Noch nicht gefahren" if frei else "Erst Rennen %d unter den ersten 3 beenden" % n, Vector2(m, wy + 90), 27, KNOCHEN, true, false)
	for s in [-1.0, 1.0]:
		if (s < 0 and n > 0) or (s > 0 and n < 4): var c := _pfeil(s); _feld.draw_circle(c, 32, Color(NACHT, 0.6), true, -1, true); _feld.draw_polyline(PackedVector2Array([c + Vector2(-s * 6, -13), c + Vector2(s * 8, 0), c + Vector2(-s * 6, 13)]), KNOCHEN, 5, true)
	_t("Etappe einzeln üben", Vector2(m, _uebung(0).position.y - 16), 25, Color(KNOCHEN, 0.85), true, false)
	for i in 4: var q := _uebung(i); var a := 1.0 if i <= spiel.stand.etappe_frei else 0.3; _kasten(q, Color(NACHT, 0.72), Color(KNOCHEN, 0.45 * a), 2, 14); _zeichen(i, q.position + Vector2(58, 34), 1.15, Color(FARBE[i], a)); _t(["Buggy", "Rad", "Wingsuit", "Kajak"][i], q.position + Vector2(58, 74), 22, Color(KNOCHEN, a), true, false, false)
	_taste(_knopf(1), "RENNEN STARTEN" if frei else "GESPERRT", true, frei); _taste(_knopf(0), "Einstellungen", false); _knopf_ton(_ecke())

func _zeichne_ende(g: Vector2, r: Vector2, m: float) -> void:
	_feld.draw_rect(Rect2(Vector2.ZERO, g), Color(NACHT, 0.66 * smoothstep(0.0, 0.6, _seit))); var y := maxf(r.x + 90, g.y * 0.12)
	if spiel.uebung >= 0:
		_t("ETAPPE GESCHAFFT", Vector2(m, y + 40), 66, KNOCHEN, true); _t(uhr(spiel.zeit), Vector2(m, y + 160), 120, GOLD, true); _t("Unfälle: %d" % spiel.unfaelle, Vector2(m, y + 210), 32, KNOCHEN, true, false)
	else:
		var gut: bool = spiel.endplatz <= 3; _t("SIEG!" if spiel.endplatz == 1 else "PODIUM!" if gut else "IM ZIEL", Vector2(m, y), 84, KNOCHEN, true); _t("Platz %d" % spiel.endplatz, Vector2(m, y + 118), 128, GOLD if gut else GLUT, true)
		_t(uhr(spiel.zeit), Vector2(m, y + 182), 58, KNOCHEN, true); _t("Neue Bestzeit!" if spiel.neue_bestzeit else "Bestzeit " + uhr(spiel.stand.beste[spiel.rennen].zeit), Vector2(m, y + 220), 30, GOLD if spiel.neue_bestzeit else KNOCHEN, true, false)
		for i in 4: var yy := y + 276 + i * 48; _zeichen(i, Vector2(m - 172, yy - 9), 0.95, FARBE[i]); _t(["Buggy", "Mountainbike", "Wingsuit", "Wildwasser"][i], Vector2(m - 138, yy), 30, KNOCHEN, false, false); _rechts(uhr(spiel.teile[i]), m + 190, yy, 31)
		_t("Unfälle: %d" % spiel.unfaelle, Vector2(m, y + 484), 28, KNOCHEN, true, false)
		_t("Rennen %d ist jetzt frei!" % (spiel.rennen + 2) if spiel.freigeschaltet else "" if gut else "Platz 3 schaltet das nächste Rennen frei", Vector2(m, y + 536), 31, GRUEN if spiel.freigeschaltet else KNOCHEN, true)
	if _seit > 0.8: _taste(_knopf(1), "NÄCHSTES RENNEN" if spiel.uebung < 0 and spiel.freigeschaltet else "NOCHMAL", true); _taste(_knopf(0), "Hauptmenü", false)

func _zeichne() -> void:
	var g := _feld.size; var r := _rand(); var m := g.x * 0.5
	if _blitz > 0: _feld.draw_rect(Rect2(Vector2.ZERO, g), Color(0.75, 0.08, 0.03, _blitz * 0.35))
	match spiel.zustand:
		spiel.START: _zeichne_start(g, r, m)
		spiel.RENNEN: _zeichne_rennen(g, r, m)
		spiel.PAUSE:
			_zeichne_rennen(g, r, m); _feld.draw_rect(Rect2(Vector2.ZERO, g), Color(NACHT, 0.55)); _t("PAUSE", Vector2(m, g.y * 0.44), 96, KNOCHEN, true); _t("Tippen zum Weiterfahren", Vector2(m, g.y * 0.44 + 50), 32, KNOCHEN, true, false)
			_taste(_knopf(1), "Einstellungen", false); _taste(_knopf(0), "Rennen abbrechen", false); _knopf_ton(_ecke())
		spiel.ENDE: _zeichne_ende(g, r, m)
	if einstellungen: _zeichne_einstellungen()
	if blende > 0: _feld.draw_rect(Rect2(Vector2.ZERO, g), Color(NACHT, blende))
