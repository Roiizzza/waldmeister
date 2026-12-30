class_name Ansicht
extends Node3D
# Zeichnet ein Level aus Sicht der Rolle r
const FARBEN := [
	{"boden": "f3dcb6", "boden2": "ecd0a4", "wand": "c9805c", "wand2": "d99a6c", "tief": "4a2f45", "akzent": "ffd25e"},
	{"boden": "7d78a8", "boden2": "746f9f", "wand": "3d3a66", "wand2": "4a4678", "tief": "15132b", "akzent": "ffcf5a"},
	{"boden": "f6d5d8", "boden2": "f0c6cc", "wand": "7a9fc4", "wand2": "8db2d6", "tief": "3a3560", "akzent": "ff9db0"},
	{"boden": "a9d68c", "boden2": "9ccc80", "wand": "6f9a5c", "wand2": "80ad69", "tief": "2d5b7a", "akzent": "ffb7d5"},
	{"boden": "8fa3b8", "boden2": "8498ae", "wand": "465a72", "wand2": "546a84", "tief": "17202e", "akzent": "5ee0c8"},
]
const GESTERN := {"boden": "ecd9a4", "boden2": "e4cf96", "wand": "b08a5a", "wand2": "c09a68", "tief": "7a5a3a", "akzent": "ffb7d5"}
const TFARBE := ["ff9f43", "4d96ff", "9b5de5", "2bb673"]

var sim: Sim
var r := 0
var F: Dictionary
var dyn := Node3D.new()
var fallen := Node3D.new()
var stern: Node3D
var figuren: Array[Figur] = []
var alt_st: Array = []
var alt_m := -1
var alt_seq := -1
var tueren := {}      # Zelle -> [Node, offen]
var zeit := 0.0
var ziele: Array[MeshInstance3D] = []
var pfeil: Node3D

func p3(c: int, y := 0.0) -> Vector3: return Vector3(c % sim.w + 0.5, y, c / sim.w + 0.5)

