class_name Welt
extends Node3D
## Baut aus einer Piste die sichtbare Welt samt Licht und Stimmung.

const STIMMUNG := {
	"park": {"sonne": Color(1.0, 0.78, 0.52), "dunst": Color(0.86, 0.66, 0.60), "umgebung": Color(0.50, 0.60, 0.92), "schnee": Color(1.0, 0.93, 0.86), "schatten": Color(0.50, 0.58, 0.92), "hoehe": 0.26, "kraft": 1.25, "himmel": [Color(0.90, 0.62, 0.45), Color(0.48, 0.60, 0.84), Color(0.14, 0.34, 0.68), Color(1.0, 0.80, 0.50)]},
	"wald": {"sonne": Color(1.0, 0.92, 0.78), "dunst": Color(0.68, 0.76, 0.86), "umgebung": Color(0.55, 0.66, 0.85), "schnee": Color(0.94, 0.96, 1.0), "schatten": Color(0.52, 0.65, 0.88), "hoehe": 0.55, "kraft": 1.1, "himmel": [Color(0.80, 0.86, 0.92), Color(0.52, 0.70, 0.92), Color(0.18, 0.40, 0.78), Color(1.0, 0.93, 0.78)]},
	"eis": {"sonne": Color(0.82, 0.92, 1.0), "dunst": Color(0.55, 0.70, 0.88), "umgebung": Color(0.48, 0.65, 0.95), "schnee": Color(0.88, 0.95, 1.0), "schatten": Color(0.36, 0.55, 0.85), "hoehe": 0.4, "kraft": 1.05, "himmel": [Color(0.66, 0.82, 0.94), Color(0.28, 0.52, 0.84), Color(0.04, 0.16, 0.46), Color(0.80, 0.92, 1.0)]},
	"lawine": {"sonne": Color(1.0, 0.55, 0.38), "dunst": Color(0.45, 0.34, 0.48), "umgebung": Color(0.34, 0.36, 0.68), "schnee": Color(0.90, 0.80, 0.86), "schatten": Color(0.30, 0.34, 0.66), "hoehe": 0.14, "kraft": 1.15, "himmel": [Color(0.95, 0.40, 0.28), Color(0.42, 0.24, 0.46), Color(0.07, 0.08, 0.24), Color(1.0, 0.55, 0.35)]},
}

var p: Piste
var hoch := true
var muenzen: Array = []
var sonne_richtung := Vector3.FORWARD
var himmel_oben: Environment
var sonne: DirectionalLight3D
var sessel: Array = []     # [Knoten, Start-S]
var himmel_stoff: ShaderMaterial
var t := 0.0

func baue(piste: Piste, fein: bool) -> void:
	p = piste
	hoch = fein
	Bau.hoch = fein
	_licht()
	_gelaende()
	_wald_und_felsen()
	_einbauten()
	_berge()
	_lift()
	_huetten_und_fans()
	_sichtweiten(self)

func _licht() -> void:
	var st: Dictionary = STIMMUNG[p.d.id]
	sonne_richtung = Vector3(0.45, st.hoehe, -0.8).normalized()
	sonne = DirectionalLight3D.new()
	sonne.light_color = st.sonne
	sonne.light_energy = st.kraft
	sonne.shadow_enabled = hoch
	sonne.directional_shadow_max_distance = 40.0
	sonne.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sonne)
	# Schattenlicht von schräg hinten, damit man die Formen liest
	sonne.look_at_from_position(Vector3.ZERO, -Vector3(0.65, maxf(0.35, st.hoehe), 0.4).normalized(), Vector3.UP)
	var himmel := ShaderMaterial.new()
	himmel.shader = preload("res://shader/himmel.gdshader")
	himmel_stoff = himmel
	himmel.set_shader_parameter("polarlicht", 1.0 if p.d.id == "lawine" else 0.0)
	himmel.set_shader_parameter("sonne", sonne_richtung)
	var hf: Array = st.himmel
	for i in 4:
		himmel.set_shader_parameter(["horizont", "mittel", "zenit", "glut"][i], hf[i])
	himmel.set_shader_parameter("wolken", Bau.rausch(0.014, false, 21))
	var sky := Sky.new()
	sky.sky_material = himmel
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var u := Environment.new()
	u.background_mode = Environment.BG_SKY
	u.sky = sky
	u.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	u.ambient_light_color = st.umgebung
	u.ambient_light_energy = 0.75
	u.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	u.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	u.tonemap_exposure = 0.78
	u.tonemap_white = 1.7
	u.fog_enabled = true
	u.fog_mode = Environment.FOG_MODE_DEPTH
	u.fog_light_color = st.dunst
	u.fog_depth_begin = 50.0
	u.fog_depth_end = 330.0
	u.fog_sky_affect = 0.0
	u.glow_enabled = hoch
	u.glow_intensity = 0.55
	u.glow_bloom = 0.04
	u.glow_hdr_threshold = 0.95
	u.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	himmel_oben = u
	var we := WorldEnvironment.new()
	we.environment = u
	add_child(we)

