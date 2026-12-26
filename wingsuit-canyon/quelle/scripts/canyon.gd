class_name Canyon
extends Node3D
## Baut die Schlucht Stück für Stück im Hintergrund-Thread, während das Floß fährt.

const LAENGE := 64.0
var VORAUS := 7
const SPALTEN := 34
const WAND := 48

var mat_fels: ShaderMaterial
var mat_stein: ShaderMaterial
var mat_wasser: ShaderMaterial
var mat_blatt: ShaderMaterial
var mat_lava: ShaderMaterial
var mat_wolke: ShaderMaterial
var mat_haus: ShaderMaterial
var mat_deko := {}   # Name -> Material
var netz_deko := {}  # Name -> Netz
var inseln: Array[ArrayMesh] = []
var karte: Dictionary = Karten.KARTEN.canyon
var _art := "schlucht"; var _weit := 0.0; var _hoch := 1.0; var _decke := 27.0
var halte_ab := INF   ## Gelände ab dieser Strecke bleibt für die Rückkehr zum Kontrollpunkt stehen
var eile := false     ## beim Weltwechsel: mehr Rechenzeit je Bild
var bloecke: Array[ArrayMesh] = []
var busch: ArrayMesh
var dunst: QuadMesh
var mat_dunst: Material
var _stuecke := {}   # Index -> Node3D
var _arbeit := {}    # Index -> [task_id, Ergebnis]
signal _takt
var _faden := OS.has_feature("threads")  # im Browser gibt es keine Threads: dann in Scheiben über mehrere Bilder rechnen
var _frist := 0
var _schritte: Array = []   # offene Einbauschritte, je Bild wird einer erledigt
var _n1 := FastNoiseLite.new()
var _n2 := FastNoiseLite.new()
var _zell := FastNoiseLite.new()

func _init() -> void:
	_n1.seed = 11; _n1.frequency = 1.0; _n1.fractal_octaves = 3
	_n2.seed = 23; _n2.frequency = 1.0; _n2.fractal_octaves = 2
	_zell.seed = 5; _zell.noise_type = FastNoiseLite.TYPE_CELLULAR; _zell.frequency = 1.0
	_zell.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE; _zell.fractal_type = FastNoiseLite.FRACTAL_NONE

func _exit_tree() -> void:
	if _faden:
		for k in _arbeit: WorkerThreadPool.wait_for_task_completion(_arbeit[k][0])

## Wechselt die Karte: altes Gelände weg, Farben und Formen neu
func setze_karte(k: Dictionary) -> void:
	leere(); karte = k; _art = k.art; _weit = k.weit; _hoch = k.hoch; _decke = k.get("decke", 27.0)
	Fluss.gefaelle = k.gefaelle; Fluss.kurven = k.get("kurven", 1.0); RenderingServer.global_shader_parameter_set("gefaelle", Fluss.gefaelle)
	var sch: Texture2D = load("res://assets/schichten.png") if not k.has("schichten") else Karten.verlauf(k.schichten)
	for m in [mat_fels, mat_stein]:
		m.set_shader_parameter("schichten", sch); m.set_shader_parameter("schicht_laenge", k.get("schicht_laenge", 46.0)); m.set_shader_parameter("flach_ab", k.get("flach_ab", 0.74))
		for q in ["flach_a", "flach_b", "ritze"]: m.set_shader_parameter(q, k[q])
		for q in ["moos", "quader", "glut", "glatt"]: m.set_shader_parameter(q, k.get(q, 0.0) if m == mat_fels or q != "quader" else 0.0)
		m.set_shader_parameter("moos_farbe", k.get("moos_farbe", Color(0.25, 0.42, 0.12))); m.set_shader_parameter("helligkeit", k.get("hell", 1.0) * (1.45 if m == mat_stein and not k.has("schichten") else 1.0))
	mat_wasser.set_shader_parameter("tief", k.get("tief", Color(0.02, 0.17, 0.16))); mat_wasser.set_shader_parameter("mittel", k.get("mittel", Color(0.07, 0.36, 0.31)))
	mat_wasser.set_shader_parameter("grund_a", k.get("grund_a", Color(0.620, 0.485, 0.368))); mat_wasser.set_shader_parameter("grund_b", k.get("grund_b", Color(0.832, 0.701, 0.557)))
	mat_haus.set_shader_parameter("nacht", k.get("nacht", 0.0))

