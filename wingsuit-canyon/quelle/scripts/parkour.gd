class_name Parkour
extends RefCounted
## Baut aus der Aufgabenfolge eines Levels die Strecke: Hindernisse, Ringe, Kontrollpunkte und eine freie Bahn.

const HERZEN := 3
var nr := 0
var level: Dictionary
var dinge := []       ## nach s sortiert: {art, s, x, h, r, ...}
var bahn := []        ## [s, Vector2(x, h)]
var ringe := 0        ## so viele Ringe und Löcher gibt es
var ziel := 0.0
var _r := RandomNumberGenerator.new()
var _c: Canyon
var _s := 0.0; var _p := Vector2.ZERO; var _seite := 1.0

func bahn_bei(s: float) -> Vector2:
	var a := 0; var b := bahn.size() - 1
	if s <= bahn[0][0]: return bahn[0][1]
	if s >= bahn[b][0]: return bahn[b][1]
	while b - a > 1:
		var m := (a + b) / 2
		if bahn[m][0] <= s: a = m
		else: b = m
	return (bahn[a][1] as Vector2).lerp(bahn[b][1], smoothstep(bahn[a][0], bahn[b][0], s))

func _ding(art: String, s: float, x: float, h: float, r := 1.0, mehr := {}) -> Dictionary:
	var d := {art = art, s = s, x = x, h = h, r = r, weg = false, takt = _r.randf() * TAU, x0 = x, h0 = h}; d.merge(mehr, true); dinge.append(d); return d

func _grenze(s: float, h: float, seite: float) -> float: return Fluss.breite(s) + _c.abstand(s, h, seite)

## Hält einen Bahnpunkt von Wänden, Boden und Decke fern
func _frei(s: float, p: Vector2, luft: float) -> Vector2:
	var h: Array = _c.karte.h; p.y = clampf(p.y, h[0], h[1]); p.y = maxf(p.y, _c.boden(s, p.x) + 6.0)
	if _c._art == "hoehle": p.y = minf(p.y, _c.decke(s) - 7.5)
	if _c._art == "himmel": p.x = clampf(p.x, -20.0, 20.0); return p
	var li := 99.0; var re := 99.0
	for u in [-5.0, 0.0, 5.0]:
		for v in [-2.0, 2.0]: li = minf(li, _grenze(s + u, p.y + v, -1.0)); re = minf(re, _grenze(s + u, p.y + v, 1.0))
	if li + re < luft * 2.0: p.x = (re - li) * 0.5
	else: p.x = clampf(p.x, luft - li, re - luft)
	return p

func _weiter(ds: float, streu: float, luft: float) -> void:
	var s0 := _s; var p0 := _p; _s += ds
	_p.x += _seite * _r.randf_range(0.35, 1.0) * streu; _p.y += _r.randf_range(-1.0, 0.8) * streu * 0.8
	_p.x = clampf(_p.x, p0.x - ds * 0.27, p0.x + ds * 0.27); _p.y = clampf(_p.y, p0.y - ds * 0.34, p0.y + ds * 0.17); _p = _frei(_s, _p, luft); _seite = -_seite if _r.randf() < 0.7 else _seite
	for i in [0.33, 0.66]: var si := lerpf(s0, _s, i); bahn.append([si, _frei(si, p0.lerp(_p, smoothstep(0.0, 1.0, i)), 4.2)])
	bahn.append([_s, _p])

func _ring(s: float, wander := false) -> void:
	var p := bahn_bei(s) if s < _s else _p; var d := _ding("pring", s, p.x, p.y, level.ring); ringe += 1; d.nr = ringe
	if wander: d.wx = _r.randf_range(2.5, 4.5) * (1.0 if _r.randf() < 0.65 else 0.0); d.wy = 0.0 if d.wx > 0.0 else 3.2; d.tempo = _r.randf_range(0.9, 1.3)

