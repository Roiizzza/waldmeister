class_name Canyon
extends Node3D
## Baut die Schlucht Stück für Stück im Hintergrund-Thread, während das Floß fährt.

const LAENGE := 48.0
const VORAUS := 7
const SPALTEN := 48
const WAND := 46

var mat_fels: ShaderMaterial
var mat_stein: ShaderMaterial
var mat_wasser: ShaderMaterial
var mat_blatt: ShaderMaterial
var bloecke: Array[ArrayMesh] = []
var busch: ArrayMesh
var _stuecke := {}   # Index -> Node3D
var _arbeit := {}    # Index -> [task_id, Ergebnis]
signal _takt
var _faden := OS.has_feature("threads")  # im Browser gibt es keine Threads: dann in Scheiben über mehrere Bilder rechnen
var _frist := 0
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
	var i0 := maxi(-1, int(floor((s - 22.0) / LAENGE)))
	for i in range(i0, i0 + VORAUS):
		if not _stuecke.has(i) and not _arbeit.has(i):
			if not _faden and not sofort and not _arbeit.is_empty(): break  # ein Stück nach dem anderen
			var e := [0, {}]
			_arbeit[i] = e
			_frist = (1 << 60) if sofort else Time.get_ticks_usec() + 3000
			if _faden: e[0] = WorkerThreadPool.add_task(func(): e[1] = await _berechne(i, false))
			else: _rechne(i, e, not sofort)
	if not _faden and not _arbeit.is_empty():
		_frist = (1 << 60) if sofort else Time.get_ticks_usec() + 3000
		_takt.emit()
	var fertig := 0
	for i in _arbeit.keys():
		var e = _arbeit[i]
		if sofort or (fertig == 0 and _bereit(e)):
			if _faden: WorkerThreadPool.wait_for_task_completion(e[0])
			_arbeit.erase(i); fertig += 1
			_stuecke[i] = _setze(i, e[1])
	for i in _stuecke.keys():
		if i < i0 or i > i0 + VORAUS + 1:
			_stuecke[i].queue_free(); _stuecke.erase(i)

## Waagrechter Abstand der Felswand über dem Wandfuß: harte Schichten steil, weiche als Terrassen
func _stufe(h: float) -> float:
	return h * 0.10 + 2.6 * smoothstep(9.0, 12.0, h) + 4.2 * smoothstep(21.0, 25.0, h) + 3.4 * smoothstep(36.0, 39.0, h)

func _bereit(e: Array) -> bool:
	return WorkerThreadPool.is_task_completed(e[0]) if _faden else not e[1].is_empty()

func _rechne(i: int, e: Array, scheibe: bool) -> void:
	e[1] = await _berechne(i, scheibe)