func leere() -> void:
	if not _arbeit.is_empty():
		if _faden:
			for k in _arbeit: WorkerThreadPool.wait_for_task_completion(_arbeit[k][0])
		else: _frist = 1 << 60; _takt.emit()
		_arbeit.clear()
	_schritte.clear()
	for k in _stuecke: _stuecke[k].queue_free()
	_stuecke.clear(); halte_ab = INF

## Stehen die nächsten n Stücke ab s fertig da?
func bereit(s: float, n: int) -> bool:
	var i0 := maxi(-1, int(floor((s - 30.0) / LAENGE)))
	for i in range(i0, i0 + n): if not _stuecke.has(i): return false
	return _schritte.is_empty()

func aktualisiere(s: float, sofort := false) -> void:
	var i0 := maxi(-1, int(floor((s - 30.0) / LAENGE)))
	var begonnen := false
	for i in range(i0, i0 + VORAUS):
		if not _stuecke.has(i) and not _arbeit.has(i):
			if not _faden and not sofort and not _arbeit.is_empty(): break  # ein Stück nach dem anderen
			var e := [0, {}]
			_arbeit[i] = e
			_frist = (1 << 60) if sofort else Time.get_ticks_usec() + (14000 if eile else 1500)
			if _faden: e[0] = WorkerThreadPool.add_task(func(): e[1] = await _berechne(i, false))
			else: _rechne(i, e, not sofort); begonnen = true
	if not _faden and not _arbeit.is_empty() and (sofort or not begonnen):   # höchstens eine Rechenscheibe je Bild
		_frist = (1 << 60) if sofort else Time.get_ticks_usec() + (14000 if eile else 1500)
		_takt.emit()
	if eile:
		for f in _schritte: if _stuecke.has(f[0]): f[1].call()
		_schritte.clear()
	if not _schritte.is_empty():
		if not sofort:
			var q: Array = _schritte.pop_front()
			if _stuecke.has(q[0]): q[1].call()   # das Stück kann inzwischen wieder weg sein
			return
	var fertig := 0
	for i in _arbeit.keys():
		var e = _arbeit[i]
		if sofort or (fertig == 0 and _bereit(e)):
			if _faden: WorkerThreadPool.wait_for_task_completion(e[0])
			_arbeit.erase(i); fertig += 1
			_stuecke[i] = _setze(i, e[1])
	if sofort:
		for f in _schritte: if _stuecke.has(f[0]): f[1].call()
		_schritte.clear()
	for i in _stuecke.keys():
		if (i < i0 and (i + 1) * LAENGE < halte_ab - 40.0) or i > i0 + VORAUS + 7:
			_stuecke[i].queue_free(); _stuecke.erase(i)

## Waagrechter Abstand der Felswand vom Ufer, h = Höhe über Fluss.glatt(s). Netz und Kollision nutzen dieselbe Formel.
func abstand(s: float, h: float, seite: float) -> float:
	var o := seite * 500.0; var k := h + 32.0
	match _art:
		"himmel": return 60.0
		"stadt":
			var hs := haus(floori(s / HAUS), seite)
			if h > hs.y: return 60.0
			var sc := (floorf(s / HAUS) + 0.5) * HAUS; var st := Fluss.steigung(sc)
			return maxf(0.8, seite * (Fluss.mitte(sc) + st * (s - sc) + seite * (Fluss.breite(sc) + hs.x) * sqrt(1.0 + st * st) - Fluss.mitte(s)) - Fluss.breite(s))
		"mauer":   # Pfeiler, Nischen und nach oben zurückspringende Stufen
			var q := fposmod(s, 21.0); var pf := smoothstep(5.6, 6.2, q) * smoothstep(21.0, 20.4, q)
			return _weit + 2.0 * pf + 0.35 * _zell.get_noise_2d(s * 0.2, k * 0.2 + o) + 2.6 * floorf(maxf(0.0, h - Fluss.pegel(s) + Fluss.glatt(s) - 16.0) / 15.0) + (0.9 if fposmod(h, 15.0) > 13.6 else 0.0)
		"hoehle":
			var p := Fluss.pegel(s) - Fluss.glatt(s) + 3.0; var t := clampf((h - p) / maxf(decke(s) - p, 1.0), 0.0, 1.0); var w := Fluss.breite(s)
			var b := (w + _weit + 5.0 * _n1.get_noise_2d(s * 0.013, o)) * pow(1.0 - t * t, 0.42)
			b += (1.8 * _n1.get_noise_2d(s * 0.04, k * 0.05 + o) + 1.3 * _zell.get_noise_2d(s * 0.12, k * 0.1 + o)) * (1.0 - t * t)
			return b - w
	var d := 5.5 + 6.5 * _n1.get_noise_2d(s * 0.009, o)
	d += k * 0.085 + 3.2 * smoothstep(20.0, 25.0, k) + 4.0 * smoothstep(47.0, 52.0, k) + 5.0 * smoothstep(76.0, 81.0, k) + 5.0 * smoothstep(103.0, 109.0, k)
	d += 7.5 * _n1.get_noise_2d(s * 0.017, o + 90.0 + k * 0.010)
	d += 1.9 * _zell.get_noise_2d(s * 0.085 + _n1.get_noise_1d(k * 0.06) * 0.5, k * 0.065 + o) + 0.7 * _zell.get_noise_2d(s * 0.23, k * 0.19 + o + 77.0)
	d += 3.4 * smoothstep(0.06, 0.0, absf(_n2.get_noise_2d(s * 0.045, o + k * 0.008)))
	return maxf(d * Fluss.enge(s) + _weit, 0.8)

