class_name Fahrzeug
extends Node3D
## Gemeinsame Bausteine für Buggy und Rad, dazu das Zusammenfassen fertiger Modelle für die Gegner.

const HAUPT := Color(0.62, 0.90, 0.05)      ## Teamfarbe des Spielers
var basis_mat: ShaderMaterial

func m(farbe: Color, abrieb := 0.15, rau := 0.4, metall := 0.0, relief := 0.12, muster := 0.0) -> ShaderMaterial:
	var x: ShaderMaterial = basis_mat.duplicate()
	x.set_shader_parameter("farbe", farbe); x.set_shader_parameter("abrieb", abrieb); x.set_shader_parameter("rau", rau)
	x.set_shader_parameter("metall", metall); x.set_shader_parameter("relief", relief); x.set_shader_parameter("muster", muster); return x

static func strecke(i: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var y := (b - a).normalized(); var hilf := Vector3(0.13, 0.2, 1) if absf(y.z) < 0.9 else Vector3(0.13, 1, 0.2); var x := y.cross(hilf).normalized()
	i.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)

static func kapsel(p: Node, a: Vector3, b: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var c := CapsuleMesh.new(); c.radius = r; c.height = a.distance_to(b) + 2.0 * r; c.radial_segments = 12; c.rings = 4
	var i := Formen.instanz(p, c, mat); strecke(i, a, b); return i

## Kopf mit weißem Helm, orangem Streifen und Brille; Blick nach -z
func kopf(p: Node, ort: Vector3) -> Node3D:
	var k := Node3D.new(); k.position = ort; p.add_child(k)
	kapsel(k, Vector3(0, -0.02, 0.02), Vector3(0, -0.06, 0.04), 0.06, m(Color(0.6, 0.38, 0.26), 0.0))
	var h := SphereMesh.new(); h.radius = 0.135; h.height = 0.27; h.radial_segments = 20; h.rings = 12
	var hi := Formen.instanz(k, h, m(Color(0.95, 0.95, 0.90), 0.05, 0.12), Vector3(0, 0.09, 0)); hi.scale = Vector3(0.95, 1.0, 1.18)
	var st := []
	for i in 13: var w := 0.1 + (PI - 0.2) * i / 12; st.append(Vector3(0, 0.09 + sin(w) * 0.138, cos(w) * 0.162))
	Formen.instanz(k, Formen.ring(st, 0.024, 6), m(Color(0.95, 0.20, 0.02), 0.03, 0.25))
	Formen.instanz(k, Formen.kasten(Vector3(0.20, 0.07, 0.06), 0.02), m(Color(0.05, 0.10, 0.16), 0.0, 0.05), Vector3(0, 0.09, -0.135)); return k

## Fallschirmsack auf dem Rücken: der Fahrer trägt den Wingsuit das ganze Rennen über
func sack(p: Node, ort: Vector3, dreh := Vector3.ZERO) -> void:
	Formen.instanz(p, Formen.kasten(Vector3(0.30, 0.44, 0.15), 0.05), m(Color(0.035, 0.04, 0.05), 0.05, 0.6), ort, dreh)
	Formen.instanz(p, Formen.kasten(Vector3(0.22, 0.10, 0.17), 0.012), m(Color(0.95, 0.20, 0.02), 0.05, 0.5), ort + Vector3(0, 0.10, 0.005).rotated(Vector3.RIGHT, dreh.x), dreh)

## Fasst alle Teile unter k zu einem Netz mit Eckpunktfarben zusammen (ein Zeichenaufruf statt vieler)
static func backe(k: Node, aussen: Array = []) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var f := PackedColorArray(); var ix := PackedInt32Array()
	_sammle(k, Transform3D.IDENTITY, aussen, v, n, f, ix)
	return Formen.netz(v, n, ix, f)

static func _sammle(k: Node, t: Transform3D, aussen: Array, v: PackedVector3Array, n: PackedVector3Array, f: PackedColorArray, ix: PackedInt32Array) -> void:
	for c in k.get_children():
		if not c is Node3D or c is CPUParticles3D or c is Light3D or c is Label3D or aussen.has(c): continue
		var tt: Transform3D = t * c.transform
		if c is MeshInstance3D and c.material_override is ShaderMaterial and c.material_override.get_shader_parameter("farbe") != null:
			var mu = c.material_override.get_shader_parameter("muster"); var fa: Color = c.material_override.get_shader_parameter("farbe"); fa.a = (mu if mu != null else 0.0) * 0.5
			var a: Array = c.mesh.surface_get_arrays(0); var nb := tt.basis.inverse().transposed(); var ab := v.size()
			var av: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var an: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var ai: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var bunt = c.material_override.get_shader_parameter("vertexfarbe"); var ac = a[Mesh.ARRAY_COLOR]; var fertig: bool = bunt != null and bunt > 0.5 and ac != null   # schon zusammengefasste Teile behalten ihre Farben
			for i in av.size(): v.append(tt * av[i]); n.append((nb * an[i]).normalized()); f.append(ac[i] if fertig else fa)
			for i in ai: ix.append(ab + i)
		_sammle(c, tt, aussen, v, n, f, ix)

## Tauscht die Teamfarbe eines zusammengefassten Netzes
static func faerbe(x: ArrayMesh, von: Color, nach: Color) -> ArrayMesh:
	var a := x.surface_get_arrays(0); var f: PackedColorArray = a[Mesh.ARRAY_COLOR]; var z := von; var y := nach
	for i in f.size():
		var c := f[i]
		for d in [0.0, 0.12]:   # Teamfarbe und ihr dunklerer Ton
			var q := z.darkened(d)
			if absf(c.r - q.r) + absf(c.g - q.g) + absf(c.b - q.b) < 0.03: f[i] = Color(y.darkened(d), c.a); break
	a[Mesh.ARRAY_COLOR] = f; var g := ArrayMesh.new(); g.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return g

func vertexmat(rau := 0.4, abrieb := 0.18) -> ShaderMaterial:
	var x := m(Color.WHITE, abrieb, rau); x.set_shader_parameter("vertexfarbe", 1.0); return x