func baue(n: int, c: Canyon) -> void:
	nr = n; level = Karten.LEVEL[n]; _beginne(c, 60.0, 4100 + n * 131, n / 9.0); _weiter(80.0, 2.0, 6.0)
	for a in (level.folge as String).split(" "): _aufgabe(a)
	_weiter(70.0, 3.0, 6.0); ziel = _s; _ding("ziel", _s, _p.x, _p.y, 9.0); bahn.append([_s + 200.0, _p]); _ordne()

## Baut eine Welt ab s0 mit zufälliger Folge aus dem Vorrat, am Ende steht das Portal
func baue_welt(l: Dictionary, vorrat: Array, c: Canyon, s0: float, laenge: float, anlauf: float, hart_: float, saat: int) -> void:
	level = l; _beginne(c, s0, saat, hart_); _weiter(anlauf, 2.0, 6.0); var ende := s0 + laenge; var letzte := ""
	while _s < ende - float(level.abst) * 1.1 - 80.0:
		var a: String = vorrat[_r.randi() % vorrat.size()]
		if a == letzte and a != "ring": continue
		letzte = a; _aufgabe(a)
	_weiter(ende - _s, 4.0, 7.0); ziel = _s; _ding("portal", _s, _p.x, _p.y, 9.0); bahn.append([_s + 200.0, _p]); _ordne()

func _ordne() -> void: dinge.sort_custom(func(a, b): return a.s < b.s)

var _hart := 0.0; var _streu := 6.0
func _beginne(c: Canyon, s0: float, saat: int, hart_: float) -> void:
	_c = c; _r.seed = saat; dinge.clear(); bahn.clear(); ringe = 0; _seite = 1.0; _s = s0; _hart = hart_; _streu = lerpf(6.0, 13.0, hart_)
	var h: Array = c.karte.h; _p = Vector2(0, lerpf(h[0], h[1], 0.75)); bahn.append([_s, _p])