## Höhe der Höhlendecke über Fluss.glatt(s); draußen unendlich
func decke(s: float) -> float:
	return _decke + 4.0 * _n2.get_noise_2d(s * 0.01, 77.0) if _art == "hoehle" else INF

const HAUS := 32.0
## Hausreihe: x = Abstand der Front vom Ufer, y = Höhe
func haus(i: int, seite: float) -> Vector2:
	var a := absf(fmod(sin(i * 127.1 + seite * 311.7) * 43758.5, 1.0)); var b := absf(fmod(sin(i * 269.5 + seite * 183.3) * 24634.6, 1.0))
	return Vector2(_weit + 4.5 * a, lerpf(40.0, 92.0, b * b) * _hoch)

func rand_hoehe(s: float, seite: float) -> float:
	if _art == "hoehle": return decke(s)
	if _art == "mauer": return 46.0 + 9.0 * float(fposmod(s, 84.0) < 21.0)
	var o := seite * 500.0
	return _hoch * maxf(74.0 + 34.0 * _n2.get_noise_2d(s * 0.007, o + 50.0) + 9.0 * _zell.get_noise_2d(s * 0.03, o), 50.0)

## Bodenhöhe über Fluss.glatt(s) am Ort x (x ab Flussmitte)
func boden(s: float, x: float) -> float:
	if _art == "himmel": return -2.0
	var p := Fluss.pegel(s) - Fluss.glatt(s); var a := absf(x) - Fluss.breite(s)
	if a <= 0.0: return p
	if _art == "stadt": return p + 1.0
	var d := abstand(s, p + 3.0, signf(x)); return p + 3.0 * pow(clampf(a / d, 0.0, 1.0), 1.4)

func _bereit(e: Array) -> bool:
	return WorkerThreadPool.is_task_completed(e[0]) if _faden else not e[1].is_empty()

func _rechne(i: int, e: Array, scheibe: bool) -> void:
	e[1] = await _berechne(i, scheibe)

