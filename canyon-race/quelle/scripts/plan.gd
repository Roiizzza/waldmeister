class_name Plan
extends RefCounted
## Legt für ein Rennen alle Hindernisse fest und dazu eine Bahn, die immer frei ist.

const NAMEN := ["Erste Spur", "Heiße Luft", "Staubteufel", "Dämmerung", "Nachtwolf"]
const TOR_RADIUS := [6.6, 5.5, 4.6]
var dinge := []             ## {art, s, x, h, r}
var bahn := []              ## [s, Vector2(x, h)], x ab Kurs.weg, h über der Fahrbahn bzw. über Kurs.glatt im Flug
var _r := RandomNumberGenerator.new()
var _welt: Welt

func _ding(art: String, s: float, x: float, h := 0.0, r := 1.0) -> void: dinge.append({art = art, s = s, x = x, h = h, r = r, weg = false, takt = _r.randf() * TAU})

func baue(nr: int, welt: Welt) -> void:
	_welt = welt; _r.seed = 1000 + nr * 77; var hart := nr / 4.0
	Kurs.phase = [0.0, 1.9, 4.1, 2.7, 5.3][nr]; Kurs.luecken = []; dinge.clear(); bahn.clear()
	_wueste(hart); _pfad(hart); _flug(hart); _fluss(hart)
	dinge.sort_custom(func(a, b): return a.s < b.s)

func bahn_bei(s: float) -> Vector2:
	var a := 0; var b := bahn.size() - 1
	if s <= bahn[0][0]: return bahn[0][1]
	if s >= bahn[b][0]: return bahn[b][1]
	while b - a > 1:
		var m := (a + b) / 2
		if bahn[m][0] <= s: a = m
		else: b = m
	return (bahn[a][1] as Vector2).lerp(bahn[b][1], smoothstep(bahn[a][0], bahn[b][0], s))

func _wueste(hart: float) -> void:
	var x := 0.0; var s := 150.0; bahn.append([0.0, Vector2.ZERO]); bahn.append([110.0, Vector2.ZERO])
	while s < Kurs.AUTO_ENDE - 130.0:
		x = clampf(x + _r.randf_range(-1, 1) * lerpf(5.0, 6.5, hart), -3.9, 3.9); bahn.append([s, Vector2(x, 0)]); var w := _r.randf(); var se := -1.0 if x > 0 else 1.0
		if w < 0.62:
			for i in 1 + int(_r.randf() < 0.45 + 0.4 * hart):
				var r := _r.randf_range(0.8, 1.35); _ding("fels", s + i * 7.0, x + se * (r + 1.95 + _r.randf() * 1.6), 0.0, r); se = -se
		elif w < 0.78:
			for i in 3: _ding("fass", s + i * 2.0, x + se * (2.3 + i * 0.9))
		elif w < 0.90: _ding("rampe", s, x); _ding("nitro", s + 24.0, x, 2.2)
		else: _ding("kaktus", s, x + se * 2.7)
		if _r.randf() < 0.24: _ding("nitro", s - 14.0, bahn_bei(s - 14.0).x + (0.0 if _r.randf() < 0.5 else -se * 1.5), 0.0)
		s += lerpf(39.0, 30.0, hart) + _r.randf_range(-3.0, 6.0)
	bahn.append([Kurs.AUTO_ENDE - 70.0, Vector2(-1.0, 0)])

