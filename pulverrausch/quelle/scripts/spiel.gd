extends Node3D
## Ablauf: Titel, Pistenwahl, Fahrt, Ergebnis. Kamera, Effekte, Speichern.

const DATEI := "user://pulverrausch-stand.cfg"

var zustand := "titel"
var nr := 0
var welt: Welt
var piste: Piste
var f: Fahrer
var modell: Dictionary
var kamera: Camera3D
var hud: Hud
var ton: Ton
var bild: ShaderMaterial
var spray: CPUParticles3D
var funken: CPUParticles3D
var schneefall: CPUParticles3D
var lawine_wolke: CPUParticles3D
var lawine_wand: Node3D
var spur: ImmediateMesh
var spur_punkte: Array = []
var bester := [0, 0, 0, 0]
var medaillen := [0, 0, 0, 0]
var geschafft := [false, false, false, false]
var hoch := true
var testlauf := false
var zeit := 0.0
var wackel := 0.0
var kam_richtung := 0.0
var grab_anteil := 0.0
var neu_rekord := false

func _ready() -> void:
	DisplayServer.window_set_title("Pulverrausch")
	var c := ConfigFile.new()
	var ton_an := true
	if c.load(DATEI) == OK:
		bester = c.get_value("s", "bester", bester)
		medaillen = c.get_value("s", "medaillen", medaillen)
		geschafft = c.get_value("s", "geschafft", geschafft)
		hoch = c.get_value("s", "hoch", true)
		ton_an = c.get_value("s", "ton", true)
	ton = Ton.new()
	add_child(ton)
	ton.an = ton_an
	kamera = Camera3D.new()
	kamera.far = 800.0
	add_child(kamera)
	var ebene := CanvasLayer.new()
	ebene.layer = 1
	add_child(ebene)
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bild = ShaderMaterial.new()
	bild.shader = preload("res://shader/bild.gdshader")
	rect.material = bild
	ebene.add_child(rect)
	var oben := CanvasLayer.new()
	oben.layer = 2
	add_child(oben)
	hud = Hud.new()
	hud.spiel = self
	hud.knopf.connect(_knopf)
	oben.add_child(hud)
	lade(0)

func offen(i: int) -> bool:
	return i < 2 or geschafft[i - 1]

func lade(i: int) -> void:
	nr = i
	if welt:
		welt.queue_free()
		for q in [modell.knoten, spray, funken, schneefall, lawine_wolke, lawine_wand]:
			q.queue_free()
		get_node("Spur").free()
	piste = Piste.new(i)
	f = Fahrer.new(piste)
	if zustand != "fahrt":
		f.s = 40.0
		f.y = piste.boden(0.0, 40.0)
	welt = Welt.new()
	add_child(welt)
	welt.baue(piste, hoch)
	modell = Modelle.fahrer(self)
	spray = _partikel(90, 0.6, 0.16, Color(1, 1, 1, 0.85), Vector3(0, -7, 0))
	spray.direction = Vector3(0, 1, 0.4)
	spray.spread = 35.0
	spray.initial_velocity_min = 2.0
	spray.initial_velocity_max = 7.0
	funken = _partikel(40, 0.35, 0.05, Color(1.0, 0.7, 0.2, 1.0), Vector3(0, -12, 0), true)
	funken.direction = Vector3(0, 0.4, 1)
	funken.spread = 45.0
	funken.initial_velocity_min = 3.0
	funken.initial_velocity_max = 9.0
	schneefall = _partikel(220 if hoch else 90, 3.0, 0.05, Color(1, 1, 1, 0.8), Vector3(0, -1.2, 0))
	schneefall.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	schneefall.emission_box_extents = Vector3(18, 8, 18)
	schneefall.spread = 180.0
	schneefall.initial_velocity_max = 1.0
	schneefall.emitting = true
	lawine_wolke = _partikel(160 if hoch else 70, 1.4, 3.2, Color(0.88, 0.9, 0.98, 0.7), Vector3(0, -3, 0))
	lawine_wolke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	lawine_wolke.emission_box_extents = Vector3(piste.breite + 6.0, 1.0, 2.0)
	lawine_wolke.direction = Vector3(0, 0.6, -1)
	lawine_wolke.spread = 30.0
	lawine_wolke.initial_velocity_min = 4.0
	lawine_wolke.initial_velocity_max = 12.0
	lawine_wand = Bau.knoten(self)
	var weiss := Bau.muster(Color(0.86, 0.88, 0.95), "fels", 6.0, 1.0)
	for k in 26:
		var q := Bau.teil(lawine_wand, Bau.brocken_netz(), weiss, Vector3(-piste.breite - 6.0 + k * (piste.breite * 2.0 + 12.0) / 25.0, 1.0 + (k % 3) * 0.8, (k % 4) * 0.9))
		q.scale = Vector3.ONE * (2.2 + (k % 5) * 0.5)
	spur = ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.name = "Spur"
	mi.mesh = spur
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.45, 0.55, 0.8, 0.45)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = sm
	add_child(mi)
	spur_punkte.clear()
	kam_richtung = 0.0
	get_viewport().scaling_3d_scale = 1.0 if hoch else 0.65
	get_viewport().msaa_3d = Viewport.MSAA_2X if hoch else Viewport.MSAA_DISABLED
	_bild_update(10.0)