func _aufgabe(a: String) -> void:
	var hart := _hart; var streu := _streu; var abst: float = level.abst; var se := 1.0
	var luft: float = {tor = 5.0, schieber = 7.0, rotor = 6.0, pendel = 5.5, laser = 4.5, laser2 = 4.5}.get(a, 5.0)
	_weiter(abst * _r.randf_range(0.92, 1.08), streu, luft); se = -signf(_p.x) if absf(_p.x) > 1.0 else (1.0 if _r.randf() < 0.5 else -1.0); var ring := true; var rs := _s
	match a:
		"ring": pass
		"k": _ding("kontrolle", _s, _p.x, _p.y, 7.0); ring = false
		"nadel", "nadel2":
			for i in (2 if a == "nadel2" else 1):
				var r := _r.randf_range(2.0, 3.2) * (1.5 if level.karte == "wald" else 1.0); _ding("nadel", _s + i * 12.0, _p.x + se * (r * 1.35 + level.ring * 0.75 + 0.8), _p.y + _r.randf_range(9.0, 24.0), r); se = -se
			if a == "nadel2": rs = _s + 6.0; bahn.append([_s + 14.0, _frei(_s + 14.0, _p, 4.2)]); _s += 14.0; _p = bahn[-1][1]
		"stein":   # Tropfstein vom Boden, dazu einer von der Decke
			var r := _r.randf_range(1.5, 2.2); _ding("nadel", _s, _p.x + se * (r * 1.35 + level.ring * 0.75 + 0.8), _p.y + 5.0, r)
		"zapfen", "zapfen2":
			for i in (2 if a == "zapfen2" else 1):
				var r := _r.randf_range(1.5, 2.3); _ding("zapfen", _s + i * 11.0, _p.x + se * (r * 1.3 + level.ring * 0.75 + 0.6), _p.y - _r.randf_range(2.0, 6.0), r); se = -se
			_ding("zapfen", _s - 9.0, _p.x + se * 2.0, _p.y + level.ring + 2.6, 1.6)
			if a == "zapfen2": rs = _s + 5.5; bahn.append([_s + 13.0, _frei(_s + 13.0, _p, 4.2)]); _s += 13.0; _p = bahn[-1][1]
		"bruecke": _ding("bruecke", _s, 0.0, _p.y + level.ring + 3.6 if _p.y < 27.0 else _p.y - level.ring - 9.5)
		"seil": _ding("seil", _s, 0.0, _p.y + level.ring + 1.6)
		"steg": _ding("steg", _s, 0.0, _p.y + (level.ring + 2.9) * (1.0 if _p.y < 24.0 else -1.0))
		"tor":
			var i := 0 if level.ring > 4.7 else 1 if level.ring > 3.9 else 2; ringe += 1; _ding("tor", _s, _p.x, _p.y, [6.6, 5.5, 4.5][i]).nr = ringe; ring = false
		"kondor": for i in 3: _ding("kondor", _s + 4.0 + i * 6.0, _p.x + se * (4.6 + i * 2.2), _p.y + _r.randf_range(-3.0, 3.0))
		"drohne": for i in 3: _ding("drohne", _s + i * 9.0, _p.x + se * (3.0 + i * 1.5), _p.y + _r.randf_range(-3.0, 3.0), 1.0, {wx = 4.0, tempo = 1.2 + 0.2 * i})
		"ballon": _ding("ballon", _s, _p.x + se * (level.ring + 5.4), _p.y)
		"pendel": _ding("pendel", _s, _p.x, _p.y, 1.9, {tempo = lerpf(1.25, 1.75, hart)}); rs = _s + 7.0
		"rotor": _ding("rotor", _s, _p.x - se * 7.5, _p.y, 15.0, {tempo = lerpf(0.40, 0.85, hart) * se, arme = 2 if hart < 1.0 else 3}); rs = _s + 7.0
		"schieber": _ding("schieber", _s, _p.x, _p.y, lerpf(6.5, 5.2, hart), {tempo = lerpf(0.60, 1.30, hart)}); rs = _s + 8.0
		"laser", "laser2":
			for i in (2 if a == "laser2" else 1): _ding("laser", _s + i * 12.0, _p.x, _p.y, 5.5, {tempo = lerpf(1.0, 1.5, hart), hoch = (i == 1) != (_r.randf() < 0.5)})
			rs = _s + (6.0 if a == "laser2" else 5.0)
			if a == "laser2": bahn.append([_s + 13.0, _frei(_s + 13.0, _p, 4.2)]); _s += 13.0; _p = bahn[-1][1]
		"fontaene", "fontaene2":
			for i in (2 if a == "fontaene2" else 1): _ding("fontaene", _s + i * 13.0, _p.x + (se * 3.9 if i == 0 else -se * 3.8), 0.0, 2.3, {tempo = lerpf(1.45, 1.8, hart), takt = i * PI * 0.9 + _r.randf()})
			rs = _s + 6.5
			if a == "fontaene2": bahn.append([_s + 14.0, _frei(_s + 14.0, _p, 4.2)]); _s += 14.0; _p = bahn[-1][1]
		"insel", "insel2":
			for i in (2 if a == "insel2" else 1):
				var r := _r.randf_range(6.0, 9.5); var unten := _r.randf() < 0.45
				if unten: _ding("insel", _s + i * 15.0, _p.x + se * 3.0, _p.y - level.ring - 2.4, r)   # darüber hinweg
				else: _ding("insel", _s + i * 15.0, _p.x + se * (r + level.ring + 0.6), _p.y + 4.0, r)
				se = -se
			if a == "insel2": rs = _s + 7.5; bahn.append([_s + 17.0, _frei(_s + 17.0, _p, 4.2)]); _s += 17.0; _p = bahn[-1][1]
		"wind": _ding("wind", _s - 30.0, _p.x, _p.y, 1.0, {kraft = se * lerpf(9.0, 13.0, hart), lang = 60.0})
	if ring: _ring(rs, a in ["ring", "wind"] and _r.randf() < level.wander * 1.6)

## Zeit für den dritten Stern: fast ohne Bremsen und mit gutem Schub
func zielzeit() -> float: return roundf((ziel - 60.0) / float(level.tempo) * (1.0 + 0.10 * nr / 9.0))