func _init(s: Sim, rolle: int) -> void:
	sim = s
	r = rolle
	var welt := s.nr / 3
	F = FARBEN[welt]
	if s.lv.get("era", false) and r == 0: F = GESTERN
	var boden1: Array[Vector3] = []
	var boden2: Array[Vector3] = []
	var wand1: Array[Vector3] = []
	var wand2: Array[Vector3] = []
	for c in s.n:
		var b: String = s.base[r][c]
		var x := c % s.w
		var y := c / s.w
		if b == "#": (wand1 if hash(c * 7 + s.nr) % 3 else wand2).append(p3(c, 0.15))
		elif b in [".", "Z", "x", "-", "n", "="]: 
			if b != "=": (boden1 if (x + y) % 2 else boden2).append(p3(c, -0.2))
		if b == "n": _tunnel(c)
		elif b == "=": _spalt(c)
		elif b == "Z":
			ziele.append(Formen.neu(self, Formen.box(Vector3(0.86, 0.06, 0.86), 0.03), Formen.mat(Color(F.akzent), 0.5), p3(c, 0.01)))
	_viele(boden1, Formen.box(Vector3(1, 0.4, 1), 0.05), Color(F.boden))
	_viele(boden2, Formen.box(Vector3(1, 0.4, 1), 0.05), Color(F.boden2))
	_viele(wand1, Formen.box(Vector3(1, 1.1, 1), 0.1), Color(F.wand))
	_viele(wand2, Formen.box(Vector3(1, 1.1, 1), 0.1), Color(F.wand2))
	var rng := RandomNumberGenerator.new()
	rng.seed = s.nr * 31 + 5
	for p in wand1 + wand2:
		if rng.randf() < 0.24: _deko(welt, p + Vector3(0, 0.55, 0), rng)
	for o in s.objs:
		for c in o.cells[r]:
			match o.k:
				"thread": 
					Formen.neu(self, Formen.zyl(0.3, 0.05), Formen.mat(Color("d9a566")), p3(c, 0.02))
					Formen.neu(self, Formen.zyl(0.17, 0.06), Formen.mat(Color("5a3b4c")), p3(c, 0.025))
				"soil": Formen.neu(self, Formen.box(Vector3(0.8, 0.12, 0.8), 0.05), Formen.mat(Color("7a4e34")), p3(c, 0.03))
				"key":
					Formen.neu(self, Formen.box(Vector3(0.84, 0.7, 0.84), 0.1), Formen.mat(Color("e9eef5")), p3(c, 0.3))
					Formen.zeichen(self, o.a[0], 0.28, Formen.mat(Color(TFARBE[o.a[0]]), 0.5), p3(c, 0.67))
	add_child(dyn)
	add_child(fallen)
	for c in s.n:
		if s.base[r][c] == "x":
			var f := Node3D.new()
			f.position = p3(c)
			fallen.add_child(f)
			Formen.neu(f, Formen.box(Vector3(0.84, 0.05, 0.84), 0.02), Formen.mat(Color("d8344a"), 0.35), Vector3(0, 0.02, 0))
			for q in [Vector3(-0.2, 0, -0.2), Vector3(0.2, 0, -0.2), Vector3(-0.2, 0, 0.2), Vector3(0.2, 0, 0.2)]:
				Formen.neu(f, Formen.zyl(0.09, 0.26, 8, 0.0), Formen.mat(Color("ffd7dc")), q + Vector3(0, 0.16, 0))
	if s.star >= 0:
		stern = Node3D.new()
		add_child(stern)
		stern.position = p3(s.star, 0.5)
		var g := Formen.mat(Color("ffcc33"), 0.45, 0.3)
		Formen.neu(stern, Formen.zyl(0.24, 0.08), g, Vector3.ZERO, Vector3(PI / 2, 0, 0))
		for q in 4: Formen.neu(stern, Formen.zyl(0.035, 0.1, 8), Formen.mat(Color("8a5a12")), Vector3(0.08 * (1 if q % 2 else -1), 0.08 * (1 if q > 1 else -1), 0), Vector3(PI / 2, 0, 0))
	for i in 2:
		var f := Figur.new(i)
		add_child(f)
		figuren.append(f)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.36
	tm.outer_radius = 0.43
	ring.mesh = tm
	ring.material_override = Formen.mat(Color(1, 1, 1, 0.75), 0.4)
	ring.scale.y = 0.2
	ring.position.y = 0.04
	figuren[r].add_child(ring)
	pfeil = Node3D.new()
	add_child(pfeil)
	Formen.neu(pfeil, Formen.zyl(0.0, 0.4, 4, 0.28), Formen.mat(Color("fff04d"), 0.9), Vector3(0, 0, 0))
	Formen.neu(pfeil, Formen.box(Vector3(0.18, 0.35, 0.18), 0.04), Formen.mat(Color("fff04d"), 0.9), Vector3(0, 0.35, 0))
	pfeil.visible = false

func _viele(ps: Array[Vector3], m: Mesh, farbe: Color) -> void:
	if ps.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = ps.size()
	for i in ps.size(): mm.set_instance_transform(i, Transform3D(Basis(), ps[i]))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = Formen.mat(farbe)
	add_child(n)

