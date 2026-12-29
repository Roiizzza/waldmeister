extends Node3D
## Ablauf: Titel, Pistenwahl, Startampel, Rennen, Ergebnis. Kamera, Effekte, Speichern.

const DATEI := "user://pulverrausch-stand.cfg"
const GEGNER := [
	{"name": "KIRA", "jacke": Color(0.15, 0.75, 0.25), "akzent": Color(1.0, 0.9, 0.1), "mut": 0.92, "x": -5.0},
	{"name": "TAREK", "jacke": Color(1.0, 0.5, 0.05), "akzent": Color(0.1, 0.1, 0.12), "mut": 1.02, "x": 4.0},
	{"name": "MO", "jacke": Color(0.45, 0.2, 0.9), "akzent": Color(0.3, 0.9, 1.0), "mut": 1.1, "x": 7.5},
]
## [Text, Schlüssel, Zielwert] – "platz" und "stuerze" zählen rückwärts
const AUFTRAEGE := {
	"park": [["Werde 1. oder 2.", "platz", 2], ["Stehe einen Backflip", "backflips", 1], ["3 Sekunden auf Rails", "rail_zeit", 3.0]],
	"wald": [["Werde 1. oder 2.", "platz", 2], ["4-mal KNAPP vorbei", "knapp", 4], ["Ohne Sturz ins Ziel", "stuerze", 0]],
	"eis": [["Werde Erster", "platz", 1], ["Stehe eine 360er-Drehung", "max_dreh", 360], ["Kombo x4", "max_kombo", 4]],
	"lawine": [["Komm lebend ins Ziel", "platz", 4], ["Stehe eine 540er-Drehung", "max_dreh", 540], ["Ohne Sturz ins Ziel", "stuerze", 0]],
}
const PLATZ_BONUS := [3000, 1500, 700, 0]

var zustand := "titel"
var nr := 0
var welt: Welt
var piste: Piste
var f: Fahrer
var modell: Dictionary
var rivalen: Array = []       # {f, modell, name}
var kamera: Camera3D
var hud: Hud
var ton: Ton
var bild: ShaderMaterial
var spray: CPUParticles3D
var spray_kante: CPUParticles3D
var funken: CPUParticles3D
var schneefall: CPUParticles3D
var feuerwerk: Array = []
var lawine_wolke: CPUParticles3D
var lawine_wand: Node3D
var spur: ImmediateMesh
var spur_punkte: Array = []
var schal: ImmediateMesh
var schal_punkte: Array = []
var marke: MeshInstance3D
var marke_stoff: StandardMaterial3D
var bester := [0, 0, 0, 0]
var medaillen := [0, 0, 0, 0]
var sterne := [0, 0, 0, 0]    # Bit je erfülltem Auftrag
var geschafft := [false, false, false, false]
var hoch := true
var hilfe := true
var testlauf := false
var zeit := 0.0
var countdown := 0.0
var wackel := 0.0
var blitz := 0.0
var frost := 0.0
var kam_richtung := 0.0
var grab_anteil := 0.0
var neu_rekord := false
var neue_sterne := 0
var restflug := 0.0           # Sekunden bis zur Landung
var zeitlupe := 1.0
var _fps_zeit := 0.0
var _fps_bilder := 0
var _stoss_zeit := 0.0
var _ende_t := 0.0
var _zahl := 0
var _start_taste := false

