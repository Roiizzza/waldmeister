class_name KiteWelt
extends Node3D
## Darstellung des Kite-Modus: freies Meer, Inseln, Schirm, Leinen, Kamera.

var spiel
var k: Kite
var st: Dictionary
var meer: MeshInstance3D
var stoff: ShaderMaterial
var modell: Dictionary
var schirm: Node3D
var leinen: ImmediateMesh
var ursprung: Array = []   # Ausgangslage der Körperteile
var seite := 1.0
var ring_knoten: Array = []
var perlen_knoten: Array = []
var bojen_knoten: Array = []
var brett_gischt: CPUParticles3D
var platsch: CPUParticles3D
var regen: CPUParticles3D
var fahnen: CPUParticles3D
var platsch_zeit := 0.0
var kite_ort := Vector3.ZERO
var kam_winkel := 0.0
var zeit := 0.0
var grab_anteil := 0.0
var loop_phase := 0.0

func baue(spiel_, nr: int, stimmung: Dictionary) -> void:
	spiel = spiel_
	st = stimmung
	k = Kite.new(FreiMeer.new(nr))
	stoff = spiel._stoff("res://shader/meer_frei.gdshader", st)
	stoff.set_shader_parameter("kraeusel", spiel._kraeusel)
	stoff.set_shader_parameter("tief", st.tief)
	stoff.set_shader_parameter("flach", st.flach)
	var inseln := PackedVector3Array()
	for i in FreiMeer.INSELN:
		inseln.append(i)
	stoff.set_shader_parameter("inseln", inseln)
	stoff.set_shader_parameter("wellenhoehe", k.m.d.h)
	stoff.set_shader_parameter("seegang", k.m.d.duenung)
	meer = MeshInstance3D.new()
	meer.material_override = stoff
	meer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	meer.custom_aabb = AABB(Vector3(-900, -40, -900), Vector3(1800, 100, 1800))
	add_child(meer)
	grob()
	modell = Modelle.fahrer(self, Color(0.1, 0.55, 0.95), Color(1.0, 0.75, 0.1))
	for c in modell.knoten.get_children():
		if c != modell.board:
			ursprung.append([c, c.transform])
	var rand_ := ShaderMaterial.new()
	rand_.shader = preload("res://shader/rand.gdshader")
	rand_.set_shader_parameter("farbe", st.farbe)
	rand_.set_shader_parameter("kraft", 0.6)
	for teil in modell.knoten.find_children("*", "MeshInstance3D", true, false):
		teil.material_overlay = rand_
	_baue_schirm()
	leinen = ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = leinen
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(0.9, 0.92, 0.95)
	mi.material_override = lm
	add_child(mi)
	_baue_inseln()
	_baue_dinge()
	var weiss: Color = Color(0.94, 0.97, 1.0).lerp(st.farbe, 0.18)
	brett_gischt = spiel._partikel(180, 0.7, 0.24, Color(weiss, 0.85), Vector3(0, -10, 0))
	brett_gischt.spread = 20.0
	platsch = spiel._partikel(150, 1.0, 0.42, Color(weiss, 0.9), Vector3(0, -11, 0))
	platsch.preprocess = 0.0
	platsch.spread = 65.0
	platsch.direction = Vector3(0, 1, 0)
	platsch.initial_velocity_min = 3.0
	platsch.initial_velocity_max = 11.0
	fahnen = spiel._partikel(130, 1.4, 0.07, Color(weiss, 0.5), Vector3.ZERO)
	(fahnen.mesh as QuadMesh).size = Vector2(0.05, 0.05)
	fahnen.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fahnen.emission_box_extents = Vector3(24, 1.6, 20)
	fahnen.direction = Vector3(0, 0, 1)
	fahnen.spread = 3.0
	fahnen.initial_velocity_min = k.m.d.knoten * 0.45
	fahnen.initial_velocity_max = k.m.d.knoten * 0.7
	fahnen.scale_amount_max = 2.2
	fahnen.emitting = true
	if k.m.d.stimmung == "sturm":
		regen = spiel._regen()
	kite_ort = Vector3(k.x, 0, k.z) + Vector3(8, 11, 14)
	update(10.0, false)

