class_name Hud
extends CanvasLayer
## Anzeige, Menüs und Schub-Knopf. Alles wird selbst gezeichnet und passt sich an Kamera-Aussparungen an.

signal start_gewuenscht
signal schub_gewuenscht
signal pause_gewuenscht
signal ton_gewuenscht
signal neigung_gewuenscht
signal stufe_gewuenscht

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

func _ready() -> void:
	_feld = Control.new(); _feld.set_anchors_preset(Control.PRESET_FULL_RECT); _feld.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feld); _feld.draw.connect(_zeichne)

func _process(dt: float) -> void:
	_titel_zeit += dt; _blitz = maxf(0.0, _blitz - dt * 2.5); _seit += dt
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

func schub_mitte() -> Vector2: return Vector2(_feld.size.x - 78, _feld.size.y - 100 - _rand().y)
func _pause_mitte() -> Vector2: return Vector2(_feld.size.x - 46, _rand().x + 26)
func _schalter(i: int) -> Rect2:   # Knöpfe für die Lenkung auf Start- und Pausenbild
	var y := _feld.size.y * 0.60 if spiel.zustand == spiel.PAUSE else _feld.size.y - _rand().y - 262.0
	return Rect2(_feld.size.x * 0.5 - 170, y + i * 74, 340, 60)

func _zeige_schalter(i: int, text: String) -> void:
	var q := _schalter(i); var st := StyleBoxFlat.new(); st.bg_color = Color(NACHT, 0.62); st.set_corner_radius_all(30); st.set_border_width_all(2); st.border_color = Color(KNOCHEN, 0.45)
	_feld.draw_style_box(st, q); _t(text, q.get_center() + Vector2(0, 10), 29, KNOCHEN, true, true, false)

func _hinweis() -> String:
	if spiel.lenkung.an and (spiel.lenkung.sensor or (spiel.mobil() and spiel.zustand == spiel.START)): return "Handy neigen zum Lenken"
	return "Daumen ziehen zum Lenken" if spiel.mobil() else "Maus ziehen oder Pfeiltasten"

func _ton_mitte() -> Vector2: return Vector2(_feld.size.x - 46, _rand().x + 26)

## Liefert true, wenn die Berührung einem Knopf galt.
func beruehrt(p: Vector2) -> bool:
	match spiel.zustand:
		spiel.FAHRT:
			if p.distance_to(schub_mitte()) < 66: schub_gewuenscht.emit(); return true
			if p.distance_to(_pause_mitte()) < 40: pause_gewuenscht.emit(); return true
			return false
		spiel.PAUSE:
			if p.distance_to(_ton_mitte()) < 40: ton_gewuenscht.emit()
			elif spiel.mobil() and _schalter(0).has_point(p): neigung_gewuenscht.emit()
			elif spiel.mobil() and _schalter(1).has_point(p): stufe_gewuenscht.emit()
			else: pause_gewuenscht.emit()
		spiel.START:
			if p.distance_to(_ton_mitte()) < 40: ton_gewuenscht.emit()
			elif spiel.mobil() and _schalter(0).has_point(p): neigung_gewuenscht.emit()
			else: start_gewuenscht.emit()
		spiel.ENDE:
			if _seit > 0.9: start_gewuenscht.emit()
	return true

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