func _berechne(index: int, scheibe: bool) -> Dictionary:
	var aus := {}
	var s0 := index * LAENGE
	var zeilen := 7 + WAND + 3
	for seite in [-1.0, 1.0]:
		var v := PackedVector3Array(); var f := PackedColorArray(); var ix := PackedInt32Array()
		var tiefe := PackedFloat32Array()
		var breit := SPALTEN + 3  # je eine Randspalte für nahtlose Normalen
		for c in breit:
			if scheibe and Time.get_ticks_usec() > _frist: await _takt
			var s := s0 + (c - 1) * LAENGE / SPALTEN
			var o: float = seite * 500.0
			var m := Fluss.mitte(s); var w := Fluss.breite(s); var pg := Fluss.pegel(s)
			var strand := 3.5 + 11.0 * smoothstep(-0.25, 0.45, _n1.get_noise_2d(s * 0.013, o)) + 1.5 * _n1.get_noise_2d(s * 0.09, o + 9.0)
			var hoch := 33.0 + 26.0 * _n2.get_noise_2d(s * 0.010, o + 50.0)
			hoch += 7.0 * _zell.get_noise_2d(s * 0.045, o)
			hoch = maxf(hoch, 13.0)
			var fuss := 1.4 + strand * 0.28
			for r in zeilen:
				var d: float; var y: float
				if r < 7:
					var q: float = [-0.22, 0.0, 0.10, 0.28, 0.50, 0.75, 0.97][r]
					d = strand * q
					y = [-0.9, -0.12, 0.22, 0.5, 0.9, 1.5, 2.4][r] * (1.0 if r < 3 else 0.55 + strand * 0.09)
					if r > 1: y += (0.35 + 0.05 * strand) * _n1.get_noise_2d(s * 0.12, d * 0.12 + o) * (0.4 if r == 2 else 1.0)
				elif r < 7 + WAND:
					var h := float(r - 7) / (WAND - 1) * (hoch - fuss)
					y = fuss + h + 0.5 * _n1.get_noise_2d(s * 0.2, o)
					d = strand + _stufe(y)
					d += 6.5 * _n1.get_noise_2d(s * 0.022, o + y * 0.012) * smoothstep(0.0, 8.0, h)
					var bg := _zell.get_noise_2d(s * 0.13 + _n1.get_noise_1d(y * 0.1) * 0.5, y * 0.10 + o)
					var bk := _zell.get_noise_2d(s * 0.36, y * 0.30 + o + 77.0)
					d += (bg * 1.5 + bk * 0.55) * smoothstep(0.0, 2.0, h)
					var kl := absf(_n2.get_noise_2d(s * 0.07, o + y * 0.01))
					d += 2.6 * smoothstep(0.06, 0.0, kl) * smoothstep(0.0, 3.0, h)
				else:
					var k := r - 6 - WAND
					y = hoch + [0.0, 0.7, 1.2, 0.5][k]
					d = strand + _stufe(hoch) + 6.5 * _n1.get_noise_2d(s * 0.022, o + hoch * 0.012) + [0.0, 3.0, 12.0, 40.0][k]
				d = maxf(d, -w * 0.25 if r < 2 else 0.4)
				v.append(Vector3(m + seite * (w + d), y + pg, -(s - s0)))
				tiefe.append(d)
		var n := PackedVector3Array(); n.resize(v.size())
		for c in breit:
			if scheibe and Time.get_ticks_usec() > _frist: await _takt
			for r in zeilen:
				var i := c * zeilen + r
				var a := v[mini(c + 1, breit - 1) * zeilen + r] - v[maxi(c - 1, 0) * zeilen + r]
				var b := v[c * zeilen + mini(r + 1, zeilen - 1)] - v[c * zeilen + maxi(r - 1, 0)]
				n[i] = (b.cross(a) * seite).normalized()
				var mi := 0.25 * (tiefe[mini(c + 1, breit - 1) * zeilen + r] + tiefe[maxi(c - 1, 0) * zeilen + r] + tiefe[c * zeilen + mini(r + 1, zeilen - 1)] + tiefe[c * zeilen + maxi(r - 1, 0)])
				var ao := clampf(1.0 - (tiefe[i] - mi) * 0.55, 0.3, 1.0) if r > 5 else 1.0
				if r in [6, 7, 8]: ao *= 0.8
				f.append(Color(ao, 0, 0))
		for c in range(1, breit - 2):
			for r in zeilen - 1:
				var q := c * zeilen + r
				if seite > 0: ix.append_array([q, q + zeilen, q + 1, q + 1, q + zeilen, q + zeilen + 1])
				else: ix.append_array([q, q + 1, q + zeilen, q + 1, q + zeilen + 1, q + zeilen])
		aus["wand%d" % int(seite)] = [v, n, ix, f]
	# Wasser
	var wv := PackedVector3Array(); var wn := PackedVector3Array(); var wf := PackedColorArray(); var wi := PackedInt32Array()
	var nq := 18; var nl := 72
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
	for i in 74:
		var seite := -1.0 if rng.randf() < 0.5 else 1.0
		var s := s0 + rng.randf() * LAENGE
		var strand := 3.5 + 11.0 * smoothstep(-0.25, 0.45, _n1.get_noise_2d(s * 0.013, seite * 500.0))
		var q := rng.randf_range(0.02, 1.0)
		var x: float = Fluss.mitte(s) + seite * (Fluss.breite(s) + strand * q)
		var y := lerpf(-0.05, 1.2 + strand * 0.13, q) + Fluss.pegel(s)
		if i < 52:
			var gr := 0.16 + 1.5 * pow(rng.randf(), 5.0) * (0.4 + q)
			g[i % 3].append(Transform3D(Basis.from_euler(Vector3(rng.randf() * 0.5, rng.randf() * TAU, rng.randf() * 0.5)).scaled(Vector3(gr * 1.2, gr * 0.85, gr)), Vector3(x, y + gr * 0.2, -(s - s0))))
		elif q > 0.12 and strand > 5.0:
			var gr := rng.randf_range(0.6, 1.35)
			bu.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * gr), Vector3(x, y - 0.15, -(s - s0))))
	aus["geroell"] = g; aus["busch"] = bu
	return aus

func _setze(i: int, d: Dictionary) -> Node3D:
	var k := Node3D.new(); k.position.z = -i * LAENGE; add_child(k)
	for w in ["wand-1", "wand1"]:
		var a = d[w]; Formen.instanz(k, Formen.netz(a[0], a[1], a[2], a[3]), mat_fels)
	var a = d["wasser"]
	var wa := Formen.instanz(k, Formen.netz(a[0], a[1], a[2], a[3]), mat_wasser)
	wa.layers = 2; wa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wa.extra_cull_margin = 2.0
	for j in 3: _viele(k, bloecke[j], mat_stein, d["geroell"][j])
	_viele(k, busch, mat_blatt, d["busch"])
	return k

func _viele(k: Node3D, m: Mesh, mat: Material, t: Array) -> void:
	if t.is_empty(): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = m; mm.instance_count = t.size()
	for i in t.size(): mm.set_instance_transform(i, t[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; k.add_child(mi)

## Felsbogen über dem Fluss: das Tor zum nächsten Abschnitt
func bogen(s: float) -> MeshInstance3D:
	var w := Fluss.breite(s) + 5.0; var pkt := []; var rad := []
	for i in 41:
		var t := PI * i / 40.0
		pkt.append(Vector3(-cos(t) * w, -2.0 + sin(t) * 18.5, 0))
		rad.append(3.0 + 1.8 * pow(absf(cos(t)), 2.0) + 0.7 * _n1.get_noise_1d(i * 0.4))
	var m := Formen.ring(pkt, rad, 22)
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var f := PackedColorArray()
	for i in v.size():
		var p := v[i]
		var b := _zell.get_noise_3d(p.x * 0.3, p.y * 0.35, absf(p.z) * 0.3) * 0.75 + _n1.get_noise_3dv(p * 0.3) * 0.9
		v[i] = p + n[i] * b
		f.append(Color(clampf(0.75 + b * 0.35, 0.4, 1.0), 0, 0))
	var st := SurfaceTool.new(); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_COLOR] = f
	st.create_from_arrays(a); st.generate_normals()
	var mi := Formen.instanz(self, st.commit(), mat_fels, Vector3(Fluss.mitte(s), Fluss.pegel(s), -s), Vector3(0, -atan(Fluss.steigung(s)), 0))
	return mi