func _pfad(hart: float) -> void:
	var s := Kurs.AUTO_ENDE + 75.0; var x := 0.0; bahn.append([Kurs.AUTO_ENDE - 14.0, Vector2(-3.2, 0)]); bahn.append([Kurs.AUTO_ENDE - 7.0, Vector2(0.6, 0)]); bahn.append([Kurs.AUTO_ENDE + 30.0, Vector2.ZERO])
	while s < Kurs.RAD_ENDE - 80.0:
		var w := _r.randf()
		if w < 0.50: x = (0.68 if _r.randf() < 0.5 else -0.62); _ding("brocken", s, -x * 1.05 - 0.05, 0.0, _r.randf_range(0.42, 0.55))
		elif w < 0.72: x = _r.randf_range(-0.3, 0.3); _ding("stamm", s, 0.0, 0.0, 0.24)
		else:
			x = 0.15; var l := _r.randf_range(4.0, lerpf(5.5, 7.5, hart)); Kurs.luecken.append([s, l]); _ding("schild", s - 11.0, 1.9)
		bahn.append([s - 4.0, Vector2(x, 0)]); bahn.append([s + 3.0, Vector2(x, 0)])
		if _r.randf() < 0.22: _ding("nitro", s + 11.0, -0.75 if _r.randf() < 0.5 else 0.7)
		s += lerpf(29.0, 21.0, hart) + _r.randf_range(-2.0, 5.0)
	bahn.append([Kurs.RAD_ENDE - 60.0, Vector2.ZERO]); bahn.append([Kurs.RAD_ENDE, Vector2.ZERO])

func _grenze(s: float, h: float, seite: float) -> float:   # Wandabstand ab Kurs.weg
	return Kurs.breite(s) + _welt.abstand(s, h, seite) - Kurs.versatz(s) * seite

func _flug(hart: float) -> void:
	var p := Vector2(-6.0, 34.0); bahn.append([Kurs.RAD_ENDE + 70.0, Vector2(-5.0, 40.0)]); bahn.append([Kurs.RAD_ENDE + 170.0, p]); var s := Kurs.RAD_ENDE + 250.0; var tor_ab := s + 90.0
	while s < Kurs.FLUG_ENDE - 190.0:
		var sa: float = bahn[-1][0]; var va: Vector2 = bahn[-1][1]; var tor := s > tor_ab and _r.randf() < lerpf(0.34, 0.5, hart)
		p.y = clampf(p.y + _r.randf_range(-1, 1) * 14.0, 11.0, 36.0); p.x += _r.randf_range(-1, 1) * lerpf(11.0, 14.0, hart)
		# Bodenring kurz vor einer Wasserfallkante
		var kante := Kurs.AUTO_ENDE + floorf((s - Kurs.AUTO_ENDE) / Kurs.BECKEN) * Kurs.BECKEN; var br := kante - _r.randf_range(3.0, 22.0); var tief := false
		if br > sa + 18.0 and br < s - 16.0 and _r.randf() < 0.75:
			tief = true; var bx := clampf(va.x + _r.randf_range(-1, 1) * minf(6.0, (br - sa) * 0.2), -Kurs.breite(br) - 4.0, Kurs.breite(br) + 4.0); bx = clampf(bx, va.x - (br - sa) * 0.3, va.x + (br - sa) * 0.3)
			var t := Vector2(bx, maxf(_welt.boden(br, bx + Kurs.versatz(br)) + lerpf(6.2, 5.0, hart), va.y - (br - sa) * 0.42)); _setze(sa, va, br, t, 5.2); bahn.append([br, t]); _ding("ring", br, t.x, t.y, 1.0); sa = br; va = t
		p.y = minf(p.y, va.y + (s - sa) * 0.20); p.x = clampf(p.x, va.x - (s - sa) * 0.27, va.x + (s - sa) * 0.27)
		p.x = clampf(p.x, 4.9 - _grenze(s, p.y, -1.0), _grenze(s, p.y, 1.0) - 4.9); _setze(sa, va, s, p, 5.2 if tief else 7.0); bahn.append([s, p])
		var w := _r.randf(); var se := -1.0 if p.x > 0 else 1.0
		if tor: tor_ab = s + 210.0; _ding("tor", s, p.x, p.y, TOR_RADIUS[mini(2, int(hart * 2.0) + int(s > 4100.0))])
		elif w < 0.42:
			for i in 1 + int(_r.randf() < 0.5 + 0.4 * hart): var r := _r.randf_range(1.8, 2.8); _ding("nadel", s + i * 9.0, p.x + se * (r * 1.3 + 3.4 + _r.randf() * 3.0), p.y + _r.randf_range(4.0, 26.0), r); se = -se
		elif w < 0.58: _ding("bruecke", s, 0.0, p.y + 8.0 if p.y < 28.0 else p.y - 14.0)
		elif w < 0.70: _ding("seil", s, 0.0, p.y + 6.5 if p.y < 32.0 else p.y - 4.5)
		elif w < 0.86:
			for i in 3: _ding("kondor", s + i * 6.0, p.x + se * (5.5 + i * 2.5), p.y + _r.randf_range(-3.0, 4.0))
		if not tief and _r.randf() < 0.35: var b := bahn_bei(s - 24.0); _ding("ring", s - 24.0, b.x, b.y, 0.0)
		if _r.randf() < 0.16: var b := bahn_bei(s - 34.0); _ding("nitro", s - 34.0, b.x, b.y)
		s += lerpf(66.0, 55.0, hart) + _r.randf_range(-4.0, 6.0)
	bahn.append([Kurs.FLUG_ENDE - 80.0, Vector2(0, 24)]); bahn.append([Kurs.FLUG_ENDE + 10.0, Vector2(0, 22)])

