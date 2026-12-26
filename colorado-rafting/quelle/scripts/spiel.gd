extends Node3D
## Spielablauf: Steuerung, Hindernisse, Punkte, Kamera und Tageszeiten.

enum { START, FAHRT, PAUSE, ENDE }

# --- Hier lässt sich das Spielgefühl einstellen ---
const TEMPO_START := 18.0       ## m/s
const TEMPO_MAX := 32.0
const TEMPO_ZUWACHS := 0.0050   ## m/s pro gefahrenem Meter
const SCHUB_DAUER := 2.8
const SEITE_MAX := 14.0         ## seitliche Höchstgeschwindigkeit
const FLIEHKRAFT := 0.30         ## wie stark Kurven nach außen drücken
const SPRUNGKRAFT := 7.6
const ZIEHWEG := 15.0           ## Meter pro Bildschirmbreite Daumenweg

## Tageszeiten je Abschnitt: Richtung (Azimut, Höhe), Farben, Nebel
const ZEITEN := [
	{name="Morgen am Rim", az=48.0, el=38.0, sonne=Color(1.0, 0.93, 0.80), kraft=1.75, oben=Color(0.17, 0.42, 0.78), unten=Color(0.70, 0.82, 0.90), schein=Color(1.0, 0.92, 0.72), berg=Color(0.55, 0.33, 0.27), umg=Color(0.62, 0.70, 0.86), umk=0.62, nebel=Color(0.72, 0.76, 0.80), dichte=0.0022, staub=0.0},
	{name="Goldene Stunde", az=16.0, el=16.0, sonne=Color(1.0, 0.77, 0.50), kraft=2.1, oben=Color(0.33, 0.44, 0.60), unten=Color(0.97, 0.74, 0.52), schein=Color(1.0, 0.70, 0.36), berg=Color(0.50, 0.25, 0.18), umg=Color(0.80, 0.66, 0.60), umk=0.66, nebel=Color(0.93, 0.68, 0.48), dichte=0.0031, staub=0.15},
	{name="Staubsturm", az=-8.0, el=17.0, sonne=Color(1.0, 0.70, 0.38), kraft=1.5, oben=Color(0.80, 0.56, 0.34), unten=Color(0.96, 0.66, 0.36), schein=Color(1.0, 0.74, 0.36), berg=Color(0.72, 0.42, 0.24), umg=Color(0.92, 0.68, 0.48), umk=0.72, nebel=Color(0.93, 0.61, 0.33), dichte=0.0125, staub=0.9},
	{name="Abendrot", az=9.0, el=9.0, sonne=Color(1.0, 0.45, 0.22), kraft=2.1, oben=Color(0.16, 0.15, 0.36), unten=Color(0.98, 0.45, 0.24), schein=Color(1.0, 0.42, 0.16), berg=Color(0.26, 0.11, 0.15), umg=Color(0.62, 0.48, 0.66), umk=0.58, nebel=Color(0.78, 0.36, 0.26), dichte=0.0045, staub=0.1},
	{name="Mondnacht", az=-14.0, el=24.0, sonne=Color(0.62, 0.76, 1.0), kraft=1.25, oben=Color(0.015, 0.03, 0.09), unten=Color(0.10, 0.17, 0.30), schein=Color(0.55, 0.68, 0.95), berg=Color(0.03, 0.04, 0.08), umg=Color(0.32, 0.42, 0.72), umk=0.55, nebel=Color(0.09, 0.14, 0.25), dichte=0.0045, staub=0.0},
]

var zustand := START
var strecke := 0.0; var punkte := 0.0; var leben := 3; var ladung := 0.35; var kompass := 0.0
var gesammelt := 0; var knapp := 0; var rekord := 0; var ergebnis := 0; var neuer_rekord := false; var ton_an := true
var schub_zeit := 0.0
var kombo := 0; var kombo_zeit := 0.0; var tore := 0; var stuerze := 0; var rollen := 0
var autopilot := false     ## fährt selbst, für den Titelbildschirm und Tests

var _s := 20.0; var _s_start := 20.0; var _x := 0.0; var _vx := 0.0; var _ziel := 0.0
var _y := 0.0; var _vy := 0.0; var _luft := false; var _tempo := 8.0
var _rolle := 0.0; var _rolle_richtung := 1.0; var _wisch := 0.0; var _zeitlupe := 0.0; var _kante := 0.0; var _kam_y := 0.0; var _salto := 0.0; var _salto_an := false; var _hoch := 0.0; var _sprung_pause := 0.0; var _kam_roll := 0.0
var lenkung := Lenkung.new(); var gegner := []; var platz := 6; var ueberholt := 0; var saltos := 0
var _schutz := 0.0; var _wackeln := 0.0; var _dreh := 0.0; var _neig := Vector2.ZERO
var _finger := -1; var _finger_x := 0.0
var _dinge := []; var _naechstes := 0.0; var _spur := 0.0; var _boegen := []; var _abschnitt := 0
var _kam_x := 0.0; var _kam_gier := 0.0; var _fov := 72.0
var _rng := RandomNumberGenerator.new()
var _bildzeit := 0.0; var _bilder := 0; var _stufe := 0

var canyon: Canyon; var kajak: Kajak; var hud: Hud; var kielwasser: MeshInstance3D
var kamera: Camera3D; var spiegelbild: SubViewport; var spiegelkamera: Camera3D
var sonne: DirectionalLight3D; var umwelt: Environment; var umwelt_spiegel: Environment; var himmel: ShaderMaterial
var _mat_wasser: ShaderMaterial; var _mat_objekt: ShaderMaterial; var _mat_schaum: ShaderMaterial; var _mat_fels_stein: ShaderMaterial
var _netze := {}; var _klang := {}

static func mobil() -> bool: return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")

func _shader(name_: String, tex := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % name_)
	for k in tex: m.set_shader_parameter(k, load("res://assets/%s.png" % tex[k]))
	return m

func _ready() -> void:
	_rng.randomize(); _lade()
	get_viewport().scaling_3d_scale = 0.8 if mobil() else 1.0
	_baue_licht()
	var mf := _shader("fels", {fels="fels", sand="sand", schichten="schichten"})
	_mat_fels_stein = mf.duplicate(); _mat_fels_stein.set_shader_parameter("skala", 0.23); _mat_fels_stein.set_shader_parameter("sandig", 0.25); _mat_fels_stein.set_shader_parameter("helligkeit", 1.45)
	_mat_wasser = _shader("wasser", {karte="wasser", sand="sand"}); _mat_wasser.set_shader_parameter("spiegel", spiegelbild.get_texture())
	_mat_objekt = _shader("objekt", {fels="fels"}); _mat_schaum = _shader("schaum", {karte="wasser"})
	canyon = Canyon.new(); canyon.mat_fels = mf; canyon.mat_stein = _mat_fels_stein; canyon.mat_wasser = _mat_wasser; canyon.mat_blatt = _shader("blatt")
	for i in 5: canyon.bloecke.append(Formen.felsblock(31 + i * 7))
	canyon.busch = Formen.busch(); add_child(canyon)
	kajak = Kajak.new(); add_child(kajak); kajak.baue(_mat_objekt, _shader("flagge", {karte="wasser"}))
	kielwasser = _schaum(1, Vector2(3.6, 9.5)); add_child(kielwasser)
	_baue_netze(); _baue_gegner(); _baue_klang()
	hud = Hud.new(); hud.spiel = self; add_child(hud)
	hud.start_gewuenscht.connect(starte); hud.schub_gewuenscht.connect(schub); hud.pause_gewuenscht.connect(pause)
	hud.neigung_gewuenscht.connect(func(): lenkung.an = not lenkung.an; _speichere())
	hud.stufe_gewuenscht.connect(func(): lenkung.stufe = (lenkung.stufe + 1) % 3; _speichere())
	hud.ton_gewuenscht.connect(func(): ton_an = not ton_an; _ton(); _speichere())
	canyon.aktualisiere(_s, true); _ton()
	_bewege(0.016); _kamera(1.0); _licht()