func _ringe(p: Vector2, n: int) -> void:
	for i in 3:
		var c := p + Vector2(i * 38, 0)
		if i < n:
			_feld.draw_arc(c, 11, 0, TAU, 40, Color(NACHT, 0.35), 11, true)
			_feld.draw_arc(c, 11, 0, TAU, 40, KNOCHEN, 8, true)
			for k in 4: _feld.draw_arc(c, 11, k * PI / 2 - 0.35, k * PI / 2 + 0.35, 8, GLUT, 8, true)
		else: _feld.draw_arc(c, 11, 0, TAU, 40, Color(NACHT, 0.4), 6, true)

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
			_t("COLORADO", Vector2(m, y), 118, KNOCHEN, true); _t("RAFTING", Vector2(m, y + 88), 118, GLUT, true)
			var a := 0.72 + 0.28 * sin(_seit * 3.2)
			_t("Tippen zum Ablegen", Vector2(m, g.y - r.y - 118), 40, Color(KNOCHEN, a), true)
			_t(_hinweis() + ", hochwischen zum Springen", Vector2(m, g.y - r.y - 76), 26, KNOCHEN, true, false)
			if spiel.mobil(): _zeige_schalter(0, "Lenkung: Neigen" if spiel.lenkung.an else "Lenkung: Daumen")
			if spiel.rekord > 0: _t("Rekord " + zahl(spiel.rekord), Vector2(m, g.y - r.y - 24), 26, GLUT, true)
			_knopf_ton(_ton_mitte())
		spiel.FAHRT, spiel.PAUSE:
			_verlauf(0, r.x + 130, 0.36, 0.0)
			var b := _t(zahl(int(spiel.strecke)), Vector2(24, r.x + 50), 62)
			_t("m", Vector2(30 + b, r.x + 50), 32, KNOCHEN, false, false)
			_t(zahl(int(spiel.punkte)) + " Punkte" + ("  ×2" if spiel.kompass > 0 else ""), Vector2(25, r.x + 82), 27, GOLD if spiel.kompass > 0 else KNOCHEN, false, false)
			if spiel.kombo > 1:
				var kp := 1.0 + 0.25 * maxf(0.0, spiel.kombo_zeit - 3.7) / 0.3
				_t("KOMBO ×%d" % spiel.kombo, Vector2(m, r.x + 150), int(46 * kp), GOLD, true)
				var br: float = 130.0 * spiel.kombo_zeit / 4.0; _feld.draw_line(Vector2(m - br * 0.5, r.x + 166), Vector2(m + br * 0.5, r.x + 166), GOLD, 5.0)
			var pb := _t("%d." % spiel.platz, Vector2(24, g.y - r.y - 24), 96, GOLD if spiel.platz == 1 else KNOCHEN)
			_t("von 6", Vector2(30 + pb, g.y - r.y - 26), 30, KNOCHEN, false, false)
			_ringe(Vector2(39, r.x + 112), spiel.leben)
			if spiel.zustand == spiel.FAHRT:
				var c := _pause_mitte(); _feld.draw_circle(c, 26, Color(NACHT, 0.38), true, -1, true)
				for x in [-7.0, 7.0]: _feld.draw_line(c + Vector2(x, -9), c + Vector2(x, 9), KNOCHEN, 5.0)
				# Schub-Knopf mit Ladering
				c = schub_mitte(); var voll: bool = spiel.ladung >= 1.0; var puls := 1.0 + (0.05 * sin(_seit * 7.0) if voll else 0.0)
				_feld.draw_circle(c, 50 * puls, Color(GLUT, 0.9) if voll or spiel.schub_zeit > 0 else Color(NACHT, 0.45), true, -1, true)
				_feld.draw_arc(c, 52 * puls, 0, TAU, 60, Color(KNOCHEN, 0.28), 6, true)
				_feld.draw_arc(c, 52 * puls, -PI / 2, -PI / 2 + TAU * clampf(spiel.ladung, 0.0, 1.0), 60, KNOCHEN, 6, true)
				_t("SCHUB", c + Vector2(0, 11), 30, NACHT if voll else Color(KNOCHEN, 0.8), true, true, false)
				if spiel.strecke < 60 and _titel_zeit > 3.2: _t(_hinweis() if spiel.strecke < 35 else "Hochwischen: springen", Vector2(m, g.y * 0.52), 34, KNOCHEN, true)
				var kn: float = Fluss.kante(spiel.strecke + 20.0) - spiel.strecke - 20.0
				if kn < 45.0 and not spiel._luft: _t("WASSERFALL", Vector2(m, g.y * 0.36), 52, Color(GOLD, 0.65 + 0.35 * sin(_seit * 14.0)), true)
				if spiel._luft and spiel.rollen < 2 and spiel.stuerze > 0 and spiel._rolle <= 0: _t("Seitlich: Fassrolle   Hoch: Salto", Vector2(m, g.y * 0.58), 32, KNOCHEN, true)
			if _titel_zeit < 3.0:
				var a := smoothstep(0.0, 0.3, _titel_zeit) * smoothstep(3.0, 2.4, _titel_zeit)
				_t(_titel, Vector2(m, g.y * 0.27), 66, Color(KNOCHEN, a), true); _t(_unter, Vector2(m, g.y * 0.27 + 38), 30, Color(KNOCHEN, a), true, false)
			for i in (_texte.size() if spiel.zustand == spiel.FAHRT else 0):
				var t = _texte[i]; var a: float = 1.0 - smoothstep(0.7, 1.2, t[2])
				_t(t[0], Vector2(m, g.y * 0.50 - t[2] * 46 - (_texte.size() - 1 - i) * 44), 42, Color(t[1], a), true)
			if spiel.zustand == spiel.PAUSE:
				_feld.draw_rect(Rect2(Vector2.ZERO, g), Color(NACHT, 0.55)); _t("PAUSE", Vector2(m, g.y * 0.44), 96, KNOCHEN, true); _t("Tippen zum Weiterfahren", Vector2(m, g.y * 0.44 + 50), 32, KNOCHEN, true, false)
				if spiel.mobil(): _zeige_schalter(0, "Lenkung: Neigen" if spiel.lenkung.an else "Lenkung: Daumen"); _zeige_schalter(1, "Empfindlichkeit: " + Lenkung.NAMEN[spiel.lenkung.stufe])
				_knopf_ton(_ton_mitte())
		spiel.ENDE:
			_feld.draw_rect(Rect2(Vector2.ZERO, g), Color(NACHT, 0.62 * smoothstep(0.0, 0.6, _seit)))
			var y := g.y * 0.27
			_t("GEKENTERT", Vector2(m, y), 100, KNOCHEN, true)
			_t(zahl(spiel.ergebnis), Vector2(m, y + 150), 132, GLUT, true)
			_t("Neuer Rekord!" if spiel.neuer_rekord else "Rekord " + zahl(spiel.rekord), Vector2(m, y + 194), 32, KNOCHEN, true, false)
			_t("Punkte", Vector2(m, y + 46), 28, KNOCHEN, true, false)
			var z := [["Strecke", zahl(int(spiel.strecke)) + " m"], ["Platz", "%d. von 6" % spiel.platz], ["Überholt", str(spiel.ueberholt)], ["Wasserfälle", str(spiel.stuerze)], ["Slalomtore", str(spiel.tore)], ["Rollen und Saltos", str(spiel.rollen + spiel.saltos)]]
			for i in z.size():
				var yy := y + 266 + i * 44
				_t(z[i][0], Vector2(m - 140, yy), 30, KNOCHEN, false, false)
				var w := _fett.get_string_size(z[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x; _t(z[i][1], Vector2(m + 140 - w, yy), 30)
			if _seit > 0.9: _t("Tippen für neue Fahrt", Vector2(m, g.y - r.y - 110), 40, Color(KNOCHEN, 0.72 + 0.28 * sin(_seit * 3.2)), true)
