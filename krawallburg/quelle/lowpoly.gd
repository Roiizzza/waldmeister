# Kleiner Baukasten für facettierte (flach schattierte) Meshes mit Vertexfarben und Knochen.
class_name LowPoly
extends RefCounted

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var b := PackedInt32Array()
var w := PackedFloat32Array()

func tri(p0: Vector3, p1: Vector3, p2: Vector3, col: Color, bone: int, inside: Vector3) -> void:
	var nn := (p1 - p0).cross(p2 - p0)
	if nn.length_squared() < 0.0000001:
		return
	nn = nn.normalized()
	if nn.dot((p0 + p1 + p2) / 3.0 - inside) < 0.0:
		nn = -nn
	for p in [p0, p1, p2]:
		v.append(p)
		n.append(nn)
		c.append(col)
		b.append_array([bone, 0, 0, 0])
		w.append_array([1.0, 0.0, 0.0, 0.0])

# Rotationskörper: profile = [[y, radius], ...] von unten nach oben.
func lathe(center: Vector3, profile: Array, seg: int, col: Color, bone: int, scl := Vector3.ONE, top_col = null, rib := 0.0) -> void:
	for i in profile.size() - 1:
		var y0: float = profile[i][0]
		var y1: float = profile[i + 1][0]
		var color: Color = col
		if top_col != null and i >= profile.size() - 3:
			color = top_col
		var inside := center + Vector3(0, (y0 + y1) * 0.5, 0) * scl
		for s in seg:
			var a0 := TAU * s / seg
			var a1 := TAU * (s + 1) / seg
			var k0 := 1.0 - rib * (s % 2)
			var k1 := 1.0 - rib * ((s + 1) % 2)
			var r0: float = profile[i][1]
			var r1: float = profile[i + 1][1]
			var p00 := center + Vector3(cos(a0) * r0 * k0, y0, sin(a0) * r0 * k0) * scl
			var p01 := center + Vector3(cos(a1) * r0 * k1, y0, sin(a1) * r0 * k1) * scl
			var p10 := center + Vector3(cos(a0) * r1 * k0, y1, sin(a0) * r1 * k0) * scl
			var p11 := center + Vector3(cos(a1) * r1 * k1, y1, sin(a1) * r1 * k1) * scl
			var shade := color.darkened(0.06 * ((s + i) % 2))
			tri(p00, p01, p11, shade, bone, inside)
			tri(p00, p11, p10, shade, bone, inside)

func ball(center: Vector3, r: float, col: Color, bone: int, scl := Vector3.ONE, seg := 7) -> void:
	lathe(center, [[-r, 0.001], [-r * 0.7, r * 0.72], [0.0, r], [r * 0.7, r * 0.72], [r, 0.001]], seg, col, bone, scl)

# Blatt: flache Raute mit Mittelknick.
func leaf(base: Vector3, tip: Vector3, width: float, col: Color, bone: int) -> void:
	var mid := base.lerp(tip, 0.5)
	var side := (tip - base).cross(Vector3(0, 0, 1)).normalized() * width
	if side.length() < 0.001:
		side = Vector3(width, 0, 0)
	var bulge := Vector3(0, 0, width * 0.4)
	var under := mid + Vector3(0, -1, 0)
	tri(base, mid + side, mid - bulge, col, bone, under)
	tri(base, mid - bulge, mid - side, col.darkened(0.15), bone, under)
	tri(mid + side, tip, mid - bulge, col.darkened(0.08), bone, under)
	tri(mid - bulge, tip, mid - side, col, bone, under)

func mesh(skinned := true) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	if skinned:
		a[Mesh.ARRAY_BONES] = b
		a[Mesh.ARRAY_WEIGHTS] = w
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
