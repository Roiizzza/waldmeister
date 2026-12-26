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
var bloecke: Array[ArrayMesh] = []
var busch: ArrayMesh
var dunst: QuadMesh
var mat_dunst: Material
var _stuecke := {}   # Index -> Node3D
var _arbeit := {}    # Index -> [task_id, Ergebnis]
signal _takt
var _faden := OS.has_feature("threads")  # im Browser gibt es keine Threads: dann in Scheiben über mehrere Bilder rechnen
var _frist := 0
var _schritte: Array[Callable] = []   # offene Einbauschritte, je Bild wird einer erledigt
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

func aktualisiere(s: float, sofort := false) -> void:
	var i0 := maxi(-1, int(floor((s - 30.0) / LAENGE)))
	var begonnen := false
	for i in range(i0, i0 + VORAUS):
		if not _stuecke.has(i) and not _arbeit.has(i):
			if not _faden and not sofort and not _arbeit.is_empty(): break  # ein Stück nach dem anderen
			var e := [0, {}]
			_arbeit[i] = e
			_frist = (1 << 60) if sofort else Time.get_ticks_usec() + 1500
			if _faden: e[0] = WorkerThreadPool.add_task(func(): e[1] = await _berechne(i, false))
			else: _rechne(i, e, not sofort); begonnen = true
	if not _faden and not _arbeit.is_empty() and (sofort or not begonnen):   # höchstens eine Rechenscheibe je Bild
		_frist = (1 << 60) if sofort else Time.get_ticks_usec() + 1500
		_takt.emit()
	if not _schritte.is_empty():
		if not sofort: _schritte.pop_front().call(); return
	var fertig := 0
	for i in _arbeit.keys():
		var e = _arbeit[i]
		if sofort or (fertig == 0 and _bereit(e)):
			if _faden: WorkerThreadPool.wait_for_task_completion(e[0])
			_arbeit.erase(i); fertig += 1
			_stuecke[i] = _setze(i, e[1])
	if sofort:
		for f in _schritte: f.call()
		_schritte.clear()
	for i in _stuecke.keys():
		if i < i0 or i > i0 + VORAUS + 1:
			_stuecke[i].queue_free(); _stuecke.erase(i)

## Waagrechter Abstand der Felswand vom Ufer, h = Höhe über Fluss.glatt(s). Netz und Kollision nutzen dieselbe Formel.
func abstand(s: float, h: float, seite: float) -> float:
	var o := seite * 500.0; var k := h + 32.0
	var d := 5.5 + 6.5 * _n1.get_noise_2d(s * 0.009, o)
	d += k * 0.085 + 3.2 * smoothstep(20.0, 25.0, k) + 4.0 * smoothstep(47.0, 52.0, k) + 5.0 * smoothstep(76.0, 81.0, k) + 5.0 * smoothstep(103.0, 109.0, k)
	d += 7.5 * _n1.get_noise_2d(s * 0.017, o + 90.0 + k * 0.010)
	d += 1.9 * _zell.get_noise_2d(s * 0.085 + _n1.get_noise_1d(k * 0.06) * 0.5, k * 0.065 + o) + 0.7 * _zell.get_noise_2d(s * 0.23, k * 0.19 + o + 77.0)
	d += 3.4 * smoothstep(0.06, 0.0, absf(_n2.get_noise_2d(s * 0.045, o + k * 0.008)))
	return maxf(d * Fluss.enge(s), 0.8)

func rand_hoehe(s: float, seite: float) -> float:
	var o := seite * 500.0
	return maxf(74.0 + 34.0 * _n2.get_noise_2d(s * 0.007, o + 50.0) + 9.0 * _zell.get_noise_2d(s * 0.03, o), 50.0)

## Bodenhöhe über Fluss.glatt(s) am Ort x (x ab Flussmitte)
func boden(s: float, x: float) -> float:
	var p := Fluss.pegel(s) - Fluss.glatt(s); var a := absf(x) - Fluss.breite(s)
	if a <= 0.0: return p
	var d := abstand(s, p + 3.0, signf(x)); return p + 3.0 * pow(clampf(a / d, 0.0, 1.0), 1.4)