func _deko(welt: int, p: Vector3, rng: RandomNumberGenerator) -> void:
	var d := Node3D.new()
	d.position = p + Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1))
	d.rotation.y = rng.randf() * TAU
	add_child(d)
	var bunt := Color.from_hsv(rng.randf(), 0.5, 0.95)
	match welt:
		0:
			if rng.randf() < 0.5:
				Formen.neu(d, Formen.zyl(0.26, 0.09), Formen.mat(bunt), Vector3(0, 0.05, 0))
				for q in 4: Formen.neu(d, Formen.zyl(0.035, 0.1, 8), Formen.mat(Color("4a2f45")), Vector3(0.08 * (1 if q % 2 else -1), 0.055, 0.08 * (1 if q > 1 else -1)))
			else:
				Formen.neu(d, Formen.zyl(0.22, 0.06), Formen.mat(Color("d9a566")), Vector3(0, 0.03, 0))
				Formen.neu(d, Formen.zyl(0.17, 0.34), Formen.mat(bunt), Vector3(0, 0.22, 0))
				Formen.neu(d, Formen.zyl(0.22, 0.06), Formen.mat(Color("d9a566")), Vector3(0, 0.42, 0))
		1:
			Formen.neu(d, Formen.zyl(0.1, 0.16), Formen.mat(Color("8d88b5")), Vector3(0, 0.08, 0))
			Formen.neu(d, Formen.kugel(0.17), Formen.mat(Color("ffd98a"), 0.8 if rng.randf() < 0.5 else 0.05), Vector3(0, 0.3, 0))
		2:
			Formen.neu(d, Formen.box(Vector3(0.36, 0.36, 0.36), 0.05), Formen.mat(bunt), Vector3(0, 0.18, 0))
			if rng.randf() < 0.5: Formen.neu(d, Formen.box(Vector3(0.28, 0.28, 0.28), 0.05), Formen.mat(bunt.lightened(0.4)), Vector3(0.03, 0.5, 0), Vector3(0, 0.5, 0))
		3:
			var alt := r == 1
			Formen.neu(d, Formen.kugel(0.26 if alt else 0.15), Formen.mat(Color("5c9a55") if alt else Color("9ab86a")), Vector3(0, 0.12, 0))
			for q in (3 if alt else 1): Formen.neu(d, Formen.kugel(0.07), Formen.mat(bunt), Vector3(cos(q * 2.1) * 0.15, 0.28, sin(q * 2.1) * 0.15) if alt else Vector3(0, 0.26, 0))
		4:
			Formen.neu(d, Formen.zyl(0.03, 0.7, 8), Formen.mat(Color("cdd7e4")), Vector3(0, 0.35, 0))
			Formen.neu(d, Formen.zyl(0.04, 0.1, 14, 0.2), Formen.mat(Color("e9eef5")), Vector3(0, 0.5, 0), Vector3(1.0, 0, 0))
			Formen.neu(d, Formen.kugel(0.05), Formen.mat(Color("ff5a5a"), 1.0), Vector3(0, 0.72, 0))

func _tunnel(c: int) -> void:
	var m := Formen.mat(Color(F.wand2).darkened(0.12))
	Formen.neu(self, Formen.box(Vector3(0.98, 0.42, 1.0), 0.08), m, p3(c, 0.86))
	Formen.neu(self, Formen.box(Vector3(0.98, 0.7, 0.2), 0.06), m, p3(c, 0.33) + Vector3(0, 0, -0.42))
	Formen.neu(self, Formen.box(Vector3(0.98, 0.7, 0.2), 0.06), m, p3(c, 0.33) + Vector3(0, 0, 0.42))
	for s in [-1, 1]: Formen.neu(self, Formen.box(Vector3(0.04, 0.55, 0.62), 0.015), Formen.mat(Color("2a2745")), p3(c, 0.28) + Vector3(s * 0.49, 0, 0))

func _spalt(c: int) -> void:
	for s in [-1, 1]: Formen.neu(self, Formen.box(Vector3(0.14, 0.36, 1.0), 0.05), Formen.mat(Color(F.akzent)), p3(c, -0.2) + Vector3(s * 0.45, 0, 0))

