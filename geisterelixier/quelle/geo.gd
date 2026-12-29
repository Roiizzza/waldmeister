class_name Geo
## Sammelt Dreiecke in ein einziges Mesh (Mesh Merging). Vertexfarbe trägt Farbton und eingebackenes AO.
var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var uv := PackedVector2Array()
var bones := PackedInt32Array(); var weights := PackedFloat32Array(); var bone := -1

func tri(p: Array, nn: Array, cc: Array, uu := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]) -> void:
	var o := [0, 1, 2]
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(nn[0] + nn[1] + nn[2]) > 0: o = [0, 2, 1]
	for i in o:
		v.append(p[i]); n.append(nn[i]); c.append(cc[i]); uv.append(uu[i])
		if bone >= 0: bones.append_array([bone, 0, 0, 0]); weights.append_array([1.0, 0.0, 0.0, 0.0])
func quad(p: Array, nn: Array, cc: Array, uu := [Vector2(0,0), Vector2(1,0), Vector2(1,1), Vector2(0,1)]) -> void:
	tri([p[0], p[1], p[2]], [nn[0], nn[1], nn[2]], [cc[0], cc[1], cc[2]], [uu[0], uu[1], uu[2]])
	tri([p[0], p[2], p[3]], [nn[0], nn[2], nn[3]], [cc[0], cc[2], cc[3]], [uu[0], uu[2], uu[3]])

## Abgeschrägter Quader; unten dunkler (AO).
func box(m: Vector3, s: Vector3, col: Color, b := 0.05, ao := 0.55, rot := 0.0) -> void:
	var h := s / 2; b = minf(b, minf(h.x, minf(h.y, h.z)) * 0.95); var bs := Basis(Vector3.UP, rot)
	var shade := func(p: Vector3) -> Color: var k := lerpf(ao, 1.0, (p.y + h.y) / s.y); return Color(col.r * k, col.g * k, col.b * k, col.a)
	var put := func(ps: Array, nn: Vector3):
		var cs := ps.map(shade); var P := ps.map(func(q): return m + bs * q); var N := bs * nn.normalized()
		if ps.size() == 4: quad(P, [N, N, N, N], cs)
		else: tri(P, [N, N, N], cs)
	for ax in 3: for sg in [-1.0, 1.0]:
		var a := (ax + 1) % 3; var e := (ax + 2) % 3; var pp := []
		for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			var q := Vector3.ZERO; q[ax] = sg * h[ax]; q[a] = k[0] * (h[a] - b); q[e] = k[1] * (h[e] - b); pp.append(q)
		var nn := Vector3.ZERO; nn[ax] = sg; put.call(pp, nn)
		for sg2 in [-1.0, 1.0]:
			var q0 := Vector3.ZERO; q0[ax] = sg * h[ax]; q0[a] = sg2 * (h[a] - b); q0[e] = -(h[e] - b)
			var q1 := q0; q1[e] = -q1[e]
			var q2 := q1; q2[ax] = sg * (h[ax] - b); q2[a] = sg2 * h[a]
			var q3 := q2; q3[e] = -q3[e]
			var n2 := Vector3.ZERO; n2[ax] = sg; n2[a] = sg2; put.call([q0, q1, q2, q3], n2)
	for x in [-1.0, 1.0]: for y in [-1.0, 1.0]: for z in [-1.0, 1.0]:
		var g := Vector3(x, y, z); put.call([g * (h - Vector3(0, b, b)), g * (h - Vector3(b, 0, b)), g * (h - Vector3(b, b, 0))], g)

## Drehkörper aus Profil [[radius, höhe, farbe], ...]
func lathe(m: Vector3, prof: Array, seg := 16, basis := Basis()) -> void:
	var ns := []
	for i in prof.size():
		var a = prof[maxi(i - 1, 0)]; var b = prof[mini(i + 1, prof.size() - 1)]
		ns.append(Vector2(b[1] - a[1], a[0] - b[0]).normalized())
	for i in prof.size() - 1: for j in seg:
		var P := []; var Q := []; var C := []; var U := []
		for k in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
			var t: float = TAU * k[1] / seg; var pr = prof[k[0]]; var d := Vector3(cos(t), 0, sin(t))
			P.append(m + basis * (d * pr[0] + Vector3.UP * pr[1])); Q.append((basis * (d * ns[k[0]].x + Vector3.UP * ns[k[0]].y)).normalized()); C.append(pr[2]); U.append(Vector2(float(k[1]) / seg, float(k[0]) / (prof.size() - 1)))
		if prof[i][0] < 0.0005: tri([P[0], P[2], P[3]], [Q[0], Q[2], Q[3]], [C[0], C[2], C[3]], [U[0], U[2], U[3]])
		elif prof[i + 1][0] < 0.0005: tri([P[0], P[1], P[2]], [Q[0], Q[1], Q[2]], [C[0], C[1], C[2]], [U[0], U[1], U[2]])
		else: quad(P, Q, C, U)