func _ready() -> void:
	DisplayServer.window_set_title("Pulverrausch")
	var c := ConfigFile.new()
	var ton_an := true
	if c.load(DATEI) == OK:
		bester = c.get_value("s", "bester", bester)
		medaillen = c.get_value("s", "medaillen", medaillen)
		sterne = c.get_value("s", "sterne", sterne)
		geschafft = c.get_value("s", "geschafft", geschafft)
		hoch = c.get_value("s", "hoch", true)
		hilfe = c.get_value("s", "hilfe", true)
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
		var weg: Array = [modell.knoten, spray, spray_kante, funken, schneefall, lawine_wolke, lawine_wand, marke]
		weg.append_array(feuerwerk)
		for r in rivalen:
			weg.append(r.modell.knoten)
		for q in weg:
			q.queue_free()
		get_node("Spur").free()
		get_node("Schal").free()
	piste = Piste.new(i)
	f = Fahrer.new(piste)
	f.landehilfe = hilfe
	if zustand == "titel" or zustand == "hilfe" or zustand == "wahl":
		f.s = 40.0
		f.y = piste.boden(0.0, 40.0)
	welt = Welt.new()
	add_child(welt)
	welt.baue(piste, hoch)
	modell = Modelle.fahrer(self)
	rivalen.clear()
	for g in GEGNER:
		var rf := Fahrer.new(Piste.new(i))
		rf.gegner = true
		rf.mut = g.mut
		rf.x = g.x
		rf.y = rf.p.boden(rf.x, rf.s)
		var rm := Modelle.fahrer(self, g.jacke, g.akzent)
		var l := Label3D.new()
		l.text = g.name
		l.font_size = 64
		l.pixel_size = 0.006
		l.outline_size = 16
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = Vector3(0, 2.3, 0)
		l.visibility_range_begin = 9.0   # nah dran würde der Name das Bild füllen
		rm.knoten.add_child(l)
		_ohne_schatten(rm.knoten)
		rivalen.append({"f": rf, "modell": rm, "name": g.name, "mut": g.mut})
	_effekte()
	spur_punkte.clear()
	schal_punkte.clear()
	kam_richtung = 0.0
	countdown = 0.0
	zeitlupe = 1.0
	blitz = 0.0
	frost = 0.0
	_ende_t = 0.0
	get_viewport().scaling_3d_scale = 1.0 if hoch else 0.65
	get_viewport().msaa_3d = Viewport.MSAA_2X if hoch else Viewport.MSAA_DISABLED
	_bild_update(10.0)