func _partikel(anzahl: int, leben: float, groesse: float, farbe: Color, schwere: Vector3, leuchtet := false) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * groesse
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _punkt()
	if leuchtet:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	c.mesh = q
	c.amount = anzahl
	c.lifetime = leben
	c.color = farbe
	c.gravity = schwere
	c.scale_amount_min = 0.5
	c.scale_amount_max = 1.5
	c.local_coords = false
	c.emitting = false
	add_child(c)
	return c

var _punktbild: ImageTexture
func _punkt() -> ImageTexture:
	if _punktbild == null:
		var im := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
				im.set_pixel(x, y, Color(1, 1, 1, clampf(1.3 - d * 1.3, 0.0, 1.0)))
		_punktbild = ImageTexture.create_from_image(im)
	return _punktbild

func starte(i: int) -> void:
	zustand = "fahrt"
	lade(i)
	hud.loslassen()
	hud.melde(piste.d.name.to_upper(), 2.0)
	if i == 3:
		hud.melde("Nicht trödeln – die Lawine kommt!", 3.0)
	ton.spiele("tor")

func _speichere() -> void:
	if testlauf:
		return
	var c := ConfigFile.new()
	for k in ["bester", "medaillen", "geschafft", "hoch"]:
		c.set_value("s", k, get(k))
	c.set_value("s", "ton", ton.an)
	c.save(DATEI)

func _knopf(n: String) -> void:
	ton.spiele("piep", -8.0)
	if n.begins_with("piste:"):
		starte(int(n.substr(6)))
		return
	match n:
		"wahl":
			zustand = "wahl"
		"titel":
			zustand = "titel"
		"hilfe":
			zustand = "hilfe"
		"pause":
			zustand = "pause"
			hud.loslassen()
		"weiter":
			zustand = "fahrt"
		"nochmal":
			starte(nr)
			return
		"ton":
			ton.an = not ton.an
		"grafik":
			hoch = not hoch
			lade(nr)
	_speichere()

func _ereignisse() -> void:
	for ev in f.ereignisse:
		match ev[0]:
			"trick":
				hud.melde(ev[1], 1.6)
				ton.spiele("trick", -4.0)
			"kombo":
				hud.melde(ev[1], 1.6)
			"sprung":
				ton.spiele("sprung", -6.0)
			"landung":
				ton.spiele("landung", -4.0)
				wackel = maxf(wackel, 0.25)
				_stoss(30)
			"sturz":
				hud.melde(ev[1], 1.8)
				ton.spiele("sturz")
				wackel = 1.0
				_stoss(90)
				if OS.has_feature("web") and not testlauf:
					Input.vibrate_handheld(180)
			"muenze":
				ton.spiele("piep", -10.0)
			"tor":
				hud.melde(ev[1], 1.6)
				ton.spiele("tor")
			"ende":
				_abschluss()
	f.ereignisse.clear()

func _stoss(_n: int) -> void:
	spray.restart()
	spray.emitting = true
	_stoss_zeit = 0.3

var _stoss_zeit := 0.0

func _abschluss() -> void:
	neu_rekord = f.erfolg and f.punkte > bester[nr]
	if f.erfolg:
		bester[nr] = maxi(bester[nr], f.punkte)
		medaillen[nr] = maxi(medaillen[nr], f.medaille())
		geschafft[nr] = true
	_speichere()
	_ende_t = 1.4