func _berechne(index: int, scheibe: bool) -> Dictionary:
	var aus := {}
	var s0 := index * LAENGE
	var zeilen := 6 + WAND + 3; var waende := not (_art in ["stadt", "himmel"]); var tunnel := _art == "hoehle"
	if _art == "stadt": _berechne_stadt(index, aus)
	for seite in ([-1.0, 1.0] if waende else []):
		var v := PackedVector3Array(); var f := PackedColorArray(); var ix := PackedInt32Array()
		var tiefe := PackedFloat32Array()
		var breit := SPALTEN + 3
		for c in breit:
			if scheibe and Time.get_ticks_usec() > _frist: await _takt
			var s := s0 + (c - 1) * LAENGE / SPALTEN
			var m := Fluss.mitte(s); var w := Fluss.breite(s); var g := Fluss.glatt(s); var p := Fluss.pegel(s) - g
			var hf := p + 3.0; var strand := abstand(s, hf, seite); var hoch := rand_hoehe(s, seite); var oben := abstand(s, hoch, seite)
			for r in zeilen:
				var d: float; var h: float
				if r < 6:
					var q: float = [-0.3, 0.0, 0.2, 0.45, 0.7, 0.93][r]
					d = strand * q; h = p + [-0.9, -0.12, 0.35, 1.0, 1.8, 2.7][r] + (0.7 * _n1.get_noise_2d(s * 0.12, d * 0.12 + seite * 500.0) if r > 1 else 0.0)
				elif r < 6 + WAND:
					var t := float(r - 6) / (WAND - 1)
					h = hf + (sin(t * PI * 0.5) if tunnel else t) * (hoch - hf); d = abstand(s, h, seite)
				else:
					var k := r - 6 - WAND; h = hoch + [0.9, 2.0, 0.5][k]; d = oben + [3.0, 16.0, 110.0][k]
				if tunnel and r >= 6 + WAND: h = hoch; d = -w
				v.append(Vector3(m + seite * (w + d), g + h, -(s - s0))); tiefe.append(d)
		var n := PackedVector3Array(); n.resize(v.size())
		for c in breit:
			if scheibe and Time.get_ticks_usec() > _frist: await _takt
			for r in zeilen:
				var i := c * zeilen + r
				var cv := mini(c + 1, breit - 1) * zeilen + r; var ch := maxi(c - 1, 0) * zeilen + r; var ro := c * zeilen + mini(r + 1, zeilen - 1); var ru := c * zeilen + maxi(r - 1, 0)
				n[i] = ((v[ro] - v[ru]).cross(v[cv] - v[ch]) * seite).normalized()
				var ao := clampf(1.0 - (tiefe[i] - 0.25 * (tiefe[cv] + tiefe[ch] + tiefe[ro] + tiefe[ru])) * 0.42, 0.3, 1.0) if r > 5 else 0.95
				f.append(Color(ao, 0, 0))
		for c in range(1, breit - 2):
			for r in zeilen - 1:
				var q := c * zeilen + r
				if seite > 0: ix.append_array([q, q + zeilen, q + 1, q + 1, q + zeilen, q + zeilen + 1])
				else: ix.append_array([q, q + 1, q + zeilen, q + 1, q + zeilen + 1, q + zeilen])
		aus["wand%d" % int(seite)] = [v, n, ix, f]
	# Wasser
	var wv := PackedVector3Array(); var wn := PackedVector3Array(); var wf := PackedColorArray(); var wi := PackedInt32Array()
	var himmel := _art == "himmel"; var nq := 12 if not himmel else 40; var nl := 80 if not himmel else 16
	for j in nl + 1:
		if scheibe and Time.get_ticks_usec() > _frist: await _takt
		var s := s0 + j * LAENGE / nl
		var m := Fluss.mitte(s); var w := Fluss.breite(s) + 2.0 if not himmel else 420.0; var wi_ := Fluss.wild(s)
		for i in nq + 1:
			var u := float(i) / nq * 2.0 - 1.0
			wv.append(Vector3(m + u * w, Fluss.pegel(s) - (7.0 if himmel else 0.0), -(s - s0))); wn.append(Vector3.UP)
			wf.append(Color(wi_, clampf(absf(u) * w / (w - 1.6), 0.0, 1.0), 0))
			if i < nq and j < nl:
				var q := j * (nq + 1) + i
				wi.append_array([q, q + nq + 1, q + 1, q + 1, q + nq + 1, q + nq + 2])
	aus["wasser"] = [wv, wn, wi, wf]
	# Geröll und Büsche am Ufer
	var rng := RandomNumberGenerator.new(); rng.seed = index * 7919 + 3
	var g := [[], [], []]; var bu := []; var dk := {}
	aus["geroell"] = g; aus["deko"] = dk
	if himmel: _berechne_inseln(index, rng, dk); return aus
	for q in karte.deko: dk[q[0]] = []
	for i in (42 if waende else 0):
		if scheibe and Time.get_ticks_usec() > _frist: await _takt
		var seite := -1.0 if rng.randf() < 0.5 else 1.0
		var s := s0 + rng.randf() * LAENGE; var gl := Fluss.glatt(s); var p := Fluss.pegel(s) - gl
		if fposmod(s, Fluss.BECKEN) < Fluss.FALL_LAENGE + 2.0: continue
		var strand := abstand(s, p + 3.0, seite); var q := rng.randf_range(0.02, 0.95); var x := Fluss.breite(s) + strand * q
		var ort := Vector3(Fluss.mitte(s) + seite * x, gl + boden(s, seite * x), -(s - s0)); var gr := 0.3 + 2.4 * pow(rng.randf(), 4.0)
		g[i % 3].append(Transform3D(Basis.from_euler(Vector3(rng.randf() * 0.5, rng.randf() * TAU, rng.randf() * 0.5)).scaled(Vector3(gr * 1.2, gr * 0.85, gr)), ort + Vector3(0, gr * 0.2, 0)))
	for q in karte.deko:
		for i in q[1]:
			var seite := -1.0 if rng.randf() < 0.5 else 1.0; var s := s0 + rng.randf() * LAENGE; var gl := Fluss.glatt(s); var p := Fluss.pegel(s) - gl; var x: float; var y: float; var ba := Basis(Vector3.UP, rng.randf() * TAU)
			if Fluss.gefaelle > 0.02 and fposmod(s, Fluss.BECKEN) < Fluss.FALL_LAENGE + 2.0: continue
			if q[0] == "laterne": s = s0 + (i / 2 + 0.5) * LAENGE / (q[1] / 2.0); seite = -1.0 if i % 2 else 1.0; x = Fluss.breite(s) + 1.2; y = p + 1.0; ba = Basis(Vector3.UP, 0.0 if seite < 0 else PI)
			elif q[4] is String:   # an der Wand, wächst nach innen
				y = lerpf(p + 4.0, decke(s) - 5.0, rng.randf()); x = Fluss.breite(s) + abstand(s, y, seite) + 0.3; ba = Basis(Vector3(0, 0, 1), seite * rng.randf_range(0.9, 1.7)) * ba
			elif q[4]: y = rand_hoehe(s, seite); x = Fluss.breite(s) + abstand(s, y, seite) + rng.randf_range(4.0, 20.0); y += 1.2
			else: x = Fluss.breite(s) + abstand(s, p + 3.0, seite) * rng.randf_range(0.25, 0.98); y = boden(s, seite * x) - 0.1
			dk[q[0]].append(Transform3D(ba.scaled(Vector3.ONE * rng.randf_range(q[2], q[3])), Vector3(Fluss.mitte(s) + seite * x, gl + y, -(s - s0))))
	return aus