func _ohne_schatten(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D:
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ohne_schatten(c)

func _band(name_: String, farbe: Color) -> ImmediateMesh:
	var im := ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = im
	var m := StandardMaterial3D.new()
	m.albedo_color = farbe
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	add_child(mi)
	return im

func _effekte() -> void:
	spray = _partikel(70, 0.7, 0.22, Color(1, 1, 1, 0.85), Vector3(0, -7, 0))
	spray.direction = Vector3(0, 1, 0.2)
	spray.spread = 70.0
	spray.initial_velocity_min = 3.0
	spray.initial_velocity_max = 8.0
	spray_kante = _partikel(160 if hoch else 70, 0.75, 0.24, Color(0.97, 0.99, 1.0, 0.8), Vector3(0, -9, 0))
	spray_kante.spread = 20.0
	spray_kante.initial_velocity_min = 3.0
	spray_kante.initial_velocity_max = 9.0
	funken = _partikel(60, 0.4, 0.06, Color(1.0, 0.7, 0.2, 1.0), Vector3(0, -12, 0), true)
	funken.direction = Vector3(0, 0.4, 1)
	funken.spread = 45.0
	funken.initial_velocity_min = 3.0
	funken.initial_velocity_max = 10.0
	schneefall = _partikel(240 if hoch else 90, 3.0, 0.05, Color(1, 1, 1, 0.8), Vector3(0, -1.2, 0))
	schneefall.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	schneefall.emission_box_extents = Vector3(18, 8, 18)
	schneefall.spread = 180.0
	schneefall.initial_velocity_max = 1.0
	schneefall.emitting = true
	feuerwerk.clear()
	for farbe in [Color(1.0, 0.3, 0.5), Color(0.3, 0.9, 1.0), Color(1.0, 0.85, 0.2)]:
		var w := _partikel(90, 1.6, 0.35, farbe, Vector3(0, -5, 0), true)
		w.one_shot = true
		w.explosiveness = 0.95
		w.spread = 180.0
		w.initial_velocity_min = 6.0
		w.initial_velocity_max = 11.0
		feuerwerk.append(w)
	lawine_wolke = _partikel(170 if hoch else 70, 1.4, 3.4, Color(0.88, 0.9, 0.98, 0.7), Vector3(0, -3, 0))
	lawine_wolke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	lawine_wolke.emission_box_extents = Vector3(piste.breite + 6.0, 1.0, 2.0)
	lawine_wolke.direction = Vector3(0, 0.6, -1)
	lawine_wolke.spread = 30.0
	lawine_wolke.initial_velocity_min = 4.0
	lawine_wolke.initial_velocity_max = 13.0
	lawine_wand = Bau.knoten(self)
	var weiss := Bau.muster(Color(0.86, 0.88, 0.95), "fels", 6.0, 1.0)
	for k in 26:
		var q := Bau.teil(lawine_wand, Bau.brocken_netz(), weiss, Vector3(-piste.breite - 6.0 + k * (piste.breite * 2.0 + 12.0) / 25.0, 1.0 + (k % 3) * 0.8, (k % 4) * 0.9))
		q.scale = Vector3.ONE * (2.2 + (k % 5) * 0.5)
	spur = _band("Spur", Color.WHITE)
	schal = _band("Schal", Color.WHITE)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.62
	ring.outer_radius = 0.86
	ring.rings = 24
	ring.ring_segments = 6
	marke_stoff = StandardMaterial3D.new()
	marke_stoff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marke_stoff.no_depth_test = true
	marke_stoff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	marke = MeshInstance3D.new()
	marke.mesh = ring
	marke.material_override = marke_stoff
	marke.visible = false
	add_child(marke)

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
	var kurve := Gradient.new()
	kurve.set_color(0, Color.WHITE)
	kurve.set_color(1, Color(1, 1, 1, 0))
	c.color_ramp = kurve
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
	zustand = "start"
	lade(i)
	hud.loslassen()
	hud.meldungen.clear()
	countdown = 4.0
	_zahl = 4
	_start_taste = false
	neue_sterne = 0

func _los() -> void:
	zustand = "fahrt"
	if _start_taste:
		f.vs = 13.0
		f.boost = 0.6
		hud.melde("RAKETENSTART!", 1.5)
	ton.spiele("tor")
	if nr == 3:
		hud.melde("Die Lawine kommt!", 2.5)

func _speichere() -> void:
	if testlauf:
		return
	var c := ConfigFile.new()
	for k in ["bester", "medaillen", "sterne", "geschafft", "hoch", "hilfe"]:
		c.set_value("s", k, get(k))
	c.set_value("s", "ton", ton.an)
	c.save(DATEI)

func _knopf(n: String) -> void:
	ton.spiele("piep", -8.0)
	if n.begins_with("piste:"):
		starte(int(n.substr(6)))
		return
	match n:
		"wahl", "titel", "hilfe":
			zustand = n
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
		"landehilfe":
			hilfe = not hilfe
			f.landehilfe = hilfe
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
			"kombo", "pop", "wackel":
				hud.melde(ev[1], 1.4)
			"knapp":
				hud.melde(ev[1], 0.9)
				ton.spiele("kante", -4.0)
				wackel = maxf(wackel, 0.2)
			"sprung":
				ton.spiele("sprung", -6.0)
			"landung":
				ton.spiele("landung", -6.0 + f.stauchung * 6.0)
				wackel = maxf(wackel, 0.45 * f.stauchung)
				_stoss()
				_brumm(int(f.stauchung * 60.0))
			"sturz":
				hud.melde(ev[1], 1.8)
				ton.spiele("sturz")
				wackel = 1.0
				blitz = 1.0
				frost = 1.0
				_stoss()
				_brumm(180)
			"muenze":
				ton.spiele("piep", -10.0)
			"tor":
				hud.melde(ev[1], 1.6)
				ton.spiele("tor")
			"ende":
				_abschluss()
	f.ereignisse.clear()

func _brumm(ms: int) -> void:
	if ms > 10 and OS.has_feature("web") and not testlauf:
		Input.vibrate_handheld(ms)

func _stoss() -> void:
	spray.restart()
	spray.emitting = true
	_stoss_zeit = 0.3

func platz_jetzt() -> int:
	var n := 1
	for r in rivalen:
		var rf: Fahrer = r.f
		if rf.fertig and (not f.fertig or rf.endzeit < f.endzeit):
			n += 1
		elif not rf.fertig and not f.fertig and rf.s > f.s:
			n += 1
	return n

func auftrag_wert(a: Array) -> float:
	return float(f.platz if a[1] == "platz" else f.st[a[1]])

func auftrag_erfuellt(a: Array) -> bool:
	if a[1] == "platz":
		return f.platz <= a[2]
	if a[1] == "stuerze":
		return f.st.stuerze <= a[2]
	return auftrag_wert(a) >= a[2]

func _abschluss() -> void:
	f.platz = platz_jetzt()
	neue_sterne = 0
	if f.erfolg:
		f.punkte += PLATZ_BONUS[f.platz - 1]
		neu_rekord = f.punkte > bester[nr]
		bester[nr] = maxi(bester[nr], f.punkte)
		medaillen[nr] = maxi(medaillen[nr], f.medaille())
		geschafft[nr] = true
		var liste: Array = AUFTRAEGE[piste.d.id]
		for i in 3:
			if auftrag_erfuellt(liste[i]) and sterne[nr] & (1 << i) == 0:
				sterne[nr] |= 1 << i
				neue_sterne += 1
		for w in feuerwerk:
			w.position = Vector3(randf_range(-10, 10), f.y + randf_range(7, 12), -f.s - randf_range(12, 22))
			w.restart()
			w.emitting = true
	else:
		neu_rekord = false
	_speichere()
	_ende_t = 2.0

func _rivalen_schritt(dt: float) -> void:
	for r in rivalen:
		var rf: Fahrer = r.f
		# Gummiband: Gegner bleiben in Sichtweite
		var abstand := rf.s - f.s
		rf.mut = r.mut * (0.84 if abstand > 45.0 else (1.14 if abstand < -40.0 else 1.0))
		if not rf.fertig:
			rf.schritt(dt, rf.auto())
		else:
			rf.schritt(dt, Eingabe.new())
		rf.ereignisse.clear()
		# Rempeln
		if not f.luft and not rf.luft and f.rail.is_empty() and rf.sturz <= 0.0 and f.sturz <= 0.0 and not f.fertig:
			var d := Vector2(f.x - rf.x, f.s - rf.s)
			if d.length() < 0.9:
				var n := d.normalized() if d.length() > 0.05 else Vector2.RIGHT
				f.x += n.x * 0.45
				rf.x -= n.x * 0.45
				f.vx += n.x * 3.0
				rf.vx -= n.x * 3.0
				wackel = maxf(wackel, 0.35)
				hud.melde("Rempler: " + r.name, 0.8)
				ton.spiele("landung", -8.0)

## Flugbahn vorausrechnen: wo und wann kommt man auf?
func _landepunkt() -> void:
	restflug = 0.0
	marke.visible = false
	if not f.luft or zustand != "fahrt":
		return
	var t := 0.0
	var x := f.x
	var s := f.s
	var y := f.y
	var vy := f.vy
	while t < 3.5:
		t += 0.04
		vy -= Fahrer.G * 0.04
		x += f.vx * 0.04
		s += f.vs * 0.04
		y += vy * 0.04
		if vy < 0.0 and y <= piste.boden(x, s):
			break
	restflug = t
	if t < 0.25 or y > piste.boden(x, s) + 1.0:
		return
	var fehler := f.landung_fehler()
	var farbe := Color(0.2, 1.0, 0.4) if fehler < 0.5 else (Color(1.0, 0.85, 0.1) if fehler < 1.0 else Color(1.0, 0.15, 0.1))
	if piste.in_spalte(s):
		farbe = Color(1.0, 0.15, 0.1)
		y = piste.grund(s)
	else:
		y = piste.boden(x, s)
	marke.visible = true
	marke.position = Vector3(x, y + 0.12, -s)
	marke.scale = Vector3.ONE * (1.0 + t * 0.35)
	marke_stoff.albedo_color = Color(farbe, 0.75)

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	var e := Eingabe.new()
	if zustand == "start":
		e = hud.eingabe()
		countdown -= dt
		var z := ceili(countdown - 0.0)
		if z != _zahl and z <= 3 and z > 0:
			_zahl = z
			ton.spiele("piep")
		if e.a and countdown < 0.45:
			_start_taste = true
		if countdown <= 0.0 or testlauf:
			_los()
	elif zustand == "fahrt":
		_messe_leistung(dt)
		# Zeitlupe bei großen Tricks
		var gross: bool = f.luft and restflug > 0.45 and f.y - piste.grund(f.s) > 2.5 and (absf(f.dreh) > 2.0 or absf(f.salto) > 1.5 or f.grab)
		zeitlupe = move_toward(zeitlupe, 0.6 if gross else 1.0, dt * 3.0)
		var spiel_dt := dt * zeitlupe
		zeit += spiel_dt
		e = hud.eingabe()
		var n := ceili(spiel_dt / (1.0 / 90.0))
		for i in n:
			if testlauf:
				e = f.auto()
			f.schritt(spiel_dt / n, e)
			_ereignisse()
		for i in ceili(spiel_dt / (1.0 / 50.0)):
			_rivalen_schritt(spiel_dt / ceili(spiel_dt / (1.0 / 50.0)))
		if not f.fertig:
			f.platz = platz_jetzt()
		if _ende_t > 0.0:
			_ende_t -= dt
			if _ende_t <= 0.0:
				zustand = "ergebnis"
				hud.loslassen()
	if zustand != "pause":
		_bild_update(dt)
	_toene(e)

## Ruckelt es, wird automatisch auf "Schnell" geschaltet
func _messe_leistung(dt: float) -> void:
	if not hoch or testlauf:
		return
	_fps_zeit += dt
	_fps_bilder += 1
	if _fps_zeit >= 4.0:
		if _fps_bilder / _fps_zeit < 27.0:
			hoch = false
			welt.sparmodus()
			get_viewport().scaling_3d_scale = 0.65
			get_viewport().msaa_3d = Viewport.MSAA_DISABLED
			hud.melde("Grafik auf Schnell gestellt", 2.0)
		_fps_zeit = 0.0
		_fps_bilder = 0

func _toene(e: Eingabe) -> void:
	var laut := {}
	var v := f.tempo()
	if zustand == "fahrt" and not f.fertig:
		laut.musik = [0.3, 1.0 + (0.06 if f.boostet else 0.0)]
		laut.wind = [clampf(v / 40.0 + (0.25 if f.luft else 0.0), 0.05, 0.9), 0.8 + v / 60.0]
		if not f.luft and f.rail.is_empty() and f.sturz <= 0.0:
			laut.kante = [clampf(f.kante * v / 28.0, 0.0, 0.65), 0.8 + absf(f.neigung) * 0.25]
		if not f.rail.is_empty():
			laut.grind = [0.55, 0.9 + absf(f.balance) * 0.25]
		if piste.d.id == "lawine":
			laut.grollen = [clampf(1.0 - (f.s - f.lawine) / 80.0, 0.1, 1.0), 1.0]
	elif zustand != "pause":
		laut.musik = [0.2, 0.9]
	ton.schleifen(laut)

## Figur passend zur Physik hinstellen
func _stelle(fr: Fahrer, m: Dictionary, lenk: float, grab_a: float) -> void:
	var ort := Vector3(fr.x, fr.y, -fr.s)
	var p := fr.p
	var gs := (p.boden(fr.x, fr.s + 0.6) - p.boden(fr.x, fr.s - 0.6)) / 1.2
	var gx := (p.boden(fr.x + 0.6, fr.s) - p.boden(fr.x - 0.6, fr.s)) / 1.2
	var hoch_ := Vector3.UP
	if not fr.luft and fr.sturz <= 0.0 and fr.rail.is_empty():
		hoch_ = Vector3(-clampf(gx, -1.2, 1.2), 1.0, clampf(gs, -1.2, 1.2)).normalized()
	var gier := -fr.kurs - (fr.dreh if fr.luft else 0.0) + (PI if fr.switch_ else 0.0)
	gier -= fr.rutscht * 1.35 * (1.0 if lenk >= 0.0 else -1.0)
	if not fr.rail.is_empty() and fr.rail_quer:
		gier += PI / 2.0
	var b := Basis(Quaternion(Vector3.UP, hoch_))
	# Kurvenlage: genau der Kantenwinkel aus der Physik
	if not fr.luft and fr.rail.is_empty():
		b = b * Basis(Vector3(sin(fr.kurs), 0, -cos(fr.kurs)), fr.neigung * 0.62)
	b = b * Basis(Vector3.UP, gier)
	var mitte := Vector3(0, 0.7, 0)
	if fr.luft:
		b = b * Basis(Vector3.RIGHT, -fr.salto)
	elif fr.sturz > 0.0:
		b = b * Basis(Vector3.BACK, sin(fr.sturz * 9.0) * 1.3 * minf(1.0, fr.sturz)) * Basis(Vector3.UP, fr.sturz * 5.0)
	m.knoten.transform = Transform3D(b, ort + mitte - b * mitte)
	var hocke := maxf(fr.laden, fr.stauchung * 0.9)
	if fr.boostet:
		hocke = maxf(hocke, 0.6)
	var bal := fr.balance if not fr.rail.is_empty() else (sin(zeit * 22.0) * 0.5 * maxf(0.0, fr.stauchung - 0.6))
	Modelle.pose(m, clampf(hocke + (0.3 if fr.luft else 0.14), 0.0, 1.0), grab_a, bal, zeit)

func _bild_update(dt: float) -> void:
	var v := f.tempo()
	var w := 1.0 if dt >= 1.0 else 1.0 - exp(-10.0 * dt)
	var ort := Vector3(f.x, f.y, -f.s)
	var n: Node3D = modell.knoten
	grab_anteil = move_toward(grab_anteil, 1.0 if f.grab else 0.0, dt * 6.0)
	_stelle(f, modell, hud.stick.x if not testlauf else f.neigung, grab_anteil)
	n.visible = f.unverwundbar <= 0.0 or f.sturz > 0.0 or int(zeit * 12.0) % 2 == 0
	for r in rivalen:
		var rf: Fahrer = r.f
		_stelle(rf, r.modell, rf.neigung, 1.0 if rf.luft and rf.luftzeit > 0.3 and rf.vy > -2.0 else 0.0)
		r.modell.knoten.visible = rf.s - f.s < 80.0 and f.s - rf.s < 15.0 and not (zustand in ["titel", "wahl", "hilfe"])
	_landepunkt()
	# Schneefahnen
	_stoss_zeit -= dt
	var am_boden := not f.luft and f.rail.is_empty()
	spray.position = ort + Vector3(0, 0.15, 0)
	spray.emitting = _stoss_zeit > 0.0 or f.sturz > 0.6
	var seite := Vector3(cos(f.kurs), 0, sin(f.kurs))
	var nach_aussen := -signf(f.neigung if absf(f.neigung) > 0.05 else 1.0)
	spray_kante.position = ort + Vector3(0, 0.1, 0) + seite * nach_aussen * 0.35
	spray_kante.direction = (seite * nach_aussen + Vector3(0, 0.9, 0.5)).normalized()
	spray_kante.scale_amount_max = 0.6 + f.kante * 1.8
	spray_kante.initial_velocity_max = 4.0 + f.kante * 9.0
	spray_kante.emitting = am_boden and v > 6.0 and f.kante > 0.22 and f.sturz <= 0.0 and zustand == "fahrt"
	funken.position = ort + Vector3(0, 0.05, 0)
	funken.emitting = not f.rail.is_empty()
	# Spur im Schnee
	if am_boden and zustand == "fahrt":
		if spur_punkte.is_empty() or ort.distance_to(spur_punkte[-1][0]) > 0.6:
			spur_punkte.append([ort + Vector3(0, 0.035, 0), seite * (0.14 + f.kante * 0.2 + f.rutscht * 0.4), false, f.kante])
			if spur_punkte.size() > 160:
				spur_punkte.pop_front()
			_spur_zeichnen()
	elif not spur_punkte.is_empty():
		spur_punkte[-1][2] = true
	_schal_update(dt)
	# Kamera
	kam_richtung = lerpf(kam_richtung, f.kurs * 0.45, w * 0.5)
	var zurueck := Vector3(-sin(kam_richtung), 0, cos(kam_richtung))
	var abstand := 5.4 + v * 0.045 + (1.6 if f.luft and f.luftzeit > 0.35 else 0.0)
	var soll := ort + zurueck * abstand + Vector3(0, 2.4 - f.stauchung * 0.6, 0)
	soll.y = maxf(soll.y, piste.boden(soll.x, -soll.z) + 1.5)
	if zustand in ["titel", "hilfe", "wahl"]:
		zeit += dt
		soll = ort + Vector3(sin(zeit * 0.25) * 5.0, 2.6, 5.5 + cos(zeit * 0.25) * 2.0)
	elif zustand == "start":
		var k := clampf((countdown - 1.0) / 3.0, 0.0, 1.0)
		soll = soll.lerp(ort + Vector3(sin(k * 2.6) * 6.0, 1.8 + k, cos(k * 2.6) * 5.5), smoothstep(0.0, 1.0, k))
		dt = 10.0
	elif f.fertig and f.erfolg:
		soll = ort + Vector3(3.5, 2.0, -5.0)
	kamera.position = soll if dt >= 1.0 else Vector3(lerpf(kamera.position.x, soll.x, w), lerpf(kamera.position.y, soll.y, w * 0.8), lerpf(kamera.position.z, soll.z, w) if f.fertig else soll.z)
	wackel = maxf(0.0, wackel - dt * 2.5)
	var zittern := wackel * 0.25 + maxf(0.0, v - 24.0) * 0.0025
	var ziel := ort + Vector3(sin(kam_richtung) * 5.0, 0.6, -cos(kam_richtung) * 6.0)
	if zustand == "start" or (f.fertig and f.erfolg):
		ziel = ort + Vector3(0, 0.9, 0)
	ziel += Vector3(sin(zeit * 47.0), sin(zeit * 61.0), 0) * zittern
	kamera.look_at_from_position(kamera.position, ziel, Vector3.UP)
	# Kamera legt sich mit in die Kurve
	kamera.rotate_object_local(Vector3.BACK, -f.neigung * 0.07)
	kamera.fov = lerpf(kamera.fov, 62.0 + v * 0.65 + (9.0 if f.boostet else 0.0), w * 0.5)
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
		if zustand == "fahrt" and f.s - f.lawine < 30.0:
			wackel = maxf(wackel, (30.0 - (f.s - f.lawine)) / 60.0)
	# Bildeffekte
	blitz = maxf(0.0, blitz - dt * 2.0)
	frost = maxf(0.0, frost - dt * 0.7)
	var faehrt := zustand == "fahrt"
	bild.set_shader_parameter("tempo", clampf((v - 14.0) / 18.0, 0.0, 1.0) + (0.5 if f.boostet else 0.0) if faehrt else 0.0)
	bild.set_shader_parameter("linien", (clampf((v - 22.0) / 12.0, 0.0, 0.7) + (0.7 if f.boostet else 0.0)) if faehrt else 0.0)
	bild.set_shader_parameter("blitz", blitz)
	bild.set_shader_parameter("frost", frost)
	var uv := kamera.unproject_position(kamera.position + welt.sonne_richtung * 100.0) / get_viewport().get_visible_rect().size
	var sichtbar := 0.0 if kamera.is_position_behind(kamera.position + welt.sonne_richtung * 100.0) or not hoch else 1.0
	bild.set_shader_parameter("sonne_uv", uv)
	bild.set_shader_parameter("strahlen", sichtbar)

## Flatternder Schal
func _schal_update(dt: float) -> void:
	var anker: Vector3 = modell.knoten.transform * (modell.rumpf.position + Vector3(-0.05, 0.6, 0))
	if schal_punkte.is_empty() or dt >= 1.0:
		schal_punkte.clear()
		for i in 8:
			schal_punkte.append(anker + Vector3(0, -i * 0.04, i * 0.12))
	schal_punkte[0] = anker
	for i in range(1, 8):
		var wehen := Vector3(sin(zeit * 17.0 + i * 1.1) * 0.02 * i, sin(zeit * 13.0 + i) * 0.012 * i - 0.01, 0.06 + f.tempo() * 0.004)
		var q: Vector3 = schal_punkte[i] + wehen * minf(1.0, dt * 30.0)
		var vor: Vector3 = schal_punkte[i - 1]
		schal_punkte[i] = vor + (q - vor).limit_length(0.13)
	schal.clear_surfaces()
	if zustand in ["titel", "hilfe", "wahl", "start", "fahrt", "ergebnis"]:
		schal.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 7:
			var a: Vector3 = schal_punkte[i]
			var b: Vector3 = schal_punkte[i + 1]
			var q := Vector3(0, 0.075 - i * 0.006, 0)
			var farbe := Color(1.0, 0.8, 0.1) if i % 2 == 0 else Color(0.95, 0.2, 0.4)
			for pkt in [a - q, a + q, b - q, b - q, a + q, b + q]:
				schal.surface_set_color(farbe)
				schal.surface_add_vertex(pkt)
		schal.surface_end()

func _spur_zeichnen() -> void:
	spur.clear_surfaces()
	var da := false
	for i in spur_punkte.size() - 1:
		if not spur_punkte[i][2]:
			da = true
	if not da:
		return
	spur.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var anzahl := spur_punkte.size()
	for i in anzahl - 1:
		var a: Array = spur_punkte[i]
		var b: Array = spur_punkte[i + 1]
		if a[2]:
			continue
		var alt := float(i) / anzahl
		# dunkle Rinne, helle aufgeworfene Kante
		for streifen in [[-1.0, 0.55, Color(0.4, 0.52, 0.82, 0.5)], [0.55, 1.0, Color(1.0, 1.0, 1.0, 0.85)]]:
			var farbe: Color = streifen[2]
			farbe.a *= alt
			for q in [a[0] + a[1] * streifen[0], a[0] + a[1] * streifen[1], b[0] + b[1] * streifen[0], b[0] + b[1] * streifen[0], a[0] + a[1] * streifen[1], b[0] + b[1] * streifen[1]]:
				spur.surface_set_color(farbe)
				spur.surface_add_vertex(q)
	spur.surface_end()

func _notification(n: int) -> void:
	if n == NOTIFICATION_APPLICATION_FOCUS_OUT and zustand == "fahrt" and not testlauf:
		zustand = "pause"
		hud.loslassen()