var _ende_t := 0.0

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	var e := Eingabe.new()
	if zustand == "fahrt":
		zeit += dt
		e = hud.eingabe()
		if testlauf:
			e = f.auto()
		var n := ceili(dt / (1.0 / 90.0))
		for i in n:
			if testlauf and i > 0:
				e = f.auto()
			f.schritt(dt / n, e)
			_ereignisse()
		if _ende_t > 0.0:
			_ende_t -= dt
			if _ende_t <= 0.0:
				zustand = "ergebnis"
				hud.loslassen()
	if zustand != "pause":
		_bild_update(dt)
	_toene(e)

func _toene(e: Eingabe) -> void:
	var laut := {}
	var v := f.tempo()
	if zustand == "fahrt" and not f.fertig:
		laut.musik = [0.28, 1.0]
		laut.wind = [clampf(v / 40.0, 0.05, 0.8), 0.8 + v / 60.0]
		if not f.luft and f.rail.is_empty() and f.sturz <= 0.0:
			laut.kante = [clampf(f.kante * v / 30.0 + maxf(0.0, -e.stick.y) * v / 30.0, 0.0, 0.6), 0.9]
		if not f.rail.is_empty():
			laut.grind = [0.5, 1.0]
		if piste.d.id == "lawine":
			laut.grollen = [clampf(1.0 - (f.s - f.lawine) / 80.0, 0.1, 1.0), 1.0]
	elif zustand != "pause":
		laut.musik = [0.2, 0.9]
	ton.schleifen(laut)