func _baue_licht() -> void:
	himmel = _shader("himmel", {karte="wasser"})
	var sky := Sky.new(); sky.sky_material = himmel; sky.radiance_size = Sky.RADIANCE_SIZE_32; sky.process_mode = Sky.PROCESS_MODE_QUALITY
	umwelt = Environment.new(); umwelt.background_mode = Environment.BG_SKY; umwelt.sky = sky
	umwelt.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; umwelt.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	umwelt.fog_enabled = true; umwelt.fog_sky_affect = 0.0; umwelt.fog_sun_scatter = 0.35
	umwelt_spiegel = umwelt.duplicate(); umwelt_spiegel.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	umwelt.tonemap_mode = Environment.TONE_MAPPER_FILMIC; umwelt.tonemap_white = 2.6; umwelt.tonemap_exposure = 1.12
	umwelt.glow_enabled = true; umwelt.glow_intensity = 0.55; umwelt.glow_bloom = 0.04; umwelt.glow_hdr_threshold = 1.0
	umwelt.adjustment_enabled = true; umwelt.adjustment_saturation = 1.08; umwelt.adjustment_contrast = 1.04
	sonne = DirectionalLight3D.new(); sonne.shadow_enabled = true; sonne.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sonne.directional_shadow_max_distance = 95.0; sonne.directional_shadow_fade_start = 0.7; sonne.shadow_bias = 0.08; sonne.shadow_normal_bias = 2.0; sonne.shadow_opacity = 0.88; add_child(sonne)
	kamera = Camera3D.new(); kamera.environment = umwelt; kamera.far = 420; kamera.near = 0.3; kamera.keep_aspect = Camera3D.KEEP_HEIGHT; add_child(kamera); kamera.make_current()
	spiegelbild = SubViewport.new(); spiegelbild.render_target_update_mode = SubViewport.UPDATE_ALWAYS; spiegelbild.positional_shadow_atlas_size = 0; add_child(spiegelbild)
	spiegelkamera = Camera3D.new(); spiegelkamera.environment = umwelt_spiegel; spiegelkamera.cull_mask = 1; spiegelkamera.far = 420; spiegelkamera.near = 0.3; spiegelbild.add_child(spiegelkamera); spiegelkamera.make_current()
	_groesse(); get_viewport().size_changed.connect(_groesse)

func _groesse() -> void:
	var g := Vector2(get_window().size); var h := clampf(g.y * 0.4, 320.0, 800.0)
	spiegelbild.size = Vector2i(int(h * g.x / maxf(g.y, 1.0)), int(h))

func _schaum(art: int, gr: Vector2) -> MeshInstance3D:
	var m: ShaderMaterial = _mat_schaum.duplicate(); m.set_shader_parameter("art", art)
	var i := MeshInstance3D.new(); i.mesh = Formen.flaeche(gr.x, gr.y, 12, 16); i.material_override = m; i.layers = 2
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.extra_cull_margin = 2.0
	return i