func _pop(k: Node3D) -> void:
	k.scale = Vector3.ONE * 0.05
	var t := k.create_tween()
	t.tween_property(k, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _seil(a: Vector3, b: Vector3, dick: float, farbe: Color) -> MeshInstance3D:
	var d := b - a
	var m := Formen.neu(dyn, Formen.box(Vector3(d.length(), dick, dick), dick * 0.45), Formen.mat(farbe), (a + b) / 2)
	m.rotation.y = atan2(-d.z, d.x)
	return m

func _neu_dyn() -> void:
	for k in dyn.get_children(): k.queue_free()
	tueren.clear()
	var s := sim.st
	for i in sim.objs.size():
		var o := sim.objs[i]
		var neu: bool = o.slot >= 0 and not alt_st.is_empty() and alt_st[o.slot] != s[o.slot]
		match o.k:
			"thread":
				if s[o.slot] > 0:
					var a := p3(o.cells[0][0], 0.02)
					var b := p3(o.cells[0][1], 0.02)
					var fest: bool = s[o.slot] == 2
					for q in [-0.36, 0.36]: _seil(a + Vector3(0, 0, q), b + Vector3(0, 0, q), 0.09, Color("ffd25e") if not fest else Color("ff8a4c"))
					for c in o.on:
						for q in 3:
							var k := Formen.neu(dyn, Formen.box(Vector3(0.13, 0.07, 0.8), 0.03), Formen.mat(Color("fff0c2") if not fest else Color("ffc48f")), p3(c, 0.0) + Vector3((q - 1) * 0.33, 0, 0))
							if neu and s[o.slot] == 1: _pop(k)
					if fest:
						for c in o.cells[0]:
							var nadel := Formen.neu(dyn, Formen.zyl(0.03, 0.8, 8), Formen.mat(Color("dfe6f2"), 0.2, 0.2), p3(c, 0.35) + Vector3(0, 0, -0.3), Vector3(0, 0, 0.3))
							Formen.neu(nadel, Formen.kugel(0.09), Formen.mat(Color("ef6b57")), Vector3(0, 0.42, 0))
			"spool":
				for c in o.cells[r]:
					var an: bool = s[sim.objs[sim.by[o.a[0]]].slot] > 0
					Formen.neu(dyn, Formen.zyl(0.34, 0.1), Formen.mat(Color("d9a566")), p3(c, 0.05))
					Formen.neu(dyn, Formen.zyl(0.16 if an else 0.27, 0.5), Formen.mat(Color("ffd25e")), p3(c, 0.32))
					Formen.neu(dyn, Formen.zyl(0.34, 0.1), Formen.mat(Color("d9a566")), p3(c, 0.6))
			"cord":
				for c in o.cells[r]:
					if s[o.slot] == 0:
						for q in 4: Formen.neu(dyn, Formen.zyl(0.1, 1.05, 10), Formen.mat(Color("b8405e") if q % 2 else Color("d3557a")), p3(c, 0.5) + Vector3(0, 0, -0.36 + q * 0.24))
						Formen.neu(dyn, Formen.box(Vector3(0.28, 0.12, 1), 0.05), Formen.mat(Color("ffd25e")), p3(c, 0.6))
			"lever":
				for c in o.cells[r]:
					var farbe := Color("ffcf5a") if sim.nr / 3 == 1 else Color("5ee0c8")
					Formen.neu(dyn, Formen.box(Vector3(0.6, 0.26, 0.6), 0.08), Formen.mat(Color("e9e4f7")), p3(c, 0.12 if sim.base[r][c] != "#" else 0.7))
					var win: float = (float(s[o.slot]) / (int(o.a[0]) - 1) - 0.5) * 1.3
					var st := Node3D.new()
					st.position = p3(c, 0.2)
					dyn.add_child(st)
					st.rotation.z = -win if not neu else win
					if neu: st.create_tween().tween_property(st, "rotation:z", -win, 0.25)
					Formen.neu(st, Formen.zyl(0.05, 0.6, 10), Formen.mat(Color("6b6496")), Vector3(0, 0.3, 0))
					Formen.neu(st, Formen.kugel(0.15), Formen.mat(farbe, 0.7), Vector3(0, 0.65, 0))
			"soil":
				if r == 0:
					for c in o.cells[0]:
						if s[o.slot] == 1:
							var k := Formen.neu(dyn, Formen.zyl(0.03, 0.4, 8), Formen.mat(Color("5c9a55")), p3(c, 0.28))
							for q in [-1, 1]: Formen.neu(k, Formen.kugel(0.12), Formen.mat(Color("7cc36a")), Vector3(q * 0.12, 0.2, 0))
							if neu: _pop(k)
				else: _pflanze(o, s, neu)
			"damm":
				for c in o.cells[0] if r == 0 else []:
					Formen.neu(dyn, Formen.box(Vector3(0.8, 0.3, 0.8), 0.08), Formen.mat(Color("8a8f9c")), p3(c, 0.12))
					var k := Formen.neu(dyn, Formen.zyl(0.28, 0.08, 6), Formen.mat(Color("d8344a") if s[o.slot] == 0 else Color("2bb673"), 0.3), p3(c, 0.5))
					Formen.neu(k, Formen.zyl(0.05, 0.3, 8), Formen.mat(Color("5b606c")), Vector3(0, -0.15, 0))
				if r == 1:
					for c in o.get("on", []):
						if s[o.slot] == 1:
							var k := Formen.neu(dyn, Formen.box(Vector3(1, 0.3, 1), 0.08), Formen.mat(Color("d9c08a")), p3(c, -0.2))
							for q in 3: Formen.neu(k, Formen.kugel(0.13), Formen.mat(Color("b9a27a")), Vector3(-0.25 + q * 0.25, 0.12, -0.2 + (q % 2) * 0.4))
							if neu: _pop(k)
						else: Formen.neu(dyn, Formen.box(Vector3(1, 0.1, 1), 0.04), Formen.mat(Color("5cc3f0", 0.85), 0.25, 0.2), p3(c, -0.12))
			"door":
				for c in o.cells[r]:
					var auf := sim.door_open(o, s, alt_m)
					var t := Node3D.new()
					dyn.add_child(t)
					t.position = p3(c, -0.95 if auf else 0.0)
					if alt_tuer.has(c) and alt_tuer[c] != auf:
						t.position.y = 0.0 if auf else -0.95
						t.create_tween().tween_property(t, "position:y", -0.95 if auf else 0.0, 0.25)
					alt_tuer[c] = auf
					Formen.neu(t, Formen.box(Vector3(0.94, 0.96, 0.94), 0.08), Formen.mat(Color("f7f1e3")), Vector3(0, 0.42, 0))
					Formen.neu(t, Formen.box(Vector3(0.6, 0.06, 0.6), 0.02), Formen.mat(_farbe(o), 0.45), Vector3(0, 0.91, 0))
			"crate":
				var c: int = s[o.slot]
				var voll := c >= sim.n
				var k := Formen.neu(dyn, Formen.box(Vector3(0.94, 0.9, 0.94), 0.07), Formen.mat(Color("c98b4f")), p3(c % sim.n, -0.45 if voll else 0.44))
				for q in [-0.3, 0.3]: Formen.neu(k, Formen.box(Vector3(0.98, 0.94, 0.13), 0.03), Formen.mat(Color("a86c38")), Vector3(0, 0, q))
				if neu:
					var ziel := k.position
					k.position = p3(int(alt_st[o.slot]) % sim.n, 0.44)
					k.create_tween().tween_property(k, "position", ziel, 0.2)
	for k in sim.plates.size():
		var o := sim.objs[sim.plates[k]]
		for c in o.cells[r]:
			var an := (alt_m >> k) & 1
			var farbe := _farbe(o)
			Formen.neu(dyn, Formen.box(Vector3(0.9, 0.05, 0.9), 0.02), Formen.mat(Color("f7f1e3")), p3(c, 0.015))
			Formen.neu(dyn, Formen.box(Vector3(0.7, 0.16, 0.7), 0.05), Formen.mat(farbe, 0.8 if an else 0.1), p3(c, 0.0 if an else 0.07))
			if sim.size_slot >= 0: Formen.neu(dyn, Formen.kugel(0.13), Formen.mat(Color("3b3a55")), p3(c, 0.1 if an else 0.17))
	for c in sim.zone:
		var hell := sim.lit(c, s)
		Formen.neu(dyn, Formen.box(Vector3(1, 0.4, 1), 0.03), Formen.mat(Color("ffe08a"), 0.55) if hell else Formen.mat(Color("2a2552")), p3(c, -0.2))
		if hell: Formen.neu(dyn, Formen.box(Vector3(1, 1.5, 1), 0.01), _strahl(), p3(c, 0.75)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

var alt_tuer := {}
static var _sm: ShaderMaterial
static func _strahl() -> ShaderMaterial:
	if _sm == null:
		_sm = ShaderMaterial.new()
		_sm.shader = Shader.new()
		_sm.shader.code = "shader_type spatial; render_mode unshaded, blend_add, depth_draw_never, shadows_disabled; varying float h; void vertex(){ h = VERTEX.y / 1.5 + 0.5; } void fragment(){ ALBEDO = vec3(1.0,0.82,0.4) * 0.11 * (1.0 - h); }"
	return _sm

# Türen und Platten, die zusammengehören, haben dieselbe Farbe
func _farbe(o: Dictionary) -> Color:
	if o.k == "door":
		if o.a[0] == "?": return Color("5ee0c8")
		return _farbe(sim.objs[o.need[0]])
	if o.k == "lever": return Color("5ee0c8")
	for d in sim.objs:
		if d.k == "door" and d.a[0] != "?" and o.ch in d.a[0]: return Color(TFARBE[sim.plates.find(d.need[0]) % 4])
	return Color.WHITE

func _pflanze(o: Dictionary, s: Array, neu: bool) -> void:
	var da: bool = s[o.slot] == 1
	if da:
		for c in o.cells[1]: _baum(c, neu, 0.7)
		for c in o.get("off", []): _baum(c, neu, 1.0)
	for c in o.get("on", []):
		if da:
			var k := Formen.neu(dyn, Formen.box(Vector3(1.02, 0.16, 0.8), 0.07), Formen.mat(Color("8a6140")), p3(c, -0.05))
			for q in 4: Formen.neu(k, Formen.kugel(0.11), Formen.mat(Color("6fbf5f")), Vector3(-0.36 + q * 0.24, 0.05, 0.36 if q % 2 else -0.36))
			if neu: _pop(k)

func _baum(c: int, neu: bool, g: float) -> void:
	var b := Node3D.new()
	b.position = p3(c)
	dyn.add_child(b)
	Formen.neu(b, Formen.zyl(0.16 * g, 0.8 * g, 10, 0.11 * g), Formen.mat(Color("8a6140")), Vector3(0, 0.4 * g, 0))
	Formen.neu(b, Formen.kugel(0.42 * g), Formen.mat(Color("5fae58")), Vector3(0, 1.0 * g, 0))
	Formen.neu(b, Formen.kugel(0.28 * g), Formen.mat(Color("78c46c")), Vector3(0.22 * g, 1.2 * g, 0.1))
	if neu: _pop(b)

func zeichne(pos: Array, blick: Array, tempo: Array, m: int, dt: float) -> void:
	zeit += dt
	var sq := 0 if sim.seq_slot < 0 else int(sim.st[sim.seq_slot])
	if sim.st != alt_st or m != alt_m or sq != alt_seq:
		alt_m = m
		_neu_dyn()
		alt_st = sim.st.duplicate()
		alt_seq = sq
	for i in 2:
		var g := 1.0 if sim.size_slot < 0 else (1.35 if sim.big(i, sim.st) else 0.55)
		figuren[i].bewege(Vector3(pos[i].x, 0, pos[i].y), blick[i], tempo[i], g, dt)
	if stern:
		stern.rotation.y = zeit * 2.2
		stern.position.y = 0.5 + sin(zeit * 3) * 0.07
	for z in ziele: z.position.y = 0.01 + sin(zeit * 3 + z.position.x) * 0.02
	pfeil.position.y = 1.7 + sin(zeit * 5) * 0.15
	pfeil.rotation.y = zeit * 2