func _berechne_inseln(index: int, rng: RandomNumberGenerator, dk: Dictionary) -> void:
	dk["insel0"] = []; dk["insel1"] = []; dk["baum"] = []
	for i in 8:
		var s := (index + rng.randf()) * LAENGE; var se := -1.0 if i % 2 else 1.0; var r := rng.randf_range(5.0, 17.0); var x := se * (r + rng.randf_range(22.0, 95.0)); var y := rng.randf_range(-6.0, 42.0)
		var ort := Vector3(Fluss.mitte(s) + x, y, -(s - index * LAENGE)); dk["insel%d" % (i % 2)].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * r), ort))
		for j in 6: var w := rng.randf() * TAU; dk["baum"].append(Transform3D(Basis(Vector3.UP, w).scaled(Vector3.ONE * rng.randf_range(1.5, 3.2)), ort + Vector3(cos(w), 0, sin(w)) * r * sqrt(rng.randf()) * 0.7))

func _berechne_stadt(index: int, aus: Dictionary) -> void:
	var s0 := index * LAENGE; var ha := []
	for i in 2:
		for seite in [-1.0, 1.0]:
			var n := index * 2 + i; var sc := (n + 0.5) * HAUS; var h := haus(n, seite); var st := Fluss.steigung(sc); var ba := Basis(Vector3.UP, -atan(st)); var q := ba * Vector3(seite, 0, 0); var fuss := Vector3(Fluss.mitte(sc), 0, -(sc - s0))
			for reihe in 2:
				var hh := h.y if reihe == 0 else h.y * 0.7 + 62.0 * absf(fmod(sin(n * 91.7 + seite * 7.0) * 9173.0, 1.0)); var ab := Fluss.breite(sc) + h.x + 11.0 + reihe * 30.0
				ha.append(Transform3D(ba * Basis.from_scale(Vector3(22.0, hh + 4.0, HAUS - 1.4)), fuss + q * ab + Vector3(0, (hh + 4.0) * 0.5 - 4.0, 0)))
				if reihe == 0 and hh > 55.0: ha.append(Transform3D(ba * Basis.from_scale(Vector3(12.0, 16.0, 16.0)), fuss + q * (ab + 1.0) + Vector3(0, hh + 7.0, 0)))
	aus["haeuser"] = ha
	for seite in [-1.0, 1.0]:   # Ufermauer und Straße
		var v := PackedVector3Array(); var nn := PackedVector3Array(); var f := PackedColorArray(); var ix := PackedInt32Array()
		for j in 17:
			var s := s0 + j * 4.0; var m := Fluss.mitte(s); var w := Fluss.breite(s)
			for r in 4:
				v.append(Vector3(m + seite * (w + [0.0, 0.0, 0.02, 60.0][r]), [-1.5, 1.0, 1.0, 1.0][r], -(s - s0))); nn.append(Vector3(-seite, 0, 0) if r < 2 else Vector3.UP); f.append(Color(1, 0, 0))
				if j < 16 and r < 3:
					var q := j * 4 + r
					if seite > 0: ix.append_array([q, q + 4, q + 1, q + 1, q + 4, q + 5])
					else: ix.append_array([q, q + 1, q + 4, q + 1, q + 5, q + 4])
		aus["wand%d" % int(seite)] = [v, nn, ix, f]