func _o(farbe: Color, abrieb := 0.3, rau := 0.5, metall := 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = _mat_objekt.duplicate(); m.set_shader_parameter("farbe", farbe); m.set_shader_parameter("abrieb", abrieb); m.set_shader_parameter("rau", rau); m.set_shader_parameter("metall", metall); return m

func _baue_netze() -> void:
	# Baumstamm
	var p := []; var r := []
	for i in 12: p.append(Vector3((i - 5.5) * 0.42, 0.05 * sin(i * 1.7), 0.06 * cos(i * 2.1))); r.append(0.29 + 0.04 * sin(i * 2.3) - (0.05 if i in [0, 11] else 0.0))
	_netze.stamm = Formen.ring(p, r, 12); _netze.ast = Formen.ring([Vector3.ZERO, Vector3(0.15, 0.4, 0.1), Vector3(0.4, 0.72, 0.1)], [0.09, 0.06, 0.03], 8)
	_netze.stamm_mat = _o(Color(0.40, 0.29, 0.20), 0.55, 0.95); _netze.stamm_mat.set_shader_parameter("relief", 1.3)
	# Feldflasche, Rettungsring, Kompass
	_netze.flasche = Formen.ring([Vector3(0, 0, -0.13), Vector3(0, 0, -0.11), Vector3(0, 0, 0.11), Vector3(0, 0, 0.13)], [0.33, 0.42, 0.42, 0.33], 28); _netze.flasche_mat = _o(Color(1.0, 0.72, 0.16), 0.08, 0.35, 0.0)
	_netze.hals = Formen.ring([Vector3(0, 0.40, 0), Vector3(0, 0.52, 0), Vector3(0, 0.53, 0), Vector3(0, 0.66, 0)], [0.09, 0.09, 0.13, 0.13], 14); _netze.messing = _o(Color(0.95, 0.68, 0.28), 0.15, 0.25, 0.7)
	_netze.band = Formen.ring([Vector3(0, 0, -0.05), Vector3(0, 0, 0.05)], 0.44, 28); _netze.leder = _o(Color(0.62, 0.10, 0.04), 0.1, 0.7)
	var q := []
	for i in 40: q.append(Vector3(cos(TAU * i / 40), sin(TAU * i / 40), 0) * 0.42)
	_netze.reifen = Formen.ring(q, 0.17, 14, true); _netze.reif_mat = _o(Color(0.95, 0.30, 0.08), 0.1, 0.45); _netze.weiss = _o(Color(0.95, 0.93, 0.86), 0.12, 0.5)
	var b := []
	for i in 7: b.append(Vector3(cos(-0.3 + i * 0.1), sin(-0.3 + i * 0.1), 0) * 0.42)
	_netze.reifband = Formen.ring(b, 0.18, 14)
	_netze.dose = Formen.ring([Vector3(0, 0, -0.09), Vector3(0, 0, -0.07), Vector3(0, 0, 0.08), Vector3(0, 0, 0.11)], [0.42, 0.46, 0.46, 0.42], 30); _netze.blatt = Formen.ring([Vector3(0, 0, 0.11), Vector3(0, 0, 0.12)], 0.37, 30)
	var stange := CylinderMesh.new(); stange.top_radius = 0.045; stange.bottom_radius = 0.045; stange.height = 1.0; stange.radial_segments = 10; _netze.stange = stange
	_netze.tor_mat = _o(Color(0.05, 0.75, 0.25), 0.05, 0.35); _netze.seil_mat = _o(Color(0.10, 0.09, 0.08), 0.1, 0.8); _netze.tor_mat.set_shader_parameter("leuchten", 0.35)
	for k in ["flasche_mat", "messing", "reif_mat", "weiss"]: _netze[k].set_shader_parameter("leuchten", 0.38)
	_netze.nadel = Formen.ring([Vector3(0, -0.28, 0.14), Vector3(0, 0, 0.14), Vector3(0, 0.28, 0.14)], [0.004, 0.06, 0.004], 4)

## Fünf Gegner fahren die sichere Spur; wer vorn ist, wird langsamer, wer hinten ist, holt auf.
const GEGNERFARBEN := [Color(1.0, 0.30, 0.03), Color(0.95, 0.06, 0.32), Color(0.98, 0.80, 0.05), Color(0.10, 0.62, 0.95), Color(0.95, 0.95, 0.92)]
func _baue_gegner() -> void:
	kajak._paddel.position = Vector3(0, 0.82, -0.32); kajak.animiere(0.016, 0.0, false)
	var netze := kajak.fasse_zusammen()
	var mat: ShaderMaterial = _mat_objekt.duplicate(); mat.set_shader_parameter("vertexfarbe", 1.0); mat.set_shader_parameter("abrieb", 0.1); mat.set_shader_parameter("rau", 0.3); mat.set_shader_parameter("relief", 0.1)
	for i in 5:
		var k := Node3D.new(); add_child(k)
		Formen.instanz(k, Kajak.faerbe(netze[0], GEGNERFARBEN[i]), mat)
		var ob := Formen.instanz(k, Kajak.faerbe(netze[1], GEGNERFARBEN[i]), mat)
		var w := _schaum(1, Vector2(3.0, 7.0)); k.add_child(w); w.position.z = 4.4
		gegner.append({knoten=k, oben=ob, welle=w, s=0.0, x=0.0, y=0.0, vy=0.0, luft=false, tempo=8.0, vorn=true, stoss=0.0, seite=(i - 2) * 0.35, takt=i * 1.3, sx=0.0, angriff=0.0})

var _angriff_in := 14.0
func _bewege_gegner(dt: float) -> void:
	var vorn := 0
	# Wer führt oder fast führt, wird regelmäßig angegriffen
	if zustand == FAHRT:
		_angriff_in -= dt
		if _angriff_in <= 0:
			_angriff_in = randf_range(9.0, 15.0); var wer = null
			for o in gegner:
				if o.s < _s - 3.0 and (wer == null or o.s > wer.s): wer = o
			if wer != null: wer.angriff = 9.0; wer.s = maxf(wer.s, _s - 16.0); hud.melde("Angriff von hinten!", Hud.KNOCHEN)
	for i in gegner.size():
		var o = gegner[i]; var k: Node3D = o.knoten
		k.visible = zustand != START and absf(o.s - _s) < 260.0
		if zustand == START: continue
		var ab: float = o.s - _s; var grund := minf(TEMPO_START + strecke * TEMPO_ZUWACHS, TEMPO_MAX)
		# Abstand regeln: jeder hat vor dem Spieler seinen Wunschabstand, der langsam schrumpft
		var soll := grund * (0.955 - 0.012 * i)
		if ab > 60.0 + i * 14.0: soll = grund * 0.80
		elif ab < -9.0 - i * 5.0: soll = _tempo * 1.03 + 1.0
		elif ab < 0.0: soll = minf(grund * 0.97, _tempo * 0.985)
		if o.angriff > 0:
			o.angriff -= dt; soll = maxf(_tempo, grund * 0.8) * 1.22
			if ab > 12.0: o.angriff = 0.0
		if zustand == ENDE: soll = grund
		o.tempo = lerpf(o.tempo, soll, 1.0 - exp(-dt * 1.2)); var s0: float = o.s; o.s += o.tempo * dt / Fluss.laenge(o.s)
		var bw := Fluss.breite(o.s) - 0.8
		o.stoss = move_toward(o.stoss, 0.0, dt * 9.0)
		var zx := clampf(_spur_bei(o.s + o.tempo * 0.2) + o.seite, -bw, bw); var alt: float = o.x
		# nicht im Spieler parken: seitlich ausweichen
		if absf(ab) < 7.0 and absf(zx - _x) < 1.5: zx = clampf(_x + (1.6 if o.x >= _x else -1.6), -bw, bw)
		o.x = clampf(o.x + (clampf((zx - o.x) * 3.2, -9.0, 9.0) + o.stoss) * dt, -bw, bw); o.sx = lerpf(o.sx, (o.x - alt) / maxf(dt, 0.001), 1.0 - exp(-dt * 8.0))
		var gx: float = Fluss.mitte(o.s) + o.x; var wy: float = Fluss.pegel(o.s) + Fluss.welle(gx, o.s)
		if Fluss.kante(s0) <= o.s and Fluss.kante(s0) > s0: o.luft = true; o.vy = 3.4
		if o.luft: o.vy -= 15.0 * dt; o.y += o.vy * dt; o.luft = o.y > wy
		if not o.luft: o.y = lerpf(maxf(o.y, wy - 0.6), wy, 1.0 - exp(-dt * 12.0)); o.vy = 0.0
		var nick: float = clampf(o.vy * 0.06, -0.6, 0.4) if o.luft else atan((Fluss.welle(gx, o.s + 1.3) - Fluss.welle(gx, o.s - 1.3)) / 2.6)
		k.position = Vector3(gx, o.y - 0.1, -o.s); k.rotation = Vector3(nick, -atan(Fluss.steigung(o.s)) - o.sx * 0.05, -o.sx * 0.05)
		o.takt += dt * 8.0; o.oben.rotation = Vector3(0, cos(o.takt) * 0.16, sin(o.takt) * 0.20)
		o.welle.visible = not o.luft; o.welle.material_override.set_shader_parameter("wild", Fluss.wild(o.s - 4.0))
		if zustand != FAHRT: continue
		if o.s > _s: vorn += 1
		if o.vorn and ab < -1.5: o.vorn = false; ueberholt += 1; _spiele("fund", 0.8); _bonus(80, "Überholt")
		elif not o.vorn and ab > 3.0: o.vorn = true
		if absf(ab) < 2.7 and absf(o.x - _x) < 0.85 and absf(o.y - _y) < 0.9:   # Rempler
			var r := 1.0 if o.x >= _x else -1.0
			if absf(o.stoss) < 1.0: _spiele("stoss", 1.5); _bonus(30, "Rempler"); _wackeln = maxf(_wackeln, 0.4); _spritz(14)
			o.stoss = r * 8.0; _vx -= r * 2.2; o.tempo *= 0.93
	if zustand == FAHRT:
		if vorn + 1 != platz and vorn == 0: hud.melde("Du führst!", Hud.GOLD)
		platz = vorn + 1

func _baue_klang() -> void:
	for n in ["platsch", "stoss", "fund", "leben", "tor", "schub", "ende"]:
		var a := AudioStreamPlayer.new(); a.stream = load("res://assets/%s.wav" % n); a.volume_db = -5; a.max_polyphony = 3; add_child(a); _klang[n] = a
	for n in ["fluss", "musik"]:
		var a := AudioStreamPlayer.new(); a.stream = load("res://assets/%s.ogg" % n); a.stream.loop = true; a.volume_db = -11 if n == "fluss" else -13; add_child(a); a.play(); _klang[n] = a

func _ton() -> void: AudioServer.set_bus_mute(0, not ton_an)
func _spiele(n: String, hoehe := 1.0) -> void: _klang[n].pitch_scale = hoehe; _klang[n].play()

# ---------------------------------------------------------------- Eingabe
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			if hud.beruehrt(e.position): return
			_finger = e.index; _finger_x = e.position.x; _wisch = 0.0; _hoch = 0.0
		elif e.index == _finger: _finger = -1
	elif e is InputEventScreenDrag and e.index == _finger and zustand == FAHRT:
		_hoch += e.relative.y; _pruefe_hoch()
		if not lenkung.aktiv(): _ziel += (e.position.x - _finger_x) / minf(get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y * 0.6) * ZIEHWEG
		if _luft: _wisch += e.position.x - _finger_x; _pruefe_wisch()
		_finger_x = e.position.x
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_SPACE, KEY_ENTER]:
			if zustand == FAHRT: schub()
			elif zustand == PAUSE: pause()
			else: starte()
		elif e.keycode in [KEY_UP, KEY_W]: springe()
		elif e.keycode == KEY_R: _starte_rolle(1.0 if _vx >= 0 else -1.0)
		elif e.keycode in [KEY_ESCAPE, KEY_P]: pause()