func _bild_update(dt: float) -> void:
	var v := f.tempo()
	var w := 1.0 if dt >= 1.0 else 1.0 - exp(-10.0 * dt)
	var ort := Vector3(f.x, f.y, -f.s)
	# Fahrer ausrichten: Brett in Fahrtrichtung, in der Luft mit Drehung und Salto
	var n: Node3D = modell.knoten
	var gs := (piste.boden(f.x, f.s + 0.6) - piste.boden(f.x, f.s - 0.6)) / 1.2
	var gx := (piste.boden(f.x + 0.6, f.s) - piste.boden(f.x - 0.6, f.s)) / 1.2
	var hoch_ := Vector3.UP
	if not f.luft and f.sturz <= 0.0:
		hoch_ = Vector3(-clampf(gx, -1.2, 1.2), 1.0, clampf(gs, -1.2, 1.2)).normalized()
	var blick := Basis(Vector3.UP, -f.kurs - f.dreh if f.luft else -f.kurs)
	var kippung := Basis(Quaternion(Vector3.UP, hoch_))
	var b := kippung * blick
	if not f.luft and f.rail.is_empty():
		# in die Kurve legen
		b = b * Basis(Vector3.BACK, -clampf(hud.stick.x if not testlauf else 0.0, -1, 1) * 0.35 * minf(1.0, v / 15.0))
	var mitte := Vector3(0, 0.7, 0)
	if f.luft:
		b = b * Basis(Vector3.RIGHT, -f.salto)
	elif f.sturz > 0.0:
		b = b * Basis(Vector3.BACK, sin(f.sturz * 9.0) * 1.3 * minf(1.0, f.sturz)) * Basis(Vector3.UP, f.sturz * 5.0)
	n.transform = Transform3D(b, ort + mitte - b * mitte)
	grab_anteil = move_toward(grab_anteil, 1.0 if f.grab else 0.0, dt * 6.0)
	var hocke := maxf(f.laden, maxf(0.0, hud.stick.y if not f.luft else 0.0))
	if f.boostet:
		hocke = maxf(hocke, 0.6)
	Modelle.pose(modell, clampf(hocke + (0.25 if f.luft else 0.12), 0.0, 1.0), grab_anteil, f.balance if not f.rail.is_empty() else 0.0, zeit)
	n.visible = f.unverwundbar <= 0.0 or f.sturz > 0.0 or int(zeit * 12.0) % 2 == 0
	# Partikel
	_stoss_zeit -= dt
	var am_boden := not f.luft and f.rail.is_empty()
	spray.position = ort + Vector3(0, 0.15, 0)
	spray.emitting = _stoss_zeit > 0.0 or (am_boden and v > 7.0 and (f.kante > 0.18 or f.sturz > 0.0))
	funken.position = ort + Vector3(0, 0.05, 0)
	funken.emitting = not f.rail.is_empty()
	# Spur
	if am_boden and zustand == "fahrt":
		if spur_punkte.is_empty() or ort.distance_to(spur_punkte[-1][0]) > 0.6:
			spur_punkte.append([ort + Vector3(0, 0.03, 0), Vector3(cos(f.kurs), 0, sin(f.kurs)) * 0.16, false])
			if spur_punkte.size() > 120:
				spur_punkte.pop_front()
			_spur_zeichnen()
	elif not spur_punkte.is_empty():
		spur_punkte[-1][2] = true
	# Kamera
	kam_richtung = lerpf(kam_richtung, f.kurs * 0.45, w * 0.5)
	var zurueck := Vector3(-sin(kam_richtung), 0, cos(kam_richtung))
	var soll := ort + zurueck * (5.6 + v * 0.045) + Vector3(0, 2.5, 0)
	soll.y = maxf(soll.y, piste.boden(soll.x, -soll.z) + 1.6)
	if zustand in ["titel", "hilfe", "wahl"]:
		zeit += dt
		soll = ort + Vector3(sin(zeit * 0.25) * 5.0, 2.6, 5.5 + cos(zeit * 0.25) * 2.0)
	kamera.position = soll if dt >= 1.0 else Vector3(lerpf(kamera.position.x, soll.x, w), lerpf(kamera.position.y, soll.y, w * 0.8), soll.z)
	wackel = maxf(0.0, wackel - dt * 2.5)
	var zittern := wackel * 0.25 + maxf(0.0, v - 24.0) * 0.0025
	var ziel := ort + Vector3(sin(kam_richtung) * 5.0, 0.6, -cos(kam_richtung) * 6.0)
	ziel += Vector3(sin(zeit * 47.0), sin(zeit * 61.0), 0) * zittern
	kamera.look_at_from_position(kamera.position, ziel, Vector3.UP)
	kamera.fov = lerpf(kamera.fov, 62.0 + v * 0.65 + (8.0 if f.boostet else 0.0), w * 0.5)
	welt.berge.position = Vector3(kamera.position.x, kamera.position.y - 25.0, kamera.position.z)
	schneefall.position = kamera.position + Vector3(0, 2, -14)
	for i in piste.muenzen.size():
		var c: MeshInstance3D = welt.muenzen[i]
		c.visible = not piste.muenzen[i].weg
		c.rotation.y = zeit * 4.0 + i
	var lw: bool = piste.d.id == "lawine"
	lawine_wand.visible = lw
	lawine_wolke.emitting = lw
	if lw:
		var ls := maxf(f.lawine, -30.0)
		lawine_wand.position = Vector3(0, piste.grund(ls), -ls + 3.0)
		lawine_wolke.position = Vector3(0, piste.grund(ls) + 2.5, -ls)
	bild.set_shader_parameter("tempo", clampf((v - 14.0) / 18.0, 0.0, 1.0) + (0.5 if f.boostet else 0.0) if zustand == "fahrt" else 0.0)
	var uv := kamera.unproject_position(kamera.position + welt.sonne_richtung * 100.0) / get_viewport().get_visible_rect().size
	var sichtbar := 0.0 if kamera.is_position_behind(kamera.position + welt.sonne_richtung * 100.0) or not hoch else 1.0
	bild.set_shader_parameter("sonne_uv", uv)
	bild.set_shader_parameter("strahlen", sichtbar)

func _spur_zeichnen() -> void:
	spur.clear_surfaces()
	var da := false
	for i in spur_punkte.size() - 1:
		if not spur_punkte[i][2]:
			da = true
	if not da:
		return
	spur.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in spur_punkte.size() - 1:
		var a: Array = spur_punkte[i]
		var b: Array = spur_punkte[i + 1]
		if a[2]:
			continue
		for q in [a[0] - a[1], a[0] + a[1], b[0] - b[1], b[0] - b[1], a[0] + a[1], b[0] + b[1]]:
			spur.surface_add_vertex(q)
	spur.surface_end()

func _notification(n: int) -> void:
	if n == NOTIFICATION_APPLICATION_FOCUS_OUT and zustand == "fahrt" and not testlauf:
		zustand = "pause"
		hud.loslassen()