## Zwischenpunkte, damit die Bahn überall Abstand zu Wand und Boden hält
func _setze(sa: float, va: Vector2, s: float, p: Vector2, frei: float) -> void:
	for i in [0.33, 0.66]:
		var si := lerpf(sa, s, i); var b := va.lerp(p, smoothstep(0.0, 1.0, i)); var li := 99.0; var re := 99.0
		for u in [-5.0, 0.0, 5.0]: li = minf(li, _grenze(si + u, b.y, -1.0)); re = minf(re, _grenze(si + u, b.y, 1.0))
		b.x = clampf(b.x, 5.0 - li, re - 5.0); b.y = maxf(b.y, _welt.boden(si, b.x + Kurs.versatz(si)) + frei); bahn.append([si, b])

func _fluss(hart: float) -> void:
	var x := 0.0; bahn.append([Kurs.STEG - 6.0, Vector2(0, 0)]); bahn.append([Kurs.STEG + 45.0, Vector2.ZERO]); var s := Kurs.STEG + 78.0
	while s < Kurs.ZIEL - 45.0:
		var b := Kurs.breite(s); var kn := Kurs.kante(s - 34.0); x = clampf(x + _r.randf_range(-1, 1) * lerpf(4.6, 6.0, hart), -b + 1.7, b - 1.7)
		if s > kn - 9.0 and s < kn + 34.0: x = (bahn[-1][1] as Vector2).x; bahn.append([s, Vector2(x, 0)]); s += 12.0; continue
		bahn.append([s, Vector2(x, 0)]); var w := _r.randf(); var se := -1.0 if x > 0 else 1.0
		if w < 0.56:
			for i in 1 + int(_r.randf() < 0.6 + 0.35 * hart) + int(_r.randf() < 0.2 + 0.4 * hart):
				var r := _r.randf_range(0.85, 1.35); var platz := b - 0.3 - (x * se + r + 1.45)
				if platz > 0: _ding("flussfels", s + (i / 2) * 3.0, x + se * (r + 1.45 + _r.randf() * minf(platz, 3.5)), 0.0, r)
				se = -se
		elif w < 0.70: _ding("treibholz", s, clampf(x + se * _r.randf_range(3.9, 4.8), -b + 1, b - 1))
		elif w < 0.82: _ding("strudel", s, clampf(x + se * _r.randf_range(4.1, 5.0), -b + 1.4, b - 1.4), 0.0, 2.2)
		elif w < 0.93: _ding("slalom", s, x)
		else: _ding("welle", s, x)
		if _r.randf() < 0.24: var n := bahn_bei(s - 8.0); _ding("nitro", s - 8.0, n.x)
		s += lerpf(16.5, 13.0, hart) + _r.randf_range(-1.0, 2.5)
	bahn.append([Kurs.ZIEL + 200.0, Vector2.ZERO])