func _notification(was: int) -> void:
	if was == NOTIFICATION_APPLICATION_PAUSED or was == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if zustand == FAHRT and mobil(): pause()
	elif was == NOTIFICATION_WM_GO_BACK_REQUEST:
		if zustand == FAHRT: pause()
		else: get_tree().quit()

func starte() -> void:
	for d in _dinge: d.knoten.queue_free()
	_dinge.clear()
	for b in _boegen: b.queue_free()
	_boegen.clear(); _spuren.clear()
	zustand = FAHRT; strecke = 0; punkte = 0; leben = 3; ladung = 0.35; kompass = 0; gesammelt = 0; knapp = 0; kombo = 0; kombo_zeit = 0; tore = 0; stuerze = 0; rollen = 0; saltos = 0; ueberholt = 0; platz = 6; _rolle = 0; _salto_an = false; _sprung_pause = 0; lenkung.eiche(); _zeitlupe = 0; schub_zeit = 0; _schutz = 0; _abschnitt = 0
	_s = 20.0; _s_start = _s; _x = 0; _vx = 0; _ziel = 0; _tempo = 8.0; _dreh = 0; _kante = Fluss.kante(_s); _kam_y = 0; _y = 0; _vy = 0; _luft = false; _spur = 0; _naechstes = _s + 48.0; _finger = -1
	for i in gegner.size(): var o = gegner[i]; o.s = _s + 16.0 + i * 30.0; o.angriff = 0.0; o.x = -2.5 if i % 2 else 2.5; o.y = 0.0; o.vy = 0.0; o.vorn = true; o.stoss = 0.0; o.tempo = 6.0
	canyon.aktualisiere(_s, true); _kamera(1.0); hud.neu(); hud.ansage(ZEITEN[0].name, "Abschnitt 1"); _spiele("platsch")

func pause() -> void:
	if zustand == FAHRT: zustand = PAUSE; _finger = -1
	elif zustand == PAUSE: zustand = FAHRT; lenkung.eiche()

func schub() -> void:
	if zustand != FAHRT or ladung < 1.0 or schub_zeit > 0: return
	schub_zeit = SCHUB_DAUER; _spiele("schub"); hud.melde("Volle Kraft!", Hud.GOLD)

# ---------------------------------------------------------------- Ablauf
func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	lenkung.lies(dt)
	if zustand == PAUSE: return
	_zeitlupe = maxf(0.0, _zeitlupe - dt)
	if _zeitlupe > 0: dt *= 0.45
	Fluss.zeit = fmod(Fluss.zeit + dt, 3600.0)
	RenderingServer.global_shader_parameter_set("fluss_zeit", Fluss.zeit)
	_bewege(dt)
	if zustand == FAHRT: _erzeuge(); _pruefe(dt)
	_bewege_gegner(dt)
	if zustand == FAHRT: pass
	elif zustand == START and _s > 215.0: _s = 20.0; _kam_y = 0; canyon.aktualisiere(_s, true); _kamera(1.0)
	canyon.aktualisiere(_s); _kamera(dt); _licht(); _leistung(dt)