func _gelaende() -> void:
	var st: Dictionary = STIMMUNG[p.d.id]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shader/schnee.gdshader")
	m.set_shader_parameter("korn", Bau.rausch(0.035, false, 9))
	m.set_shader_parameter("relief", Bau.rausch(0.025, true, 12))
	m.set_shader_parameter("licht_farbe", st.schnee)
	m.set_shader_parameter("schatten_farbe", st.schatten)
	# Querraster: in der Mitte fein, außen grob
	var xs := PackedFloat32Array()
	var x := -70.0
	while x <= 70.0:
		xs.append(x)
		x += 1.0 if absf(x) < p.breite + 2.0 else 4.0
	var ende := p.laenge + 140.0
	var s0 := -40.0
	while s0 < ende:
		# Stützstellen längs: fein, dazu exakt an Spaltenrändern und Schanzenkanten
		var ss: Array = []
		var s := s0
		while s < minf(s0 + 60.0, ende) - 0.01:
			ss.append(s)
			s += 1.25
		ss.append(minf(s0 + 60.0, ende))
		var kanten := []
		for c in p.spalten:
			kanten.append_array([c.s - 0.02, c.s + 0.05, c.s + c.l - 0.05, c.s + c.l + 0.02])
		for k in p.kicker:
			kanten.append_array([k.s + k.l, k.s + k.l + 0.06])
			if k.has("tisch"):
				kanten.append_array([k.s + k.l + k.tisch, k.s + k.l + k.tisch + k.land])
		for k in kanten:
			if k > s0 and k < ss[-1]:
				ss.append(k)
		ss.sort()
		_kachel(xs, ss, m)
		s0 += 60.0