func _setze(i: int, d: Dictionary) -> Node3D:
	var k := Node3D.new(); k.position.z = -i * LAENGE; add_child(k)
	for w in ["wand-1", "wand1"]:
		if not d.has(w): continue
		_schritte.append([i, func():
			var a = d[w]; var wm := Formen.instanz(k, Formen.netz(a[0], a[1], a[2], a[3]), mat_fels)
			if _art == "hoehle": wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF])
	if d.has("haeuser"): _schritte.append([i, func(): _viele(k, netz_deko.haus, mat_haus, d["haeuser"])])
	_schritte.append([i, func():
		var a = d["wasser"]; var wa := Formen.instanz(k, Formen.netz(a[0], a[1], a[2], a[3]), mat_wolke if _art == "himmel" else mat_lava if karte.get("lava", false) else mat_wasser)
		wa.layers = 2; wa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; wa.extra_cull_margin = 3.0])
	# Kleinkram spiegelt sich nicht und wirft keine Schatten
	_schritte.append([i, func():
		for j in 3: _klein(_viele(k, bloecke[j], mat_stein, d["geroell"][j]))])
	for n in d["deko"]:
		_schritte.append([i, func():
			if n.begins_with("insel"): _viele(k, inseln[int(n.right(1))], mat_fels, d["deko"][n])
			elif n == "laterne": _klein(_viele(k, netz_deko.laterne, mat_deko.laterne, d["deko"][n])); _klein(_viele(k, netz_deko.lampe, mat_deko.lampe, d["deko"][n]))
			else: _klein(_viele(k, netz_deko[n], mat_deko[n], d["deko"][n]))])
	var fall := ceilf(i * LAENGE / Fluss.BECKEN) * Fluss.BECKEN
	if fall < (i + 1) * LAENGE and karte.get("dunst", false):
		var t := []
		for j in 5: t.append(Transform3D(Basis().scaled(Vector3.ONE * (9.0 + (j * 7 % 5) * 1.6)), Vector3(Fluss.mitte(fall + 9.0) + (j - 2) * 3.6, Fluss.pegel(fall + 20.0) + 2.0 + (j * 5 % 4) * 1.6, -(fall + 8.0 + (j * 3 % 4) * 2.5 - i * LAENGE))))
		_klein(_viele(k, dunst, mat_dunst, t))
	return k