func _bewege(dt: float) -> void:
	var soll := 8.0
	if zustand == FAHRT:
		soll = minf(TEMPO_START + strecke * TEMPO_ZUWACHS, TEMPO_MAX)
		soll *= 1.0 + 0.16 * Fluss.wild(_s)
		if schub_zeit > 0: soll = soll * 1.45 + 3.0
	elif zustand == ENDE: soll = 3.0
	_tempo = lerpf(_tempo, soll, 1.0 - exp(-dt * (2.6 if soll > _tempo else 1.4)))
	_s += _tempo * dt / Fluss.laenge(_s); _sprung_pause = maxf(0.0, _sprung_pause - dt)
	if zustand == FAHRT:
		var ds := _tempo * dt / Fluss.laenge(_s); strecke += ds; punkte += ds * (2.0 if kompass > 0 else 1.0)
		if schub_zeit > 0: schub_zeit -= dt; ladung = maxf(0.0, schub_zeit / SCHUB_DAUER)
		else: ladung = minf(1.0, ladung + dt * 0.012)
		kombo_zeit = maxf(0.0, kombo_zeit - dt)
		if kombo_zeit <= 0: kombo = 0
		kompass = maxf(0.0, kompass - dt); _schutz = maxf(0.0, _schutz - dt)
	# Quer zur Strömung: Feder zum Daumenziel, Fliehkraft in Kurven
	var rand := Fluss.breite(_s) - 0.7
	if autopilot or zustand == START: _ziel = _spur_bei(_s + _tempo * 0.22) + Fluss.kurve(_s) * _tempo * _tempo * FLIEHKRAFT / 5.2 if zustand == FAHRT else sin(_s * 0.05) * 1.6
	var taste := Input.get_axis("ui_left", "ui_right")
	if taste != 0.0 and zustand == FAHRT: _ziel = _x + taste * 2.4
	_ziel = clampf(_ziel, -rand, rand)
	var steuer := 0.45 if _luft else 1.0
	var soll_vx := clampf((_ziel - _x) * 5.2, -SEITE_MAX, SEITE_MAX)
	if zustand == FAHRT and lenkung.aktiv() and not autopilot and taste == 0.0: soll_vx = lenkung.wert() * SEITE_MAX; _ziel = _x
	_vx = lerpf(_vx, soll_vx, 1.0 - exp(-dt * 8.0 * steuer))
	# Fliehkraft trägt das Kajak in Kurven nach außen
	var flieh := -Fluss.kurve(_s) * _tempo * _tempo * FLIEHKRAFT if zustand == FAHRT and not _luft else 0.0
	_x += (_vx + flieh) * dt
	if absf(_x) > rand:
		_x = signf(_x) * rand
		if zustand == FAHRT: _tempo *= 1.0 - dt * 0.9; _wackeln = maxf(_wackeln, 0.3)
	# Höhe
	var w := Fluss.welle(Fluss.mitte(_s) + _x, _s) + Fluss.pegel(_s)
	if _kante > 0 and _s >= _kante:   # über die Wasserfallkante
		_kante = Fluss.kante(_s + 1.0)
		if zustand == FAHRT:
			if not _luft: _y = maxf(_y, w); _wisch = 0.0
			_luft = true; _vy = maxf(_vy, 0.0) + 3.6; _zeitlupe = 0.5; stuerze += 1; _spiele("schub", 0.8); _bonus(100, "Wasserfall")
	if _luft:
		_vy -= 15.0 * dt; _y += _vy * dt
		if _y <= w: _luft = false; _y = w; _wackeln = maxf(_wackeln, clampf(-_vy * 0.075, 0.25, 0.9)); _spritz(26 + int(clampf(-_vy * 3.0, 0, 34))); _vy = 0; _spiele("platsch", 0.85)
	else: _y = lerpf(_y, w, 1.0 - exp(-dt * 12.0))
	# Lage
	var cx := Fluss.mitte(_s) + _x; var st := Fluss.steigung(_s)
	var gier := -atan(st) - _vx * 0.045
	_dreh = lerpf(_dreh, 0.0, 1.0 - exp(-dt * 2.2))
	var nick := atan((Fluss.welle(cx, _s + 1.3) - Fluss.welle(cx, _s - 1.3)) / 2.6) if not _luft else clampf(_vy * 0.065, -0.62, 0.4)
	var roll := atan((Fluss.welle(cx + 0.9, _s) - Fluss.welle(cx - 0.9, _s)) / 1.8) - _vx * 0.045 - Fluss.kurve(_s) * _tempo * _tempo * 0.022
	_neig = _neig.lerp(Vector2(nick + (0.07 if schub_zeit > 0 else 0.0), roll), 1.0 - exp(-dt * 9.0))
	if zustand == ENDE: _neig.y = lerpf(_neig.y, 2.7, dt * 5.0)
	if _rolle > 0:
		_rolle -= dt / 0.55
		if _rolle <= 0: _rolle = 0.0; rollen += 1; ladung = minf(1.0, ladung + 0.2) if schub_zeit <= 0 else ladung; _bonus(75, "Fassrolle")
	var dreh_roll := -_rolle_richtung * TAU * smoothstep(0.0, 1.0, 1.0 - _rolle) if _rolle > 0 else 0.0
	var salto := 0.0
	if _salto_an:
		_salto += dt / 0.7
		if _salto >= 1.0: _salto_an = false; saltos += 1; ladung = minf(1.0, ladung + 0.25) if schub_zeit <= 0 else ladung; _bonus(100, "Salto")
		else: salto = TAU * smoothstep(0.0, 1.0, _salto)
	kajak.position = Vector3(cx, _y - 0.10, -_s); kajak.rotation = Vector3(_neig.x + salto, gier + _dreh, _neig.y + dreh_roll)
	kajak.visible = _schutz <= 0 or fmod(_schutz, 0.2) > 0.07 or zustand != FAHRT
	kajak.lenkung = clampf(_vx / 6.0, -1, 1); kajak.schub = move_toward(kajak.schub, 1.0 if schub_zeit > 0 else 0.0, dt * 5.0)
	kajak.animiere(dt, _tempo, _luft)
	kajak.gischt.emitting = not _luft and (_tempo > 10.0 or absf(_vx) > 2.0); kajak.gischt.speed_scale = 0.7 + _tempo * 0.03
	var hinten := _s - 5.0; kielwasser.position = Vector3(cx + (Fluss.mitte(hinten) - Fluss.mitte(_s)) * 0.9 - _vx * 0.18, Fluss.pegel(hinten), -hinten); kielwasser.rotation.y = gier * 0.8
	kielwasser.material_override.set_shader_parameter("wild", Fluss.wild(hinten)); kielwasser.material_override.set_shader_parameter("staerke", clampf(_tempo / 14.0, 0.2, 1.0) * (0.0 if _luft else 1.0))

func _spritz(n: int, ort := Vector3.INF) -> void:
	var c: CPUParticles3D = kajak.gischt.duplicate(); c.amount = n; c.one_shot = true; c.explosiveness = 0.9; c.initial_velocity_min = 3.0; c.initial_velocity_max = 7.5; c.emission_box_extents = Vector3(1.2, 0.1, 1.6)
	c.scale_amount_max = 2.6; add_child(c); c.position = (kajak.position + Vector3(0, 0.3, -0.6)) if ort == Vector3.INF else ort; c.emitting = true
	c.finished.connect(c.queue_free)

# ---------------------------------------------------------------- Hindernisse
var _spuren := []   # sichere Fahrspur als [s, x], dort liegt nie ein Hindernis
func _spur_bei(s: float) -> float:
	var vor := [_s - 10.0, 0.0]
	for p in _spuren:
		if p[0] >= s: return lerpf(vor[1], p[1], smoothstep(vor[0], p[0], s))
		vor = p
	return vor[1]