func ball(m: Vector3, r: Vector3, col: Color, seg := 12, basis := Basis()) -> void:
	for i in seg / 2: for j in seg:
		var P := []; var Q := []
		for k in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
			var a: float = PI * k[0] / (seg / 2); var t: float = TAU * k[1] / seg; var d := Vector3(sin(a) * cos(t), cos(a), sin(a) * sin(t))
			P.append(m + basis * (d * r)); Q.append((basis * (d / r)).normalized())
		quad(P, Q, [col, col, col, col])

## Profil (2D: seitlich, hoch) entlang einer Kurve ziehen.
func sweep(path: PackedVector3Array, prof: Array, closed := false) -> void:
	var m := path.size(); var fr := []
	for i in m:
		var a := path[(i - 1 + m) % m] if closed or i > 0 else path[i]; var b := path[(i + 1) % m] if closed or i < m - 1 else path[i]
		var t := (b - a).normalized(); var s := t.cross(Vector3.UP); s = s.normalized() if s.length() > 0.05 else Vector3.RIGHT
		fr.append([path[i], s, s.cross(t).normalized()])
	for i in (m if closed else m - 1): for j in prof.size() - 1:
		var A = fr[i]; var B = fr[(i + 1) % m]; var p = prof[j]; var q = prof[j + 1]
		var d := Vector2(q[0] - p[0], q[1] - p[1]).normalized(); var nn := Vector2(d.y, -d.x)
		var na: Vector2 = p[3] if p.size() > 3 else nn; var nb: Vector2 = q[3] if q.size() > 3 else nn
		var at := func(F, k): return F[0] + F[1] * k[0] + F[2] * k[1]
		var no := func(F, k: Vector2): return (F[1] * k.x + F[2] * k.y).normalized()
		quad([at.call(A, p), at.call(B, p), at.call(B, q), at.call(A, q)], [no.call(A, na), no.call(B, na), no.call(B, nb), no.call(A, nb)], [p[2], p[2], q[2], q[2]], [Vector2(float(i) / m, 0), Vector2(float(i + 1) / m, 0), Vector2(float(i + 1) / m, 1), Vector2(float(i) / m, 1)])
func tube(path: PackedVector3Array, r: float, col: Color, seg := 10, closed := false) -> void:
	var pr := []
	for i in seg + 1: var t := -TAU * i / seg; pr.append([cos(t) * r, sin(t) * r, col, Vector2(cos(t), sin(t))])
	sweep(path, pr, closed)

## Kissenform, die zur Kamera (+z) schaut; f(winkel) liefert den Radius.
func puff(m: Vector3, f: Callable, depth: float, col: Color, seg := 28, edge := Color.BLACK) -> void:
	var R := [0.0, 0.45, 0.78, 0.95, 1.0]; var Z := [1.0, 0.88, 0.58, 0.25, 0.0]
	var pt := func(i, j, s): var t: float = TAU * j / seg; var r: float = f.call(t) * R[i]; return m + Vector3(cos(t) * r, sin(t) * r, Z[i] * depth * s)
	for s in [1.0]: for i in 4: for j in seg:
		var P := []; var Q := []; var C := []
		for k in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
			var p: Vector3 = pt.call(k[0], k[1], s); P.append(p); var t: float = TAU * k[1] / seg; var x: float = R[k[0]]
			Q.append(Vector3(cos(t) * x, sin(t) * x, s * sqrt(maxf(0.0, 1.0 - x * x)) + s * 0.02).normalized()); C.append(col.lerp(edge, 0.0 if edge == Color.BLACK else x * x))
		quad(P, Q, C)

## Triplanare Projektion einmalig in UV und Tangente einbacken: ein Texturzugriff statt drei je Pixel.
var tang := PackedFloat32Array()
func bake_uv(k: float) -> Geo:
	tang.resize(v.size() * 4)
	for i in range(0, v.size(), 3):
		var f := (n[i] + n[i + 1] + n[i + 2]).abs(); var ax := 1 if f.y >= f.x and f.y >= f.z else 0 if f.x > f.z else 2
		for j in 3:
			var p := v[i + j] * k; uv[i + j] = Vector2(p.x, p.z) if ax == 1 else Vector2(p.z, -p.y) if ax == 0 else Vector2(p.x, -p.y)
			var o := (i + j) * 4; tang[o] = 0.0 if ax == 0 else 1.0; tang[o + 1] = 0.0; tang[o + 2] = 1.0 if ax == 0 else 0.0; tang[o + 3] = 1.0
	return self
func mesh() -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_TEX_UV] = uv
	if tang.size(): a[Mesh.ARRAY_TANGENT] = tang
	if bones.size(): a[Mesh.ARRAY_BONES] = bones; a[Mesh.ARRAY_WEIGHTS] = weights
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
static func catmull(p: Array, steps := 12, closed := false) -> PackedVector3Array:
	var o := PackedVector3Array(); var m := p.size()
	for i in (m if closed else m - 1):
		var g := func(k): return p[(k + m) % m] if closed else p[clampi(k, 0, m - 1)]
		for s in steps: o.append((g.call(i) as Vector3).cubic_interpolate(g.call(i + 1), g.call(i - 1), g.call(i + 2), float(s) / steps))
	if not closed: o.append(p[m - 1])
	return o
