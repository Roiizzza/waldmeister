class_name Faden
extends Node3D
# Gespannter Faden: zwei gedrehte Seile mit Kreuzschnürung, die unter den Figuren nachgeben
var laenge := 3.0
var mat := ShaderMaterial.new()
var knaeuel: MeshInstance3D
var t := 0.0
var bogen := 0.0
var sack := 0.14
var ziel_sack := 0.14
var zustand := 0
var nadeln := Node3D.new()
var tw: Tween

func _init(a: Vector3, b: Vector3) -> void:
	position = a
	var d := b - a
	laenge = d.length()
	rotation.y = atan2(-d.z, d.x)
	mat.shader = preload("res://faden.gdshader")
	mat.set_shader_parameter("laenge", laenge)
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in [-0.36, 0.36]: _schlauch(s, Vector3(0, 0, z), Vector3(laenge, 0, z), 0.055, int(laenge * 7), 7)
	var n := int(laenge * 3.4)
	for i in n:
		var x0 := (i + 0.5) / n * laenge
		var x1 := (i + 1.35) / n * laenge
		if x1 > laenge: break
		_schlauch(s, Vector3(x0, 0.02, -0.36), Vector3(x1, 0.02, 0.36), 0.034, 6, 5)
		_schlauch(s, Vector3(x0, 0.0, 0.36), Vector3(x1, 0.0, -0.36), 0.034, 6, 5)
	var m := MeshInstance3D.new()
	m.mesh = s.commit()
	m.material_override = mat
	m.extra_cull_margin = 2
	add_child(m)
	knaeuel = Formen.neu(self, Formen.kugel(0.17), Formen.mat(Color("ffd25e")))
	add_child(nadeln)
	for x in [0.0, laenge]:
		for z in [-0.36, 0.36]:
			var k := Formen.neu(nadeln, Formen.zyl(0.028, 0.75, 8), Formen.mat(Color("e8eef8"), 0.15, 0.2), Vector3(x, 0.22, z), Vector3(signf(z) * 0.35, 0, 0.25 if x == 0 else -0.25))
			Formen.neu(k, Formen.kugel(0.1), Formen.mat(Color("ef6b57"), 0.1, 0.4), Vector3(0, 0.38, 0))
	_farbe(0)
	nadeln.visible = false
	visible = false

func _schlauch(s: SurfaceTool, a: Vector3, b: Vector3, r: float, seg: int, seiten: int) -> void:
	var l := a.distance_to(b)
	var vor := (b - a).normalized()
	var quer := vor.cross(Vector3.UP).normalized()
	var auf := quer.cross(vor)
	for i in seg:
		for k in seiten:
			for e in [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]:
				var f := float(i + e[0]) / seg
				var w: float = TAU * (k + e[1]) / seiten
				var n := quer * cos(w) + auf * sin(w)
				var p := a.lerp(b, f) + n * r
				s.set_normal(n)
				s.set_uv(Vector2(clampf(p.x / laenge, 0, 1), float(k + e[1]) / seiten))
				s.set_uv2(Vector2(f * l, 0))
				s.add_vertex(p)

func _farbe(k: int) -> void:
	mat.set_shader_parameter("farbe", Color("fff0b8") if k < 2 else Color("ffb27a"))
	mat.set_shader_parameter("farbe2", Color("e0a63a") if k < 2 else Color("d9603c"))

func setze(z: int, sofort: bool) -> void:
	if z == zustand: return
	var alt := zustand
	zustand = z
	if tw: tw.kill()
	if sofort:
		visible = z > 0
		t = 1.0 if z > 0 else 0.0
		_farbe(z)
		nadeln.visible = z == 2
		return
	tw = create_tween()
	if z == 0:
		tw.tween_property(self, "t", 0.0, 0.3)
		tw.tween_callback(func(): visible = false)
	elif alt == 0:
		visible = true
		_farbe(1)
		nadeln.visible = false
		t = 0
		bogen = 1
		tw.tween_property(self, "t", 1.0, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(self, "bogen", 0.0, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	if z == 2:
		_farbe(2)
		nadeln.visible = true
		nadeln.position.y = 1.2
		tw.tween_property(nadeln, "position:y", 0.0, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)

func ort(p: Vector3) -> float: return clampf((p - position).rotated(Vector3.UP, -rotation.y).x / laenge, 0, 1)

func tiefe(u: float, gewicht: float) -> float:
	return sack * 4 * u * (1 - u) + gewicht * smoothstep(0.0, 0.12, u) * smoothstep(1.0, 0.88, u)

func frame(dt: float, last: Vector4) -> void:
	if not visible: return
	sack = lerpf(sack, 0.05 if zustand == 2 else 0.15, 1 - exp(-dt * 6))
	mat.set_shader_parameter("t", t)
	mat.set_shader_parameter("bogen", bogen)
	mat.set_shader_parameter("sack", sack)
	mat.set_shader_parameter("last", last)
	knaeuel.visible = t < 0.99
	knaeuel.position = Vector3(t * laenge, 0.1 + sin(PI * t) * 0.9 * bogen, 0)
	knaeuel.rotation.z -= dt * 14