func _erzeuge() -> void:
	while _naechstes < _s + 190.0:
		var s := _naechstes; var hart := clampf((s - _s_start) / 2600.0, 0.0, 1.0); var b := Fluss.breite(s)
		var schritt := lerpf(15.0, 13.0, hart) + _rng.randf_range(-1.0, 2.5)
		var alt := _spur; _spur = clampf(_spur + _rng.randf_range(-1.0, 1.0) * lerpf(4.6, 6.4, hart), -b + 1.6, b - 1.6)
		while not _spuren.is_empty() and _spuren[0][0] < _s - 30.0: _spuren.pop_front()
		if _spuren.is_empty(): _spuren.append([_s, _x])
		_spuren.append([s, _spur])
		var kn := Fluss.kante(s - 40.0); var nah_fall := s > kn - 9.0 and s < kn + 40.0
		var nah_tor := absf(fposmod(s - _s_start + 300.0, Fluss.ABSCHNITT) - 300.0) < 14.0
		var wurf := _rng.randf()
		if nah_fall:   # Landezone bleibt frei, Flaschen hängen in der Flugbahn
			_spur = alt; _spuren[-1][1] = alt
			if s < kn + 6.0 and s > kn - 9.0:
				var v := minf(TEMPO_START + (kn - _s_start) * TEMPO_ZUWACHS, TEMPO_MAX) * 1.08
				for i in 4:   # Wurfparabel des Kajaks
					var t := 0.22 + i * 0.2; var ss := kn + v * t
					_ding("flasche", ss, alt, 1.0, maxf(0.0, Fluss.pegel(kn) + 3.6 * t - 7.5 * t * t - Fluss.pegel(ss)))
		elif nah_tor: _ding("flasche", s, _spur)
		elif wurf < 0.50 or s < _s_start + 90.0:
			var n := 1 + int(_rng.randf() < 0.6 + 0.35 * hart) + int(_rng.randf() < 0.25 + 0.4 * hart)
			var seiten := [-1.0, 1.0]; if _rng.randf() < 0.5: seiten.reverse()
			for i in n:
				var gr := _rng.randf_range(0.85, 1.45); var frei := gr + 1.45
				var se: float = seiten[i % 2]; var platz := b - 0.3 - (_spur * se + frei)
				if platz > 0: _ding("fels", s + _rng.randf_range(-1.5, 1.5) + (i / 2) * 3.0, _spur + se * (frei + _rng.randf() * minf(platz, 4.5)), gr)
		elif wurf < 0.62: _ding("tor", s, _spur)
		elif wurf < 0.72:
			var se := -1.0 if _spur > 0 else 1.0
			_ding("strudel", s, clampf(_spur + se * _rng.randf_range(4.2, 5.2), -b + 1.5, b - 1.5), 2.3)
		elif wurf < 0.80:
			var se := -1.0 if _spur > 0 else 1.0
			_ding("stamm", s, clampf(_spur + se * _rng.randf_range(3.9, 5.0), -b + 1.0, b - 1.0), 1.0)
		elif wurf < 0.90:   # Steinschlag
			var se := -1.0 if _spur > 0 else 1.0; var gr := _rng.randf_range(1.0, 1.5)
			_ding("fels", s, _spur + se * (gr + 1.6 + _rng.randf()), gr, 26.0)
		else:   # Sprungwelle, dahinter eine Felsreihe zum Überfliegen
			_ding("welle", s, _spur, 2.0)
			for i in 2: _ding("fels", s + 9.0, _spur + (-3.2 if i == 0 else 3.2), 1.0)
		if not nah_tor and not nah_fall:
			var w2 := _rng.randf(); var sm := s - schritt * 0.45; var xm := lerpf(alt, _spur, 0.55)
			if w2 < 0.055: _ding("ring", sm, xm)
			elif w2 < 0.10: _ding("kompass", sm, xm)
			elif w2 < 0.70:
				for i in 3: _ding("flasche", sm + (i - 1) * 2.7, lerpf(alt, _spur, smoothstep(0.0, 1.0, 0.55 + (i - 1) * 0.18)))
		_naechstes += schritt
	# Felsbogen am Ende jedes Abschnitts
	var naechster := _s_start + (_abschnitt + 1) * Fluss.ABSCHNITT
	if _boegen.is_empty() and naechster < _s + 260.0: _boegen.append(canyon.bogen(naechster))
	elif not _boegen.is_empty() and _s > -_boegen[0].position.z + 25.0: _boegen.pop_front().queue_free()

func _ding(art: String, s: float, x: float, gr := 1.0, hoch := 0.0) -> void:
	var k := Node3D.new(); add_child(k); k.position = Vector3(Fluss.mitte(s) + x, Fluss.pegel(s), -s)
	if art in ["fels", "tor", "welle"]: k.rotation.y = -atan(Fluss.steigung(s))
	var d := {art=art, s=s, x=x, r=gr, knoten=k, weg=false, vx=0.0, h=hoch, fall=0.0}
	match art:
		"fels":
			var f := Formen.instanz(k, canyon.bloecke[_rng.randi() % 5], _mat_fels_stein, Vector3(0, gr * 0.18, 0), Vector3(_rng.randf() * 0.3, _rng.randf() * TAU, _rng.randf() * 0.3))
			f.scale = Vector3(1.25, 1.35 + _rng.randf() * 0.35, 1.25) * gr
			d.netz = f; f.position.y += hoch; f.visible = hoch <= 0
			var c := _schaum(0, Vector2(4.6, 7.4) * gr); d.schaum = c; c.visible = hoch <= 0; k.add_child(c); c.position.z = -1.67 * gr; c.material_override.set_shader_parameter("wild", Fluss.wild(s))
		"strudel":
			var c := _schaum(2, Vector2(2, 2) * gr * 1.15); k.add_child(c); c.material_override.set_shader_parameter("wild", Fluss.wild(s))
		"stamm":
			var f := Formen.instanz(k, _netze.stamm, _netze.stamm_mat); d.netz = f; d.vx = 0.0
			Formen.instanz(f, _netze.ast, _netze.stamm_mat, Vector3(0.7, 0.18, 0)); Formen.instanz(f, _netze.ast, _netze.stamm_mat, Vector3(-1.1, 0.1, 0.1), Vector3(0.7, 2.6, 0))
			k.rotation.y = _rng.randf_range(-0.5, 0.5)
			var c := _schaum(0, Vector2(6.2, 3.2)); k.add_child(c); c.position.z = -0.7; c.material_override.set_shader_parameter("staerke", 0.7)
		"welle":
			var c := _schaum(3, Vector2(5.0, 4.0)); k.add_child(c); c.material_override.set_shader_parameter("buckel", 0.75); c.material_override.set_shader_parameter("wild", Fluss.wild(s))
		"tor":   # Slalomtor: zwei Stangen an einem Seil
			var b := Fluss.breite(s) + 3.0
			var seil := Formen.instanz(k, _netze.stange, _netze.seil_mat, Vector3(-x, 4.3, 0), Vector3(0, 0, PI / 2)); seil.scale = Vector3(0.4, b * 2.0, 0.4)
			d.stangen = []
			for i in 2:
				var st := Node3D.new(); st.position = Vector3(-1.75 if i == 0 else 1.75, 4.3, 0); k.add_child(st); d.stangen.append(st)
				for j in 5: var t := Formen.instanz(st, _netze.stange, _netze.tor_mat if j % 2 == 0 else _netze.weiss, Vector3(0, -0.75 - j * 0.66, 0)); t.scale = Vector3(1.6, 0.66, 1.6)
				Formen.instanz(st, _netze.stange, _netze.seil_mat, Vector3(0, -0.21, 0)).scale = Vector3(0.4, 0.42, 0.4)
		"flasche":
			Formen.instanz(k, _netze.flasche, _netze.flasche_mat); Formen.instanz(k, _netze.hals, _netze.messing); Formen.instanz(k, _netze.band, _netze.leder)
		"ring":
			Formen.instanz(k, _netze.reifen, _netze.weiss)
			for i in 4: Formen.instanz(k, _netze.reifband, _netze.reif_mat, Vector3.ZERO, Vector3(0, 0, i * PI / 2))
		"kompass":
			Formen.instanz(k, _netze.dose, _netze.messing); Formen.instanz(k, _netze.blatt, _netze.weiss); d.nadel = Formen.instanz(k, _netze.nadel, _netze.reif_mat)
	_dinge.append(d)