## Meeresnetz passend zur Grafikstufe
func grob() -> void:
	var fein: float = 1.2 if spiel.hoch else 1.8
	var r: PackedFloat32Array = spiel._raster(-700.0, -55.0, 55.0, 700.0, fein)
	var orte := PackedVector3Array()
	for z in r:
		for x in r:
			orte.append(Vector3(x, 0, z))
	var folge := PackedInt32Array()
	var n := r.size()
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			folge.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])
	meer.mesh = spiel._netz(orte, folge)

## Schirm als gebogene Sichel mit Streifen
func _baue_schirm() -> void:
	schirm = Node3D.new()
	add_child(schirm)
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 18
	var farben := [Color(0.98, 0.25, 0.12), Color(1.0, 0.95, 0.9), Color(0.05, 0.7, 0.85)]
	var punkt := func(i: int, hinten: bool) -> Vector3:
		var a := lerpf(-1.35, 1.35, float(i) / N)
		var breit := 0.45 + 1.35 * cos(a * 1.05)
		return Vector3(sin(a) * 4.4, cos(a) * 2.6 - 2.0 - (0.35 if hinten else 0.0), breit * 0.55 if hinten else -breit * 0.45)
	for i in N:
		var farbe: Color = farben[[0, 0, 0, 1, 2, 2, 2, 2, 1, 1, 2, 2, 2, 2, 1, 0, 0, 0][i]]
		var ecken := [punkt.call(i, false), punkt.call(i + 1, false), punkt.call(i, true), punkt.call(i + 1, false), punkt.call(i + 1, true), punkt.call(i, true)]
		for e in ecken:
			s.set_color(farbe)
			s.add_vertex(e)
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	schirm.add_child(mi)
	var rohr := Bau.lack(Color(0.08, 0.1, 0.16))
	for i in N:
		Bau.kapsel(schirm, punkt.call(i, false), punkt.call(i + 1, false), 0.13, rohr)

func _baue_inseln() -> void:
	var sand := Bau.lack(Color(0.93, 0.80, 0.55))
	var gruen := Bau.lack(Color(0.12, 0.48, 0.2))
	var stamm := Bau.lack(Color(0.45, 0.3, 0.17))
	var z := RandomNumberGenerator.new()
	z.seed = 9
	for i in FreiMeer.INSELN:
		var n := Bau.knoten(self, Vector3(i.x, 0, i.y))
		Bau.ball(n, 1.0, sand, Vector3(0, -0.6, 0), Vector3(i.z, 2.6, i.z))
		for p in int(i.z / 3.0):
			var ort := Vector3(z.randf_range(-0.5, 0.5) * i.z, 1.4, z.randf_range(-0.5, 0.5) * i.z)
			var spitze := ort + Vector3(z.randf_range(-1.2, 1.2), z.randf_range(5.0, 8.0), z.randf_range(-1.2, 1.2))
			Bau.kapsel(n, ort, spitze, 0.28, stamm)
			for blatt in 6:
				var a := blatt * TAU / 6.0
				var halter := Bau.knoten(n, spitze)
				halter.rotation = Vector3(0, a, 0)
				Bau.ball(halter, 1.0, gruen, Vector3(1.5, -0.25, 0), Vector3(1.8, 0.12, 0.5)).rotation.z = -0.3
		Bau.verschmelze(n)

func _baue_dinge() -> void:
	var gold := Modelle.leuchtend(Color(1.0, 0.75, 0.2), 1.35)
	var torus := TorusMesh.new()
	torus.inner_radius = 2.7
	torus.outer_radius = 3.1
	torus.rings = 28
	torus.ring_segments = 8
	ring_knoten.clear()
	for o in k.ringe:
		var n := Bau.knoten(self)
		var mi := Bau.teil(n, torus, gold, Vector3.ZERO)
		mi.rotation.z = PI / 2.0
		ring_knoten.append(n)
	for o in k.perlen:
		var n := Bau.knoten(self)
		Bau.ball(n, 0.28, gold, Vector3.ZERO)
		perlen_knoten.append(n)
	var rot := Bau.lack(Color(0.9, 0.12, 0.08))
	for b in k.bojen:
		var n := Bau.knoten(self)
		Bau.teil(n, Bau.zylinder(0.55, 0.9, 12, 0.35), rot, Vector3(0, 0.35, 0))
		Bau.teil(n, Bau.zylinder(0.35, 0.7, 12, 0.12), rot, Vector3(0, 1.1, 0))
		Bau.ball(n, 0.16, gold, Vector3(0, 1.6, 0))
		bojen_knoten.append(n)