func _klein(g: GeometryInstance3D) -> void:
	if g != null: g.layers = 2; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _viele(k: Node3D, m: Mesh, mat: Material, t: Array) -> MultiMeshInstance3D:
	if t.is_empty(): return null
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = m; mm.instance_count = t.size()
	for i in t.size(): mm.set_instance_transform(i, t[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; k.add_child(mi); return mi

## Felsbrücke (halbe Länge 52 m, Enden stecken im Fels) und Felsnadel werden beim Start einmal gebaut und dann nur platziert.
const BOGEN := 34.0
func bruecke_netz(saat: float) -> ArrayMesh:
	var pkt := []; var rad := []
	for i in 41:
		var x := lerpf(-52.0, 52.0, i / 40.0); var t := x / BOGEN
		pkt.append(Vector3(x, 5.0 * (1.0 - t * t), 0)); rad.append(2.6 + 2.0 * minf(t * t, 1.6) + 0.5 * _n1.get_noise_1d(i * 0.6 + saat))
	return _rauer(Formen.ring(pkt, rad, 18), saat)

## Höhe 90 m, Spitze bei y = 0, Radius 1
func nadel_netz(saat: float) -> ArrayMesh:
	var pkt := []; var rad := []
	for i in 31:
		var t := i / 30.0; pkt.append(Vector3(0.25 * _n1.get_noise_1d(t * 3.0 + saat), lerpf(-90.0, 0.0, t), 0)); rad.append((1.7 - 0.7 * smoothstep(0.0, 0.6, t)) * (1.0 + 0.18 * _zell.get_noise_1d(t * 11.0 + saat)) * (1.0 if i < 29 else 0.74 if i == 29 else 0.35))
	return _rauer(Formen.ring(pkt, rad, 16), saat, 0.35)

## Felswand quer durch die Schlucht mit rundem Loch (Radius r) um den Nullpunkt, 5 m dick
const TOR_DICKE := 2.5
func tor_netz(r: float, saat: float) -> ArrayMesh:
	var v := PackedVector3Array(); var ix := PackedInt32Array(); var f := PackedColorArray(); var nw := 72; var nr := 20
	for seite in 2:
		var vz := 1.0 if seite == 0 else -1.0
		for i in nw + 1:
			var w := TAU * (i % nw) / nw; var d := Vector2(cos(w), sin(w))
			var innen := r * (1.03 + 0.10 * (_zell.get_noise_2d(d.x * 1.6 + saat, d.y * 1.6) + 1.0))   # Fels ragt nie ins freie Rund
			var rand := minf(60.0 / maxf(absf(d.x), 0.001), (46.0 if d.y > 0 else 80.0) / maxf(absf(d.y), 0.001))
			for j in nr + 1:
				var t := j / float(nr); var p := d * (innen + (rand - innen) * pow(t, 1.9))
				var b := _zell.get_noise_3d(p.x * 0.16 + saat, p.y * 0.13, vz * 3.0) * 1.0 + _zell.get_noise_3d(p.x * 0.5, p.y * 0.45 + saat, vz * 5.0) * 0.35 + _n1.get_noise_3d(p.x * 0.09, p.y * 0.09, vz + saat) * 1.6
				var z := vz * (0.0 if j == 0 else TOR_DICKE * minf(1.0, 0.72 + 0.28 * j) + maxf(b, -0.8) * smoothstep(0.0, 5.0, float(j)))
				if d.y > 0 and j == nr: p.y += 3.0 * _zell.get_noise_1d(p.x * 0.12 + saat)
				v.append(Vector3(p.x, p.y, z)); f.append(Color(clampf(0.72 + b * 0.28, 0.4, 1.0) * (0.6 if j < 2 else 1.0), 0, 0))
				if i < nw and j < nr:
					var q := seite * (nw + 1) * (nr + 1) + i * (nr + 1) + j; var o := q + nr + 1
					if seite == 0: ix.append_array([q, o, q + 1, q + 1, o, o + 1])
					else: ix.append_array([q, q + 1, o, q + 1, o + 1, o])
	var n := PackedVector3Array(); n.resize(v.size())
	for k in range(0, ix.size(), 3):
		var c := (v[ix[k + 2]] - v[ix[k]]).cross(v[ix[k + 1]] - v[ix[k]])
		for o in 3: n[ix[k + o]] += c
	for seite in 2:
		for j in nr + 1:
			var a := seite * (nw + 1) * (nr + 1) + j; var b := a + nw * (nr + 1); var c := n[a] + n[b]; n[a] = c; n[b] = c
	for k in n.size(): n[k] = n[k].normalized()
	return Formen.netz(v, n, ix, f)

func _rauer(m: ArrayMesh, saat: float, kraft := 1.0) -> ArrayMesh:
	var a := m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var f := PackedColorArray()
	for i in v.size():
		var p := v[i]; var b := _zell.get_noise_3d(p.x * 0.25 + saat, p.y * 0.3, absf(p.z) * 0.3) * 0.5 + _n1.get_noise_3dv(p * 0.3) * 0.7
		v[i] = p + n[i] * b * kraft; f.append(Color(clampf(0.78 + b * 0.35, 0.45, 1.0), 0, 0))
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_COLOR] = f
	var st := SurfaceTool.new(); st.create_from_arrays(a); st.generate_normals(); return st.commit()