func _kachel(xs: PackedFloat32Array, ss: Array, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := xs.size()
	for s in ss:
		for x in xs:
			var y := p.boden(x, s)
			var mulde := clampf(0.82 + (y - p.boden(x + 2.0, s + 1.5)) * 0.22 - (p.boden(x, s + 2.0) - y) * 0.02, 0.0, 1.0)
			var spalte := p.in_spalte(s)
			var marke := 0.0
			for k in p.kicker:
				if s > k.s + k.l - 0.9 and s <= k.s + k.l and absf(x - k.x) < k.w / 2.0:
					marke = 1.0
			if p.in_pipe(s) and absf(absf(x) - 11.0) < 0.5:
				marke = 1.0
			st.set_color(Color(0.0 if spalte else mulde, 1.0 if spalte or p.auf_eis(x, s) else 0.0, 1.0 if absf(x) < p.breite else 0.0, marke))
			st.add_vertex(Vector3(x, y, -s))
	for j in ss.size() - 1:
		for i in nx - 1:
			var a := j * nx + i
			for k in [a, a + nx, a + 1, a + 1, a + nx, a + nx + 1]:
				st.add_index(k)
	st.generate_normals()
	st.index()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _wald_und_felsen() -> void:
	var z := RandomNumberGenerator.new()
	z.seed = 99 + p.nr
	var dichte := {"park": 0.55, "wald": 1.5, "eis": 0.2, "lawine": 0.4}
	# in Abschnitten, damit nur Sichtbares gezeichnet wird
	var s0 := -30.0
	while s0 < p.laenge + 130.0:
		var baeume := []
		var felsen := []
		for i in int(62 * dichte[p.d.id]):
			var seite := -1.0 if z.randf() < 0.5 else 1.0
			var x := seite * (p.breite + 3.0 + pow(z.randf(), 1.6) * 34.0)
			var s := s0 + z.randf() * 60.0
			baeume.append(Vector3(x, p.boden(x, s) - 0.3, -s))
		for i in (14 if p.d.id in ["eis", "lawine"] else 4):
			var seite := -1.0 if z.randf() < 0.5 else 1.0
			var x := seite * (p.breite + 4.0 + z.randf() * 30.0)
			var s := s0 + z.randf() * 60.0
			felsen.append(Vector3(x, p.boden(x, s) - 0.2, -s))
		Bau.wald(self, baeume, int(s0) + 5000, 0.65, 1.25, func(o: Vector3): return absf(o.x) < p.breite + 14.0)
		Bau.felsen(self, felsen, 0.8, 3.4 if p.d.id in ["eis", "lawine"] else 1.8, int(s0) + 6000)
		s0 += 60.0

func _einbauten() -> void:
	for r in p.rails:
		var n := Bau.knoten(self)
		Modelle.stange(n, p, r)
		Bau.verschmelze(n)
	var felsstoff := Bau.muster(Color(0.7, 0.68, 0.7), "fels", 1.6, 0.95)
	var netz := Bau.brocken_netz()
	var z := RandomNumberGenerator.new()
	z.seed = 12
	for h in p.hinder:
		var y := p.boden(h.x, h.s)
		var ort := Vector3(h.x, y, -h.s)
		match h.art:
			"baum":
				var t := MeshInstance3D.new()
				t.mesh = Bau.tanne_netz(true)
				t.position = ort - Vector3(0, 0.2, 0)
				t.scale = Vector3(0.75, 0.95, 0.75)
				t.rotation.y = z.randf() * TAU
				add_child(t)
			"fels":
				var f := Bau.teil(self, netz, felsstoff, ort + Vector3(0, h.r * 0.25, 0), Vector3(0, z.randf() * TAU, 0))
				f.scale = Vector3(h.r, h.h * 0.9, h.r)
				Bau.ball(self, h.r * 0.62, Bau.muster(Color(0.95, 0.97, 1.0), "stoff", 2.0, 0.8, 0.0, false), ort + Vector3(0, h.h * 0.62, 0), Vector3(1, 0.35, 1))
			"stamm":
				Bau.stamm(self, h.r * 2.0, 0.34, ort + Vector3(0, 0.36, 0))
			"mast":
				var mast := Bau.knoten(self, ort)
				Bau.rohr(mast, Vector3(0, -0.3, 0), Vector3(0, 5.0, 0), 0.14, Bau.stahl())
				Bau.kiste(mast, Vector3(0.9, 0.55, 0.25), Bau.dunkel(), Vector3(0, 5.2, 0))
				Bau.kiste(mast, Vector3(0.75, 0.4, 0.05), Modelle.leuchtend(Color(1.0, 0.9, 0.65), 3.0), Vector3(0, 5.2, 0.14))
				Bau.teil(mast, Bau.zylinder(0.3, 1.2, 10), Bau.stoff(Color(0.1, 0.3, 0.85), 0.8), Vector3(0, 0.6, 0))
	# Randstangen
	var s := 30.0
	var rot := Modelle.leuchtend(Color(1.0, 0.25, 0.1), 1.2)
	while s < p.laenge:
		var n := Bau.knoten(self)
		for k in 5:
			for x in [-p.breite - 0.5, p.breite + 0.5]:
				var ss := s + k * 12.0
				var y := p.boden(x, ss)
				Bau.rohr(n, Vector3(x, y - 0.2, -ss), Vector3(x, y + 1.5, -ss), 0.06, rot, 5)
		Bau.verschmelze(n)
		s += 60.0
	# Warnfahnen an den Spaltenkanten
	for c in p.spalten:
		var n := Bau.knoten(self)
		var fahne := Modelle.leuchtend(Color(1.0, 0.1, 0.05), 1.8)
		var x := -p.breite
		while x <= p.breite:
			for kante_s in [c.s - 0.3, c.s + c.l + 0.3]:
				var y := p.boden(x, kante_s)
				Bau.rohr(n, Vector3(x, y - 0.1, -kante_s), Vector3(x, y + 1.0, -kante_s), 0.045, Bau.stahl(), 5)
				Bau.kiste(n, Vector3(0.45, 0.28, 0.03), fahne, Vector3(x + 0.23, y + 0.87, -kante_s))
			x += p.breite / 4.0
		Bau.verschmelze(n)
	for t in p.tore:
		Modelle.bogen(self, p, t, "CHECKPOINT", Color(0.1, 0.45, 0.95))
	Modelle.bogen(self, p, 14.0, p.d.name.to_upper(), Color(0.9, 0.2, 0.4))
	Modelle.bogen(self, p, p.laenge, "ZIEL", Color(0.95, 0.65, 0.05))
	var gold := Modelle.leuchtend(Color(1.0, 0.75, 0.15), 1.5)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.28
	ring.outer_radius = 0.42
	ring.rings = 16
	ring.ring_segments = 8
	for c in p.muenzen:
		var mi := Bau.teil(self, ring, gold, Vector3(c.x, p.grund(c.s) + c.y, -c.s), Vector3(PI / 2, 0, 0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		muenzen.append(mi)

## Bergkette am Horizont, wandert mit der Kamera mit
var berge: MeshInstance3D

func _berge() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := FastNoiseLite.new()
	r.seed = 8 + p.nr
	r.frequency = 0.022
	r.fractal_octaves = 5
	var farben: Dictionary = STIMMUNG[p.d.id]
	const N := 180
	for i in N:
		var q := []
		for k in [i, i + 1]:
			var w: float = TAU * (k % N) / N
			var h: float = -30.0 + 170.0 * clampf(0.55 + r.get_noise_2d(cos(w) * 140.0, sin(w) * 140.0) * 1.3, 0.0, 1.0)
			var f := Vector3(cos(w), 0, sin(w)) * 520.0
			q.append([f + Vector3(0, -220, 0), f + Vector3(0, h * 0.55, 0), f * 1.0 + Vector3(0, h, 0)])
		var tief: Color = farben.dunst
		var mitte: Color = (farben.schatten as Color).darkened(0.25).lerp(tief, 0.45)
		var spitze: Color = (farben.schnee as Color).lerp(tief, 0.3)
		for quad in [[[q[0][0], tief], [q[1][0], tief], [q[0][1], mitte], [q[1][1], mitte]], [[q[0][1], mitte], [q[1][1], mitte], [q[0][2], spitze], [q[1][2], spitze]]]:
			for idx in [0, 1, 2, 2, 1, 3]:
				st.set_color(quad[idx][1])
				st.add_vertex(quad[idx][0])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	berge = MeshInstance3D.new()
	berge.mesh = st.commit()
	berge.material_override = m
	berge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(berge)

func sparmodus() -> void:
	hoch = false
	sonne.shadow_enabled = false
	himmel_oben.glow_enabled = false

## Sessellift neben der Piste
func _lift() -> void:
	var x := p.breite + 17.0
	var stahl := Bau.stahl()
	var lack := Bau.lack(Color(0.85, 0.15, 0.2))
	var s := 20.0
	while s < p.laenge + 40.0:
		var n := Bau.knoten(self)
		var y := p.grund(s)
		var fuss := p.boden(x, s)
		Bau.rohr(n, Vector3(x, fuss - 1.0, -s), Vector3(x, y + 13.0, -s), 0.35, stahl, 8)
		Bau.kiste(n, Vector3(5.0, 0.3, 0.4), stahl, Vector3(x, y + 13.0, -s))
		for q in [-2.2, 2.2]:
			Bau.rohr(n, Vector3(x + q, y + 13.0, -s), Vector3(x + q, p.grund(s + 70.0) + 13.0, -(s + 70.0)), 0.04, Bau.dunkel(), 4)
		Bau.verschmelze(n)
		s += 70.0
	s = 30.0
	while s < p.laenge + 30.0:
		var c := Bau.knoten(self)
		Bau.rohr(c, Vector3(0, 0, 0), Vector3(0, -2.6, 0), 0.05, stahl, 4)
		Bau.kiste(c, Vector3(0.5, 0.12, 1.8), lack, Vector3(0, -2.7, 0))
		Bau.kiste(c, Vector3(0.1, 0.8, 1.8), lack, Vector3(0.25, -2.3, 0))
		Bau.verschmelze(c)
		sessel.append([c, s])
		s += 46.0

func _huetten_und_fans() -> void:
	var z := RandomNumberGenerator.new()
	z.seed = 31 + p.nr
	var holz := Bau.muster(Color(0.42, 0.24, 0.13), "bretter", 1.5, 0.9)
	var schnee := Bau.muster(Color(0.93, 0.95, 1.0), "stoff", 2.0, 0.8, 0.0, false)
	var fenster := Modelle.leuchtend(Color(1.0, 0.72, 0.3), 2.2)
	var s := 90.0
	while s < p.laenge:
		var x := -(p.breite + 11.0)
		var n := Bau.knoten(self, Vector3(x, p.boden(x, s) - 0.4, -s))
		n.rotation.y = z.randf_range(-0.3, 0.3)
		Bau.kiste(n, Vector3(4.0, 3.0, 5.0), holz, Vector3(0, 1.5, 0))
		for q in [-1.0, 1.0]:
			Bau.kiste(n, Vector3(3.0, 0.28, 5.8), schnee, Vector3(q * 1.2, 3.55, 0), Vector3(0, 0, -q * 0.55))
			Bau.kiste(n, Vector3(0.08, 0.9, 0.9), fenster, Vector3(2.02, 1.7, q * 1.4))
		Bau.kiste(n, Vector3(0.6, 1.4, 0.6), holz, Vector3(-1.0, 4.2, 1.2))
		Bau.verschmelze(n)
		s += 310.0
	# Zuschauer an den Kickern
	var netz := CapsuleMesh.new()
	netz.radius = 0.24
	netz.height = 1.5
	netz.radial_segments = 6
	netz.rings = 2
	var m := ShaderMaterial.new()
	m.shader = preload("res://shader/fans.gdshader")
	netz.material = m
	var orte := []
	var stellen := [14.0, p.laenge - 6.0]
	for k in p.kicker:
		if k.w < p.breite * 1.5:
			stellen.append(k.s + k.l + 4.0)
	for ss in stellen:
		for i in (26 if p.d.id == "park" else 10):
			var seite := -1.0 if i % 2 == 0 else 1.0
			var x := seite * (p.breite + 1.4 + z.randf() * 2.6)
			var zs: float = ss + z.randf_range(-7.0, 7.0)
			orte.append(Vector3(x, p.boden(x, zs) + 0.7, -zs))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = netz
	mm.instance_count = orte.size()
	for i in orte.size():
		mm.set_instance_transform(i, Transform3D(Basis(), orte[i]))
		mm.set_instance_color(i, Color.from_hsv(z.randf(), 0.75, 0.9))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _process(dt: float) -> void:
	t += dt
	var x := p.breite + 17.0
	var ende := p.laenge + 40.0
	for c in sessel:
		var s := fposmod(c[1] + t * 3.0, ende - 30.0) + 30.0
		# Seil hängt gerade zwischen den Masten
		var a := 20.0 + floorf((s - 20.0) / 70.0) * 70.0
		var y := lerpf(p.grund(a), p.grund(a + 70.0), (s - a) / 70.0) + 13.0
		c[0].position = Vector3(x - 2.2, y, -s)

## Kleinteile werden nur in der Nähe gezeichnet – spart auf dem Handy viel
func _sichtweiten(n: Node) -> void:
	for c in n.get_children():
		if c == berge:
			continue
		if c is GeometryInstance3D:
			var groesse: float = c.get_aabb().size.length()
			c.visibility_range_end = 95.0 if groesse < 6.0 else (170.0 if groesse < 30.0 else 340.0)
			if groesse < 3.0:
				c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sichtweiten(c)