func _pruefe(dt: float) -> void:
	var hoehe := _y - Fluss.pegel(_s)
	for d in _dinge:
		var k: Node3D = d.knoten; var ds: float = d.s - _s; var dx: float = d.x - _x
		var sammel: bool = d.art in ["flasche", "ring", "kompass"]
		if sammel:
			if kompass > 0 and ds < 16.0 and ds > -2.0 and not d.weg: d.x = move_toward(d.x, _x, dt * 13.0)
			k.position = Vector3(Fluss.mitte(d.s) + d.x, Fluss.pegel(d.s) + d.h + 0.85 + 0.14 * sin(Fluss.zeit * 2.6 + d.s), -d.s); k.rotation.y = sin(Fluss.zeit * 1.7 + d.s * 0.3) * 0.75
			if d.has("nadel"): d.nadel.rotation.z = Fluss.zeit * 3.0
			if not d.weg and absf(dx) < 1.5 and absf(ds) < 2.0 and absf(k.position.y - _y - 0.5) < 2.2: d.weg = true; k.visible = false; _sammle(d)
		elif d.art == "stamm":
			d.x = clampf(d.x + (d.vx + 0.45 * cos(Fluss.zeit * 0.8 + d.s)) * dt, -Fluss.breite(d.s) + 1, Fluss.breite(d.s) - 1)
			var xx: float = Fluss.mitte(d.s) + d.x
			k.position.x = xx; d.netz.position.y = Fluss.welle(xx, d.s) + 0.08; d.netz.rotation.x = sin(Fluss.zeit * 1.3 + d.s) * 0.25
			if not d.weg and absf(dx) < 2.6 and absf(ds) < 1.8 and hoehe < 0.8:
				d.weg = true
				if schub_zeit > 0: d.vx = signf(dx) * 9.0; _bonus(50, "Weggerammt"); _spiele("stoss", 1.3); _spritz(18)
				else: _treffer(-signf(dx)); d.vx = signf(dx) * 3.0
		elif d.art == "strudel":
			var ab := Vector2(dx, ds).length()
			if ab < 3.6 and not _luft and schub_zeit <= 0:
				_ziel = move_toward(_ziel, d.x, dt * 4.5 * (1.0 - ab / 4.2)); _dreh += dt * 5.0 * (1.0 - ab / 3.7)
				if ab < 1.5 and not d.weg: d.weg = true; _dreh = 4.5; _treffer(signf(_x) if absf(_x) < 2 else -signf(_x))
		elif d.art == "welle":
			if not d.weg and absf(dx) < 2.5 and absf(ds) < 0.9 and not _luft:
				d.weg = true; _luft = true; _wisch = 0.0; _vy = 7.8; _spritz(22); _bonus(40, "Sprung"); _spiele("schub", 1.5)
		elif d.art == "tor":
			for i in 2: d.stangen[i].rotation = Vector3(0.05 * sin(Fluss.zeit * 1.9 + i + d.s), 0, 0.05 * sin(Fluss.zeit * 1.5 + i * 2.0 + d.s))
			if not d.weg and ds < 0:
				d.weg = true
				if absf(dx) < 1.7: tore += 1; _spiele("tor", 1.5); _bonus(60, "Slalomtor"); if schub_zeit <= 0: ladung = minf(1.0, ladung + 0.12)
		elif d.art == "fels" and d.h > 0:   # Steinschlag: der Brocken fällt, wenn das Kajak näher kommt
			if ds < _tempo * 1.9:
				if d.fall == 0.0: hud.melde("Steinschlag!", Hud.KNOCHEN); _spiele("stoss", 0.6); _wackeln = maxf(_wackeln, 0.45)
				d.fall += dt * 34.0; d.h = maxf(0.0, d.h - d.fall * dt); d.netz.visible = true; d.netz.position = Vector3(signf(d.x) * d.h * 0.55, d.r * 0.18 + d.h, 0); d.netz.rotation.x += dt * 4.0
				if d.h <= 0: d.schaum.visible = true; _wackeln = maxf(_wackeln, 0.6); _spiele("platsch", 0.6); _spritz(40, k.position)
		elif d.art == "fels" and hoehe < 0.45 + d.r * 0.65:
			var rx: float = d.r * 1.02 + 0.55; var rz: float = d.r * 1.02 + 1.25
			if (dx * dx) / (rx * rx) + (ds * ds) / (rz * rz) < 1.0:
				var weg := -signf(dx) if absf(dx) > 0.05 else 1.0
				if absf(d.x + weg * rx) > Fluss.breite(_s) - 1.0: weg = -weg
				if not d.weg: d.weg = true; _treffer(weg)
				_x = lerpf(_x, d.x + weg * rx, 1.0 - exp(-dt * 12.0)); _ziel = d.x + weg * (rx + 0.4)
			elif not d.weg and absf(ds) < 0.5 and absf(dx) < rx + 0.75 and _schutz <= 0:
				d.weg = true; knapp += 1; _bonus(25, "Knapp!")
		if zustand != FAHRT: return
	while not _dinge.is_empty() and _dinge[0].s < _s - 14.0: _dinge.pop_front().knoten.queue_free()
	var a := int(strecke / Fluss.ABSCHNITT)
	if a > _abschnitt:
		_abschnitt = a; _spiele("tor"); _bonus(200, "Felsentor"); hud.ansage(ZEITEN[a % ZEITEN.size()].name, "Abschnitt %d" % (a + 1))

## Punkte für Aktionen: jede weitere Aktion innerhalb von 4 Sekunden erhöht die Kombo
func _bonus(n: int, text: String) -> void:
	kombo = mini(kombo + 1, 8); kombo_zeit = 4.0
	_punkte(n * kombo, text + " +")

func _pruefe_wisch() -> void:
	if absf(_wisch) > get_viewport().get_visible_rect().size.x * 0.20: _starte_rolle(signf(_wisch)); _wisch = 0.0

func _pruefe_hoch() -> void:
	if _hoch < -get_viewport().get_visible_rect().size.y * 0.055:
		_hoch = 0.0; _wisch = 0.0
		if _luft: _starte_salto()
		else: springe()
	elif _hoch > 0.0: _hoch = 0.0

func springe() -> void:
	if zustand != FAHRT: return
	if _luft: _starte_salto(); return
	if _sprung_pause > 0: return
	_luft = true; _vy = SPRUNGKRAFT; _sprung_pause = 1.3; _wisch = 0.0; _spiele("schub", 1.7); _spritz(18)

func _starte_salto() -> void:
	if _salto_an or _rolle > 0: return
	_salto_an = true; _salto = 0.0; _spiele("schub", 2.0)

func _starte_rolle(richtung: float) -> void:
	if _rolle > 0 or _salto_an or not _luft: return
	_rolle = 1.0; _rolle_richtung = richtung; _spiele("schub", 1.8)

func _punkte(n: int, text: String) -> void:
	if kompass > 0: n *= 2
	punkte += n; hud.melde(text + str(n), Hud.GOLD if n >= 100 else Hud.KNOCHEN)

func _sammle(d: Dictionary) -> void:
	gesammelt += 1
	match d.art:
		"flasche": punkte += 10 * (2 if kompass > 0 else 1); _spiele("fund", 1.0 + 0.06 * (gesammelt % 3)); if schub_zeit <= 0: ladung = minf(1.0, ladung + 0.07)
		"ring":
			_spiele("leben")
			if leben < 3: leben += 1; hud.melde("Rettungsring: +1 Leben", Hud.GOLD)
			else: _punkte(100, "Rettungsring +")
		"kompass": _spiele("leben", 1.25); kompass = 10.0; hud.melde("Kompass: doppelte Punkte", Hud.GOLD)

