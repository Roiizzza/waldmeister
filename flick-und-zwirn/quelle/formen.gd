class_name Formen
extends RefCounted
# Netze und Materialien aus Code
static var _box := {}
static var _mat := {}

static func box(s: Vector3, r := 0.08) -> ArrayMesh:
	var key := "%s_%s" % [s, r]
	if _box.has(key): return _box[key]
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner := s / 2 - Vector3.ONE * r
	const K := [-1.0, -0.999, -0.6, 0.6, 0.999, 1.0]
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var g := []
			for i in 6:
				for j in 6:
					var u: float = K[i]
					var v: float = K[j]
					var p := Vector3.ZERO
					p[ax] = sg
					p[(ax + 1) % 3] = u
					p[(ax + 2) % 3] = v
					# Ecken: Innenkasten plus Kugelanteil
					var c := Vector3(clampf(p.x * 9e3, -1, 1), clampf(p.y * 9e3, -1, 1), clampf(p.z * 9e3, -1, 1))
					var dir := Vector3.ZERO
					dir[ax] = sg
					var a := (ax + 1) % 3
					var b := (ax + 2) % 3
					dir[a] = [-1.0, -0.45, 0.0, 0.0, 0.45, 1.0][i]
					dir[b] = [-1.0, -0.45, 0.0, 0.0, 0.45, 1.0][j]
					dir = dir.normalized()
					var q := Vector3.ZERO
					q[ax] = sg * inner[ax]
					q[a] = inner[a] * (-1.0 if i < 3 else 1.0)
					q[b] = inner[b] * (-1.0 if j < 3 else 1.0)
					g.append([q + dir * r, dir, c])
			for i in 5:
				for j in 5:
					var q0: Array = g[i * 6 + j]
					var q1: Array = g[(i + 1) * 6 + j]
					var q2: Array = g[(i + 1) * 6 + j + 1]
					var q3: Array = g[i * 6 + j + 1]
					var tri := [q0, q2, q1, q0, q3, q2] if sg > 0 else [q0, q1, q2, q0, q2, q3]
					for e in tri:
						t.set_normal(e[1])
						t.add_vertex(e[0])
	var m := t.commit()
	_box[key] = m
	return m

static func zyl(r: float, h: float, seiten := 20, oben := -1.0) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.bottom_radius = r
	m.top_radius = r if oben < 0 else oben
	m.height = h
	m.radial_segments = seiten
	m.rings = 1
	return m

static func kugel(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2
	m.radial_segments = 20
	m.rings = 10
	return m

static func mat(c: Color, glow := 0.0, rough := 0.85) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [c.to_html(), glow, rough]
	if _mat.has(key): return _mat[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic_specular = 0.25
	if glow > 0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	if c.a < 1:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat[key] = m
	return m

static func neu(eltern: Node3D, mesh: Mesh, m: Material, p := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.position = p
	n.rotation = rot
	eltern.add_child(n)
	return n

# Zeichen 0 Kreis, 1 Dreieck, 2 Quadrat, 3 Kreuz (flach auf der xz-Ebene)
static func zeichen(eltern: Node3D, k: int, r: float, m: Material, p: Vector3, rot := Vector3.ZERO) -> void:
	var h := Node3D.new()
	h.position = p
	h.rotation = rot
	eltern.add_child(h)
	match k:
		0: neu(h, zyl(r * 0.9, 0.08, 28), m)
		1:
			var pr := PrismMesh.new()
			pr.size = Vector3(r * 2, r * 1.9, 0.08)
			neu(h, pr, m, Vector3.ZERO, Vector3(-PI / 2, 0, 0))
		2: neu(h, box(Vector3(r * 1.6, 0.08, r * 1.6), 0.03), m)
		3:
			neu(h, box(Vector3(r * 2.1, 0.08, r * 0.62), 0.03), m, Vector3.ZERO, Vector3(0, PI / 4, 0))
			neu(h, box(Vector3(r * 2.1, 0.08, r * 0.62), 0.03), m, Vector3.ZERO, Vector3(0, -PI / 4, 0))
