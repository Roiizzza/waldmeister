class_name Formen
## Kleine Werkzeuge, die Netze per Code bauen.

static func ring(punkte: Array, radien, segmente := 14, geschlossen := false) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var ix := PackedInt32Array()
	var m := punkte.size()
	var quer := Vector3.RIGHT
	for i in m:
		var a: Vector3 = punkte[(i - 1 + m) % m] if (geschlossen or i > 0) else punkte[i]
		var b: Vector3 = punkte[(i + 1) % m] if (geschlossen or i < m - 1) else punkte[i]
		var t := (b - a).normalized()
		if i == 0: quer = t.cross(Vector3.RIGHT if absf(t.y) > 0.95 else Vector3.UP)
		quer = (quer - t * quer.dot(t)).normalized()  # Rahmen ohne Verdrehung mitführen
		var q := quer; var o := q.cross(t)
		var r: float = radien[i] if radien is Array else radien
		for k in segmente + 1:
			var w := TAU * k / segmente
			var d := q * cos(w) + o * sin(w)
			v.append(punkte[i] + d * r); n.append(d)
	var reihen := m if geschlossen else m - 1
	for i in reihen:
		for k in segmente:
			var a := i * (segmente + 1) + k; var b := ((i + 1) % m) * (segmente + 1) + k
			ix.append_array([a, a + 1, b, a + 1, b + 1, b])
	if not geschlossen:
		for e in 2:
			var i := 0 if e == 0 else m - 1
			var nn: Vector3 = (punkte[0] - punkte[1] if e == 0 else punkte[m - 1] - punkte[m - 2]).normalized()
			var c := v.size(); v.append(punkte[i]); n.append(nn)
			for k in segmente + 1: v.append(v[i * (segmente + 1) + k]); n.append(nn)
			for k in segmente:
				ix.append_array([c, c + 2 + k, c + 1 + k] if e == 0 else [c, c + 1 + k, c + 2 + k])
	return netz(v, n, ix)

static func netz(v, n, ix, farben = null, uv = null) -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_INDEX] = ix
	if farben != null: a[Mesh.ARRAY_COLOR] = farben
	if uv != null: a[Mesh.ARRAY_TEX_UV] = uv
	var g := ArrayMesh.new(); g.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return g

## Quader mit gerundeten Kanten
static func kasten(g: Vector3, r := 0.05) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var ix := PackedInt32Array()
	var h := g * 0.5; var i := h - Vector3.ONE * r
	var st := [-1.0, -0.999, 0.999, 1.0]
	for achse in 3:
		for vz in [-1.0, 1.0]:
			var c := v.size()
			for a in 4:
				for b in 4:
					var p := Vector3.ZERO
					p[achse] = vz * h[achse]
					var u := (achse + 1) % 3; var w := (achse + 2) % 3
					p[u] = h[u] * st[a] if a in [0, 3] else i[u] * signf(st[a])
					p[w] = h[w] * st[b] if b in [0, 3] else i[w] * signf(st[b])
					var k := p.clamp(-i, i); var d := (p - k).normalized()
					v.append(k + d * r); n.append(d)
			for a in 3:
				for b in 3:
					var q := c + a * 4 + b
					ix.append_array([q, q + 5, q + 1, q, q + 4, q + 5] if vz < 0 else [q, q + 1, q + 5, q, q + 5, q + 4])
	return netz(v, n, ix)

## Unterteilte Ebene von -1..1 mit UV, für Schaum
static func flaeche(gx: float, gz: float, nx: int, nz: int) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	for j in nz + 1:
		for i in nx + 1:
			var u := Vector2(float(i) / nx, float(j) / nz)
			v.append(Vector3((u.x - 0.5) * gx, 0, (u.y - 0.5) * gz)); n.append(Vector3.UP); uv.append(u)
			if i < nx and j < nz:
				var q := j * (nx + 1) + i
				ix.append_array([q, q + 1, q + nx + 1, q + 1, q + nx + 2, q + nx + 1])
	return netz(v, n, ix, null, uv)

## Kantiger Fels: Kugel, von Ebenen beschnitten und mit Rauschen verformt
static func felsblock(saat: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = saat
	var ra := FastNoiseLite.new(); ra.seed = saat; ra.frequency = 0.9; ra.fractal_octaves = 4
	var eb := []
	for i in 13:
		var d := Vector3(rng.randfn(), rng.randfn() * 0.8, rng.randfn()).normalized()
		eb.append([d, rng.randf_range(0.62, 0.86)])
	for i in 3: eb.append([Vector3(rng.randfn() * 0.6, 1, rng.randfn() * 0.6).normalized(), rng.randf_range(0.72, 0.9)])
	var v := PackedVector3Array(); var ix := PackedInt32Array(); var f := PackedColorArray()
	var nb := 26; var nl := 16
	for j in nl + 1:
		for i in nb + 1:
			var th := PI * j / nl; var ph := TAU * (i % nb) / nb
			var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var r := 1.0
			for e in eb:
				var c: float = d.dot(e[0])
				if c > 0.05: r = minf(r, e[1] / c)
			r *= 1.0 + 0.16 * ra.get_noise_3dv(d * 1.6)
			v.append(d * r); f.append(Color(clampf(0.55 + 0.5 * d.y + 0.35, 0.35, 1.0), 0, 0))
			if i < nb and j < nl:
				var q := j * (nb + 1) + i
				ix.append_array([q, q + nb + 2, q + 1, q, q + nb + 1, q + nb + 2])
	var n := PackedVector3Array(); n.resize(v.size())
	for k in range(0, ix.size(), 3):
		var c := (v[ix[k + 2]] - v[ix[k]]).cross(v[ix[k + 1]] - v[ix[k]])
		for o in 3: n[ix[k + o]] += c
	for j in nl + 1:
		var a := j * (nb + 1); var s := n[a] + n[a + nb]; n[a] = s; n[a + nb] = s
	for k in n.size(): n[k] = n[k].normalized()
	return netz(v, n, ix, f)

static func busch() -> ArrayMesh:
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	for i in 46:
		var w := rng.randf() * TAU; var ne := rng.randf_range(0.15, 1.15); var l := rng.randf_range(0.6, 1.15)
		var d := Vector3(cos(w) * sin(ne), cos(ne), sin(w) * sin(ne)); var q := d.cross(Vector3.UP).normalized() * rng.randf_range(0.03, 0.06)
		var o := Vector3(cos(w), 0, sin(w)) * 0.08; var c := v.size()
		v.append_array([o - q, o + q, o + d * l * 0.6 + q, o + d * l * 0.6 - q, o + d * l - Vector3(0, 0.12, 0) * ne])
		for k in 5: n.append((d + Vector3.UP).normalized())
		uv.append_array([Vector2(0, 0), Vector2(1, 0), Vector2(1, .6), Vector2(0, .6), Vector2(.5, 1)])
		ix.append_array([c, c + 1, c + 2, c, c + 2, c + 3, c + 3, c + 2, c + 4])
	return netz(v, n, ix, null, uv)

static func instanz(eltern: Node, m: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = m; i.material_override = mat; i.position = pos; i.rotation = rot
	eltern.add_child(i); return i