func _treffer(weg: float) -> void:
	if _schutz > 0: return
	leben -= 1; _schutz = 1.8; _tempo *= 0.45; kombo = 0; kombo_zeit = 0; _vx = weg * 6.0; _wackeln = 1.0; _dreh += weg * 0.5
	_spiele("stoss"); _spritz(34); hud.treffer()
	if mobil(): Input.vibrate_handheld(90)
	if leben <= 0: _ende()

func _ende() -> void:
	zustand = ENDE; schub_zeit = 0; ergebnis = int(punkte); neuer_rekord = ergebnis > rekord; rekord = maxi(rekord, ergebnis); _speichere(); hud.neu(); _spiele("ende")

func _speichere() -> void:
	var c := ConfigFile.new(); c.set_value("spiel", "rekord", rekord); c.set_value("spiel", "ton", ton_an); c.set_value("spiel", "neigen", lenkung.an); c.set_value("spiel", "stufe", lenkung.stufe); c.save("user://colorado-rafting-stand.cfg")
func _lade() -> void:
	var c := ConfigFile.new()
	if c.load("user://colorado-rafting-stand.cfg") == OK: rekord = c.get_value("spiel", "rekord", 0); ton_an = c.get_value("spiel", "ton", true); lenkung.an = c.get_value("spiel", "neigen", true); lenkung.stufe = clampi(c.get_value("spiel", "stufe", 1), 0, 2)

# ---------------------------------------------------------------- Bild
func _kamera(dt: float) -> void:
	var g := 1.0 - exp(-dt * 5.0) if dt < 1.0 else 1.0
	_wackeln = maxf(0.0, _wackeln - dt * 2.4)
	_kam_x = lerpf(_kam_x, _x * 0.82, 1.0 - exp(-dt * 7.0) if dt < 1.0 else 1.0)
	var py := Fluss.pegel(_s)
	_kam_y = lerpf(_kam_y, Fluss.pegel(_s + 2.0) + (_y - py) * 0.55, 1.0 - exp(-dt * 6.0) if dt < 1.0 else 1.0)
	_kam_gier = lerpf(_kam_gier, -atan((Fluss.mitte(_s + 20.0) - Fluss.mitte(_s)) / 20.0), 1.0 - exp(-dt * 4.5) if dt < 1.0 else 1.0)
	_fov = lerpf(_fov, 74.0 + clampf((_tempo - 14.0) * 0.6, 0.0, 9.0) + (10.0 if schub_zeit > 0 else 0.0), 1.0 - exp(-dt * 3.0))
	var z := Vector3(sin(Fluss.zeit * 47.0), sin(Fluss.zeit * 39.0 + 1.0), 0) * _wackeln * _wackeln * 0.35
	var zurueck := Vector3(sin(_kam_gier), 0, cos(_kam_gier)) * 7.4
	var auge := Vector3(Fluss.mitte(_s) + _kam_x, 4.1 + _kam_y, -_s) + zurueck
	var m := Fluss.mitte(-auge.z); var bw := Fluss.breite(-auge.z) + 1.0; auge.x = clampf(auge.x, m - bw, m + bw)
	kamera.position = auge + z
	# Kajak bleibt in engen Kurven im Bild
	var hin := atan2(auge.x - kajak.position.x, auge.z - kajak.position.z); var quer := wrapf(hin - _kam_gier, -PI, PI); var blick := _kam_gier + quer - clampf(quer, -0.12, 0.12)
	_kam_roll = lerpf(_kam_roll, clampf(-Fluss.kurve(_s) * _tempo * _tempo * 0.013 - _vx * 0.007, -0.2, 0.2) if zustand == FAHRT else 0.0, 1.0 - exp(-dt * 4.0))
	kamera.rotation = Vector3(deg_to_rad(-11.0 - clampf((_kam_y - _y) * 4.0, -3.0, 9.0)), blick, _kam_roll); kamera.fov = _fov
	# Kamera an der Wasserfläche spiegeln
	var ebene := Fluss.pegel(_s + 5.0); RenderingServer.global_shader_parameter_set("wasser_y", ebene)
	var p := kamera.position; p.y = 2.0 * ebene - p.y
	spiegelkamera.position = p; var kb := kamera.basis; var sp := Vector3(1, -1, 1)  # gilt auch bei Schräglage
	spiegelkamera.basis = Basis(kb.x * sp, -kb.y * sp, kb.z * sp); spiegelkamera.fov = _fov

func _licht() -> void:
	var q := strecke / Fluss.ABSCHNITT if zustand != START else 0.86
	var i := int(q); var t := smoothstep(0.80, 1.06, q - i)
	if q - i < 0.06 and i > 0: i -= 1; t = smoothstep(0.80, 1.06, q - i)
	var a: Dictionary = ZEITEN[i % ZEITEN.size()]; var b: Dictionary = ZEITEN[(i + 1) % ZEITEN.size()]
	var m := func(k: String): return lerp(a[k], b[k], t)
	var az := deg_to_rad(m.call("az")); var el := deg_to_rad(m.call("el"))
	var r := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
	var sf: Color = m.call("sonne"); var un: Color = m.call("unten")
	sonne.basis = Basis.looking_at(-r, Vector3.UP); sonne.light_color = sf; sonne.light_energy = m.call("kraft")
	RenderingServer.global_shader_parameter_set("sonne_richtung", r); RenderingServer.global_shader_parameter_set("sonne_farbe", sf)
	for k in ["oben", "unten", "schein", "berg", "staub"]: himmel.set_shader_parameter(k, m.call(k))
	himmel.set_shader_parameter("sonne", r); _mat_wasser.set_shader_parameter("himmel", un)
	var hell: float = clampf(un.get_luminance() * 1.5, 0.22, 1.0); kajak.gischt_mat.albedo_color = Color(0.95 * hell, 0.95 * hell, 0.92 * hell, 0.4)
	for u in [umwelt, umwelt_spiegel]:
		u.ambient_light_color = m.call("umg"); u.ambient_light_energy = m.call("umk"); u.fog_light_color = m.call("nebel"); u.fog_density = m.call("dichte")

## Passt die Bildqualität an, wenn das Handy nicht hinterherkommt.
func _leistung(dt: float) -> void:
	_bildzeit += dt; _bilder += 1
	if _bildzeit < 3.0: return
	var fps := _bilder / _bildzeit; _bildzeit = 0.0; _bilder = 0
	if fps < 42.0 and _stufe < 4 and mobil():
		_stufe += 1
		match _stufe:
			1: get_viewport().scaling_3d_scale = 0.65
			2: umwelt.glow_enabled = false; get_viewport().msaa_3d = Viewport.MSAA_DISABLED
			3: spiegelbild.render_target_update_mode = SubViewport.UPDATE_DISABLED; _mat_wasser.set_shader_parameter("spiegel_an", 0.0)
			4: get_viewport().scaling_3d_scale = 0.5; sonne.shadow_enabled = false