func _bereit(e: Array) -> bool:
	return WorkerThreadPool.is_task_completed(e[0]) if _faden else not e[1].is_empty()

func _rechne(i: int, e: Array, scheibe: bool) -> void:
	e[1] = await _berechne(i, scheibe)

func _berechne(index: int, scheibe: bool) -> Dictionary:
	var aus := {}
	var s0 := index * LAENGE
	var zeilen := 6 + WAND + 3
	for seite in [-1.0, 1.0]:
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
					h = hf + float(r - 6) / (WAND - 1) * (hoch - hf); d = abstand(s, h, seite)
				else:
					var k := r - 6 - WAND; h = hoch + [0.9, 2.0, 0.5][k]; d = oben + [3.0, 16.0, 110.0][k]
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
	var nq := 12; var nl := 80
	for j in nl + 1:
		if scheibe and Time.get_ticks_usec() > _frist: await _takt
		var s := s0 + j * LAENGE / nl
		var m := Fluss.mitte(s); var w := Fluss.breite(s) + 2.0; var wi_ := Fluss.wild(s)
		for i in nq + 1:
			var u := float(i) / nq * 2.0 - 1.0
			wv.append(Vector3(m + u * w, Fluss.pegel(s), -(s - s0))); wn.append(Vector3.UP)
			wf.append(Color(wi_, clampf(absf(u) * w / (w - 1.6), 0.0, 1.0), 0))
			if i < nq and j < nl:
				var q := j * (nq + 1) + i
				wi.append_array([q, q + nq + 1, q + 1, q + 1, q + nq + 1, q + nq + 2])
	aus["wasser"] = [wv, wn, wi, wf]
	# Geröll und Büsche am Ufer
	var rng := RandomNumberGenerator.new(); rng.seed = index * 7919 + 3
	var g := [[], [], []]; var bu := []
	for i in 60:
		if scheibe and Time.get_ticks_usec() > _frist: await _takt
		var seite := -1.0 if rng.randf() < 0.5 else 1.0
		var s := s0 + rng.randf() * LAENGE; var gl := Fluss.glatt(s); var p := Fluss.pegel(s) - gl
		if fposmod(s, Fluss.BECKEN) < Fluss.FALL_LAENGE + 2.0: continue
		var strand := abstand(s, p + 3.0, seite); var q := rng.randf_range(0.02, 0.95); var x := Fluss.breite(s) + strand * q
		var ort := Vector3(Fluss.mitte(s) + seite * x, gl + boden(s, seite * x), -(s - s0)); var gr := 0.3 + 2.4 * pow(rng.randf(), 4.0)
		if i < 42: g[i % 3].append(Transform3D(Basis.from_euler(Vector3(rng.randf() * 0.5, rng.randf() * TAU, rng.randf() * 0.5)).scaled(Vector3(gr * 1.2, gr * 0.85, gr)), ort + Vector3(0, gr * 0.2, 0)))
		else: bu.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 2.0)), ort))
	aus["geroell"] = g; aus["busch"] = bu
	return aus

func _setze(i: int, d: Dictionary) -> Node3D:
	var k := Node3D.new(); k.position.z = -i * LAENGE; add_child(k)
	for w in ["wand-1", "wand1"]:
		_schritte.append(func():
			if is_instance_valid(k): var a = d[w]; Formen.instanz(k, Formen.netz(a[0], a[1], a[2], a[3]), mat_fels))
	_schritte.append(func():
		if not is_instance_valid(k): return
		var a = d["wasser"]; var wa := Formen.instanz(k, Formen.netz(a[0], a[1], a[2], a[3]), mat_wasser)
		wa.layers = 2; wa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; wa.extra_cull_margin = 2.0)
	# Kleinkram spiegelt sich nicht und wirft keine Schatten
	_schritte.append(func():
		if not is_instance_valid(k): return
		for j in 3: _klein(_viele(k, bloecke[j], mat_stein, d["geroell"][j]))
		_klein(_viele(k, busch, mat_blatt, d["busch"])))
	var fall := ceilf(i * LAENGE / Fluss.BECKEN) * Fluss.BECKEN
	if fall < (i + 1) * LAENGE:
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