func _ereignisse() -> void:
	var ton: Ton = spiel.ton
	for ev in k.ereignisse:
		match ev[0]:
			"sprung":
				ton.spiele("sprung", -3.0)
				_platsch()
			"landung":
				ton.spiele("landung", -2.0)
				spiel.wackel = maxf(spiel.wackel, 0.35)
				_platsch()
			"trick", "loop":
				spiel.hud.melde(ev[1], 2.0)
				ton.spiele("trick", -5.0)
			"ring":
				spiel.hud.melde(ev[1], 1.5)
				ton.spiele("tor")
			"muschel":
				ton.spiele("piep", -8.0)
			"rand":
				if spiel.hud.meldungen.is_empty():
					spiel.hud.melde(ev[1], 1.5)
			"sturz":
				spiel.hud.melde(ev[1], 2.0)
				ton.spiele("sturz")
				spiel.wackel = 1.0
				_platsch()
	k.ereignisse.clear()

func _platsch() -> void:
	platsch.position = Vector3(k.x, k.y + 0.2, k.z)
	platsch.restart()
	platsch.emitting = true
	platsch_zeit = 0.25

func update(dt: float, aktiv: bool) -> void:
	var e: Eingabe = spiel.kite_eingabe(spiel.hud.eingabe(), minf(dt, 0.05)) if aktiv else Eingabe.new()
	if dt < 1.0:
		zeit += dt
		var n := ceili(dt * 90.0)
		for i in n:
			if aktiv and not spiel.testlauf:
				k.schritt(dt / n, e)
			elif not spiel.testlauf and spiel.zustand not in ["kite_ende", "level_ende"]:
				k.schritt(dt / n, k.auto())
		if aktiv:
			_ereignisse()
		else:
			k.ereignisse.clear()
	var w := 1.0 if dt >= 1.0 else 1.0 - exp(-5.0 * dt)
	var m := k.m
	var ort := Vector3(k.x, k.y, k.z)
	var vor := k.richtung()
	var wind := Vector3(0, 0, 1)

	# Schirm: im Windfenster vor dem Fahrer, beim Springen senkrecht über ihm
	# Bildschirm-rechts ist beim Blick mit dem Wind -x
	var bogen := Vector3(-sin(k.kw), cos(k.kw) * 0.85 + 0.12, 0)
	var rtg := (wind * 0.75 + bogen).normalized()
	# Böen rütteln am Schirm
	var ruettel := Vector3(sin(zeit * 9.0), sin(zeit * 13.0), 0) * maxf(0.0, m.boe(k.x, k.z) - 1.05) * 0.9
	var ziel := ort + rtg * 14.0 + ruettel
	if k.loop_t > 0.0:
		loop_phase = (1.1 - k.loop_t) / 1.1 * TAU
		ziel = ort + Vector3.UP * (10.0 + cos(loop_phase) * 7.0) + Vector3(vor.z, 0, -vor.x) * sin(loop_phase) * 8.0 + vor * 7.0
	if k.sturz > 0.0:
		ziel = ort + wind * 14.0 + Vector3.UP * 1.5
	kite_ort = ziel if dt >= 1.0 else kite_ort.lerp(ziel, 1.0 - exp(-9.0 * dt))
	var zum_fahrer := (ort + Vector3.UP - kite_ort).normalized()
	var flugachse := Vector3(cos(k.kw), sin(k.kw), 0)
	var oben_s := -zum_fahrer
	var seitlich := flugachse - oben_s * flugachse.dot(oben_s)
	if seitlich.length() < 0.1:
		seitlich = Vector3.RIGHT
	seitlich = seitlich.normalized()
	schirm.transform = Transform3D(Basis(seitlich, oben_s, seitlich.cross(oben_s)), kite_ort)

	# Fahrer: Brett auf dem Wasser, Körper lehnt sich gegen den Zug
	var g := m.gefaelle(k.x, k.z)
	var normale := Vector3(-g.x, 1.0, -g.y).normalized()
	var zug := Vector3(kite_ort.x - ort.x, 0, kite_ort.z - ort.z).normalized()
	var b: Basis
	if k.luft:
		b = Basis.looking_at(vor, Vector3.UP) * Basis(Vector3.RIGHT, clampf(k.vy * 0.04, -0.3, 0.4))
	else:
		var oben := (normale - zug * 0.45).normalized()
		var v2 := (vor - oben * vor.dot(oben)).normalized()
		b = Basis.looking_at(v2, oben)
	if k.sturz > 0.0:
		b = b * Basis(Vector3.BACK, k.sturz * 7.0) * Basis(Vector3.RIGHT, k.sturz * 5.0)
	var f: Node3D = modell.knoten
	f.transform = Transform3D(b.orthonormalized(), ort + Vector3(0, 0.05 - (0.9 if k.sturz > 0.0 and k.sturz < 1.5 else 0.0), 0))
	# Körper zum Schirm drehen
	var rechts := vor.cross(Vector3.UP)
	if absf(rechts.dot(zug)) > 0.25:
		seite = signf(rechts.dot(zug))
	for u in ursprung:
		u[0].transform = Transform3D(Basis(Vector3.UP, PI if seite > 0.0 else 0.0), Vector3.ZERO) * (u[1] as Transform3D)
	grab_anteil = move_toward(grab_anteil, 1.0 if k.grab else 0.0, dt * 6.0)
	var hocke := 0.3 + k.laden * 0.6 + (0.3 if k.luft else 0.0)
	Modelle.pose(modell, clampf(hocke, 0.0, 1.0), grab_anteil, sin(zeit * 2.0) * 0.08, zeit)
	# Hände an die Bar
	for i in 2:
		if i == 0 and grab_anteil > 0.1:
			continue
		var s := -1.0 if i == 0 else 1.0
		modell.arme[i].rotation = Vector3(-s * 0.15, 0, 1.3)
		modell.ellbogen[i].rotation = Vector3(0, 0, 0.35)

	# Leinen von der Bar zu den Schirmspitzen
	var bar := ort + Vector3.UP * (1.15 - k.laden * 0.2) + zug * 0.55
	var quer_bar := zug.cross(Vector3.UP) * 0.3
	leinen.clear_surfaces()
	leinen.surface_begin(Mesh.PRIMITIVE_LINES)
	for s in [-1.0, 1.0]:
		for tief in [Vector3(s * 4.29, -1.5, -0.6), Vector3(s * 4.0, -1.7, 0.6)]:
			leinen.surface_add_vertex(bar + quer_bar * s)
			leinen.surface_add_vertex(schirm.transform * tief)
	leinen.surface_add_vertex(bar - quer_bar)
	leinen.surface_add_vertex(bar + quer_bar)
	leinen.surface_end()

	_dinge(ort)

	# Meer und Wasser-Effekte
	var schritt := 1.2 if spiel.hoch else 1.8
	meer.position = Vector3(floorf(k.x / schritt) * schritt, 0, floorf(k.z / schritt) * schritt)
	stoff.set_shader_parameter("uhr", m.t)
	stoff.set_shader_parameter("tempo", -5.0)
	stoff.set_shader_parameter("fein", 1.0 if spiel.hoch else 0.0)
	var kugeln := PackedVector4Array()
	for q in [[Vector3(0, 0.05, -0.7), 0.3], [Vector3(0, 0.05, 0.7), 0.3], [Vector3(0, 0.05, 0.0), 0.42], [Vector3(0, 0.75, 0.0), 0.38], [Vector3(0, 1.35, 0.0), 0.24]]:
		var p: Vector3 = f.transform * (q[0] as Vector3)
		kugeln.append(Vector4(p.x, p.y, p.z, q[1]))
	stoff.set_shader_parameter("figur", kugeln)
	stoff.set_shader_parameter("brett_ort", ort)
	stoff.set_shader_parameter("kontakt", 0.0 if k.luft else 1.0)
	fahnen.position = ort + Vector3(0, 1.8, -8)
	fahnen.speed_scale = k.m.boe(k.x, k.z)
	platsch_zeit -= dt
	if platsch_zeit <= 0.0:
		platsch.emitting = false
	brett_gischt.position = ort - vor * 0.8 + Vector3.UP * 0.1
	brett_gischt.direction = (-vor * 0.7 - zug * 0.7 + Vector3.UP * 0.8).normalized()
	brett_gischt.initial_velocity_min = 3.0
	brett_gischt.initial_velocity_max = 5.0 + k.v * 0.45
	brett_gischt.emitting = not k.luft and k.sturz <= 0.0 and k.v > 5.0
	if regen:
		regen.position = spiel.kamera.position + Vector3(0, 8, 0)
		spiel.blitz = maxf(0.0, spiel.blitz - dt * 3.5)
		if randf() < dt * 0.15:
			spiel.blitz = 1.0
			spiel.ton.spiele("sturz", -10.0)
	stoff.set_shader_parameter("blitzlicht", spiel.blitz)

	# Kamera blickt schräg mit dem Wind: so liegt der Kite vor dem Fahrer
	var fahrt := k.flug if k.luft else k.psi
	var soll_winkel := atan2(1.0, cos(fahrt) * 0.6)
	if dt >= 1.0:
		kam_winkel = soll_winkel
	kam_winkel = lerp_angle(kam_winkel, soll_winkel, 1.0 - exp(-1.6 * dt))
	var kv := Vector3(cos(kam_winkel), 0, sin(kam_winkel))
	var hoehe_ := maxf(0.0, k.y - m.hoehe(k.x, k.z))
	var soll := ort - kv * (8.5 + hoehe_ * 0.3) + Vector3.UP * 3.0
	var blick := ort + kv * 6.0 + Vector3.UP * ((4.6 if k.luft else 3.4) + hoehe_ * 0.05)
	if spiel.zustand in ["kite_wahl", "kite_hilfe"]:
		soll = ort + Vector3(sin(zeit * 0.12) * 16.0, 6.0, -18.0)
		blick = ort + Vector3.UP * 4.0
	var neu: Vector3 = soll if dt >= 1.0 else spiel.kamera.position.lerp(soll, w)
	neu.y = maxf(neu.y, m.hoehe(neu.x, neu.z) + 1.4)
	spiel.wackel = maxf(0.0, spiel.wackel - dt * 2.0)
	spiel.kamera.look_at_from_position(neu, blick + Vector3(sin(zeit * 47.0), sin(zeit * 61.0), 0) * spiel.wackel * 0.2, Vector3.UP)
	spiel.kamera.fov = lerpf(spiel.kamera.fov, 70.0 + k.v * 0.4, w * 0.5)

	var bild: ShaderMaterial = spiel.bild
	bild.set_shader_parameter("tempo", clampf((k.v - 14.0) / 20.0, 0.0, 0.6) if aktiv else 0.0)
	bild.set_shader_parameter("linien", clampf((k.v - 18.0) / 10.0, 0.0, 0.5) if aktiv else 0.0)
	bild.set_shader_parameter("unterwasser", 0.0)
	var sr: Vector3 = (st.sonne as Vector3).normalized()
	var punkt: Vector3 = spiel.kamera.position + sr * 100.0
	var hinten: bool = spiel.kamera.is_position_behind(punkt)
	bild.set_shader_parameter("sonne_uv", spiel.kamera.unproject_position(punkt) / get_viewport().get_visible_rect().size)
	bild.set_shader_parameter("strahlen", 0.0 if hinten or not spiel.hoch or regen else 0.8)

func _dinge(ort: Vector3) -> void:
	for i in k.ringe.size():
		var o: Dictionary = k.ringe[i]
		var n: Node3D = ring_knoten[i]
		n.visible = o.weg <= 0.0 and Vector2(o.x - ort.x, o.z - ort.z).length() < 260.0
		if n.visible:
			n.position = Vector3(o.x, o.h, o.z)
			# Ring steht quer zur Anfahrt
			n.rotation.y = -atan2(o.z - ort.z, o.x - ort.x)
	for i in k.perlen.size():
		var o: Dictionary = k.perlen[i]
		var n: Node3D = perlen_knoten[i]
		n.visible = o.weg <= 0.0 and Vector2(o.x - ort.x, o.z - ort.z).length() < 90.0
		if n.visible:
			n.position = Vector3(o.x, k.m.hoehe(o.x, o.z) + 0.7, o.z)
	for i in k.bojen.size():
		var p: Vector2 = k.bojen[i]
		var n: Node3D = bojen_knoten[i]
		n.visible = p.distance_to(Vector2(ort.x, ort.z)) < 140.0
		if n.visible:
			n.position = Vector3(p.x, k.m.hoehe(p.x, p.y), p.y)
