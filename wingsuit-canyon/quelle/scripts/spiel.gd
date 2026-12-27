extends Node3D
## Wingsuit Canyon: Flugphysik, Hindernisse, Punkte für Wandnähe, Kamera und Tageszeiten.

enum { START, FLUG, PAUSE, ENDE, WERKSTATT, LEVELWAHL, SHOP, FILM }
enum { ENDLOS, PARKOUR, JAGD }
const NEU := ["pring", "kontrolle", "ziel", "zapfen", "steg", "drohne", "pendel", "rotor", "schieber", "laser", "fontaene", "insel", "wind", "portal"]   ## in _ding2 gebaut

# --- Hier lässt sich das Fluggefühl einstellen ---
## Grundwerte wie Tempo, Kraft und Magnet stehen mit ihren Upgrades in laden.gd
const TEMPO_ZUWACHS := 0.0010  ## m/s pro geflogenem Meter, höchstens +8
const STURZ := 24.0            ## zusätzliche m/s im vollen Sturzflug
const FLIEHKRAFT := 0.24
const NAH := 8.0               ## ab diesem Wandabstand gibt es Punkte
const TOR_RADIUS := [6.6, 5.5, 4.5]   ## Löcher in den Felswänden, werden mit der Strecke kleiner
const BODEN_ANTEIL := 0.5      ## so viel Geld bleibt nach Bodenkontakt
const MUENZE := 1.0             ## Grundwert einer Münze, Edelstein = 6
const METER_JE_MUENZE := 25.0   ## Streckengeld

const ZEITEN := [
	{name="Morgen am Rim", az=48.0, el=38.0, sonne=Color(1.0, 0.93, 0.80), kraft=1.75, oben=Color(0.17, 0.42, 0.78), unten=Color(0.70, 0.82, 0.90), schein=Color(1.0, 0.92, 0.72), berg=Color(0.55, 0.33, 0.27), umg=Color(0.62, 0.70, 0.86), umk=0.62, nebel=Color(0.72, 0.76, 0.80), dichte=0.0022, staub=0.0},
	{name="Goldene Stunde", az=16.0, el=16.0, sonne=Color(1.0, 0.77, 0.50), kraft=2.1, oben=Color(0.33, 0.44, 0.60), unten=Color(0.97, 0.74, 0.52), schein=Color(1.0, 0.70, 0.36), berg=Color(0.50, 0.25, 0.18), umg=Color(0.80, 0.66, 0.60), umk=0.66, nebel=Color(0.93, 0.68, 0.48), dichte=0.0031, staub=0.15},
	{name="Staubsturm", az=-8.0, el=17.0, sonne=Color(1.0, 0.70, 0.38), kraft=1.5, oben=Color(0.80, 0.56, 0.34), unten=Color(0.96, 0.66, 0.36), schein=Color(1.0, 0.74, 0.36), berg=Color(0.72, 0.42, 0.24), umg=Color(0.92, 0.68, 0.48), umk=0.72, nebel=Color(0.93, 0.61, 0.33), dichte=0.0125, staub=0.9},
	{name="Abendrot", az=9.0, el=9.0, sonne=Color(1.0, 0.45, 0.22), kraft=2.1, oben=Color(0.16, 0.15, 0.36), unten=Color(0.98, 0.45, 0.24), schein=Color(1.0, 0.42, 0.16), berg=Color(0.26, 0.11, 0.15), umg=Color(0.62, 0.48, 0.66), umk=0.58, nebel=Color(0.78, 0.36, 0.26), dichte=0.0045, staub=0.1},
	{name="Mondnacht", az=-14.0, el=24.0, sonne=Color(0.62, 0.76, 1.0), kraft=1.25, oben=Color(0.015, 0.03, 0.09), unten=Color(0.10, 0.17, 0.30), schein=Color(0.55, 0.68, 0.95), berg=Color(0.03, 0.04, 0.08), umg=Color(0.32, 0.42, 0.72), umk=0.55, nebel=Color(0.09, 0.14, 0.25), dichte=0.0045, staub=0.0},
]

var zustand := START
var strecke := 0.0; var fang := 0.0; var muenzen := 0; var kraft := 18.0; var kraft_max := 18.0; var leben := 3; var ladung := 0.3
var kombo := 0; var topf := 0.0; var nah_zeit := 0.0; var weg_zeit := 0.0; var naehe := 99.0
var ringe := 0; var bruecken := 0; var rollen := 0; var laengster := 0.0; var ergebnis := {}; var neuer_rekord := false; var gelandet := false; var am_boden := false; var tore := 0; var bodenhoehe := 99.0
var _tor_ab := 0.0; var _boden_frei := 0.0   ## kurze Schonzeit nach dem Katapult
var laden := Laden.new(); var katapult := 0.0; var _rekord_da := false; var _rekord_tor: Node3D; var _rekord_alt := 0
var rekord: int:
	get: return laden.rekord
var ton_an: bool:
	get: return laden.ton
	set(w): laden.ton = w
var schub_zeit := 0.0; var tempo := 40.0; var autopilot := false
var lenkung := Lenkung.new(); var knueppel := Vector2.ZERO;

var _s := 60.0; var _s_start := 60.0; var _x := 0.0; var _vx := 0.0; var _h := 40.0; var _vh := 0.0
var _ein := Vector2.ZERO; var _schutz := 0.0; var _wackeln := 0.0; var _rolle := 0.0; var _rolle_r := 1.0; var _rolle_pause := 0.0; var _salto := 0.0
var _finger := -1; var _wisch_finger := -1; var _wisch := Vector2.ZERO
var _dinge := []; var _spuren := []; var _naechstes := 0.0; var _bahn := Vector2(0, 32); var _abschnitt := 0
var _kam_gier := 0.0; var _kam_roll := 0.0; var _kam_nick := 0.0; var _kam := Vector3.ZERO; var _fov := 78.0
var _rng := RandomNumberGenerator.new(); var _bildzeit := 0.0; var _bilder := 0; var _stufe := 0; var _spurfarbe := Color(0.9, 0.1, 0.03, 0.5)

# --- Parkour ---
var modus := ENDLOS; var kurs := Parkour.new(); var herzen := 5; var ringe_ok := 0; var ringe_weg := 0; var pzeit := 0.0; var geschafft := false; var sterne_neu := [false, false, false]; var preisgeld := 0
var wind := 0.0                      ## Seitenwind in m/s, für Anzeige und Flug
var naechster := {}                  ## nächster Ring für den Wegweiser
var _kp := 60.0; var _kp_ringe := [0, 0]; var _zurueck_in := 0.0; var _pi := 0; var _phase := 0.0; var _karte := ""; var _wetter: CPUParticles3D; var _feuer := {}; var _welle: MeshInstance3D; var _welle_t := 1.0; var _welle_r := 1.0; var _funken: CPUParticles3D; var _spur_t := 0.0; var _spur_glut := Color.WHITE; var _blitz_in := 4.0; var _blitzt := 0.0
# --- Welten, Jagd, Wiederholung, Shop ---
const VORSPRUNG_START := 45.0; const VORSPRUNG_MAX := 72.0
var welt := 0; var welt_ende := 0.0        ## Endlosflug: Nummer der Welt; Jagd: Nummer der Etappe
var ueber := 0.0; var _gewechselt := false; var _tunnel: MeshInstance3D; var _portal_da := false
var vorsprung := 55.0; var vorspann := 0.0; var jaeger: Jaeger; var rueckspiegel: SubViewport; var _rueckkamera: Camera3D; var _jx := 0.0; var _jh := 30.0; var _ball := {}; var _ball_in := 6.0; var _schrei_in := 5.0
var film := Film.new(); var film_tempo := 1.0; var _film_laedt := false; var ende_anteil := 0.0; var ende_pzeit := 0.0; var buehne: Buehne
var fenster := false; var ende_zeit := 0.0; var fensterbild: SubViewport; var _fensterkamera: Camera3D   ## kleine Wiederholung auf dem Ergebnisbild
var musik: Musik
var canyon: Canyon; var flieger: Flieger; var hud: Hud
var kamera: Camera3D; var spiegelbild: SubViewport; var spiegelkamera: Camera3D
var sonne: DirectionalLight3D; var umwelt: Environment; var umwelt_spiegel: Environment; var himmel: ShaderMaterial
var _mat_wasser: ShaderMaterial; var _mat_objekt: ShaderMaterial; var _dunst: StandardMaterial3D; var _netze := {}; var _klang := {}

static func mobil() -> bool: return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")

func _shader(name_: String, tex := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % name_)
	for k in tex: m.set_shader_parameter(k, load("res://assets/%s.png" % tex[k]))
	return m

func _ready() -> void:
	_rng.randomize(); _lade()
	if OS.has_feature("mobile"): Engine.max_fps = 60
	_dunst = StandardMaterial3D.new(); _baue_licht()
	var mf := _shader("fels", {fels="fels", sand="sand", schichten="schichten"}); mf.set_shader_parameter("skala", 0.055)
	var st: ShaderMaterial = mf.duplicate(); st.set_shader_parameter("skala", 0.23); st.set_shader_parameter("sandig", 0.25); st.set_shader_parameter("helligkeit", 1.45)
	_mat_wasser = _shader("wasser", {karte="wasser", sand="sand"}); _mat_wasser.set_shader_parameter("spiegel", spiegelbild.get_texture())
	_mat_objekt = _shader("objekt", {fels="fels"})
	canyon = Canyon.new(); canyon.mat_fels = mf; canyon.mat_stein = st; canyon.mat_wasser = _mat_wasser; canyon.mat_blatt = _shader("blatt")
	for i in 5: canyon.bloecke.append(Formen.felsblock(31 + i * 7, 10, 7))
	_baue_kartenteile(); _baue_netze(); add_child(canyon)
	flieger = Flieger.new(); add_child(flieger); flieger.baue(_mat_objekt, self); _kleide()
	film.spiel = self; _baue_klang(); jaeger = Jaeger.new(); add_child(jaeger); jaeger.baue(_mat_objekt, load("res://assets/wasser.png"), _dunst.albedo_texture); jaeger.setze_art("lawine"); jaeger.visible = false
	rueckspiegel = SubViewport.new(); rueckspiegel.size = Vector2i(330, 120); rueckspiegel.positional_shadow_atlas_size = 0; rueckspiegel.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(rueckspiegel); _rueckkamera = Camera3D.new(); _rueckkamera.environment = umwelt_spiegel; _rueckkamera.far = 190; _rueckkamera.fov = 48.0; rueckspiegel.add_child(_rueckkamera); _rueckkamera.make_current()
	fensterbild = SubViewport.new(); fensterbild.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(fensterbild); _fensterkamera = Camera3D.new(); _fensterkamera.environment = umwelt; _fensterkamera.far = 420; _fensterkamera.near = 0.3; fensterbild.add_child(_fensterkamera); _fensterkamera.make_current()
	buehne = Buehne.new(); add_child(buehne); buehne.baue(_mat_objekt); _baue_tunnel()
	hud = Hud.new(); hud.spiel = self; add_child(hud)
	hud.start_gewuenscht.connect(func(): modus = ENDLOS; starte()); hud.level_gewuenscht.connect(starte_level); hud.levelwahl_gewuenscht.connect(func(): _schliesse_fenster(); zustand = LEVELWAHL; hud.neu())
	hud.neustart_gewuenscht.connect(neustart); hud.jagd_gewuenscht.connect(starte_jagd); hud.film_gewuenscht.connect(starte_film); hud.film_ende_gewuenscht.connect(beende_film); hud.shop_gewuenscht.connect(func(): zustand = SHOP; hud.oeffne_shop(); _shop_bild(true)); hud.schub_gewuenscht.connect(schub); hud.pause_gewuenscht.connect(pause); hud.rolle_gewuenscht.connect(func(): rolle(0.0))
	hud.einstellung_gewuenscht.connect(_stelle_ein)
	hud.werkstatt_gewuenscht.connect(func(): _schliesse_fenster(); zustand = WERKSTATT; hud.neu())
	hud.landen_gewuenscht.connect(func(): zustand = FLUG; _sichere(); gelandet = true; _ende())
	hud.start_bild_gewuenscht.connect(func(): _schliesse_fenster(); _shop_bild(false); _jagd_aus(); zustand = START; modus = ENDLOS; flieger.oeffne_schirm(false); _zurueck(); hud.neu())
	hud.kauf_gewuenscht.connect(func(k): _spiele("leben" if laden.kaufe(k) else "stoss", 1.2))
	hud.nehmen_gewuenscht.connect(func(art, i):
		var wie := laden.nimm(art, i)
		if wie != "": _kleide()
		_spiele({an = "fund", gekauft = "leben"}.get(wie, "stoss"), 1.2))
	hud.ton_gewuenscht.connect(func(): ton_an = not ton_an; _ton(); _speichere())
	_grafik(); _zurueck(); _ton(); _warmlauf()

func _kleide() -> void: var a: Dictionary = Laden.ANZUEGE[laden.anzug]; flieger.faerbe(a.farbe, a.akzent, a.design); flieger.setze_helm(laden.traegt.helm); flieger.setze_schirm(laden.traegt.schirm); flieger.rauch = laden.traegt.rauch
func neustart() -> void:
	match modus:
		PARKOUR: starte_level(kurs.nr)
		JAGD: starte_jagd()
		_: starte()
## Im Shop läuft nur die kleine Bühne, die Schlucht ruht
func _shop_bild(an: bool) -> void:
	buehne.render_target_update_mode = SubViewport.UPDATE_ALWAYS if an else SubViewport.UPDATE_DISABLED; get_viewport().disable_3d = an
	if an: spiegelbild.render_target_update_mode = SubViewport.UPDATE_DISABLED
	else: _setze_stufe()

func _raeume() -> void:
	for d in _dinge: d.knoten.queue_free()
	if _rekord_tor != null: _rekord_tor.queue_free(); _rekord_tor = null
	_dinge.clear(); _spuren.clear(); flieger._punkte.clear(); _portal_da = false; _pi = 0; naechster = {}

func _zurueck() -> void:
	_raeume(); welt = 0; welt_ende = 60.0 + Fluss.ABSCHNITT; ueber = 0.0; _tunnel.visible = false; canyon.eile = false; film.leere(); pzeit = 0.0; _phase = 0.0; wind = 0.0
	_lade_karte("canyon", 0.0, 0.0); _spuren.clear(); _s = 60.0; _s_start = _s; _x = 0; _vx = 0; _h = 40.0; _vh = 0; tempo = 34.0; _bahn = Vector2(0, 34); _naechstes = _s + 150.0
	_ein = Vector2.ZERO; _loslassen()
	canyon.aktualisiere(_s, true); _setze(0.016); _kamera(1.0); _licht()

func _baue_licht() -> void:
	himmel = _shader("himmel", {karte="wasser"})
	var sky := Sky.new(); sky.sky_material = himmel; sky.radiance_size = Sky.RADIANCE_SIZE_32; sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	umwelt = Environment.new(); umwelt.background_mode = Environment.BG_SKY; umwelt.sky = sky
	umwelt.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; umwelt.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	umwelt.fog_enabled = true; umwelt.fog_sky_affect = 0.0; umwelt.fog_sun_scatter = 0.35
	umwelt_spiegel = umwelt.duplicate(); umwelt_spiegel.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	umwelt.tonemap_mode = Environment.TONE_MAPPER_FILMIC; umwelt.tonemap_white = 2.6; umwelt.tonemap_exposure = 1.12
	umwelt.glow_enabled = true; umwelt.glow_intensity = 0.55; umwelt.glow_bloom = 0.04; umwelt.glow_hdr_threshold = 1.0
	umwelt.adjustment_enabled = true; umwelt.adjustment_saturation = 1.08; umwelt.adjustment_contrast = 1.04
	sonne = DirectionalLight3D.new(); sonne.shadow_enabled = true; sonne.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sonne.directional_shadow_max_distance = 130.0; sonne.directional_shadow_fade_start = 0.7; sonne.shadow_bias = 0.08; sonne.shadow_normal_bias = 2.0; sonne.shadow_opacity = 0.88; add_child(sonne)
	kamera = Camera3D.new(); kamera.environment = umwelt; kamera.far = 560; kamera.near = 0.3; kamera.keep_aspect = Camera3D.KEEP_HEIGHT; add_child(kamera); kamera.make_current()
	spiegelbild = SubViewport.new(); spiegelbild.render_target_update_mode = SubViewport.UPDATE_ALWAYS; spiegelbild.positional_shadow_atlas_size = 0; add_child(spiegelbild)
	spiegelkamera = Camera3D.new(); spiegelkamera.environment = umwelt_spiegel; spiegelkamera.cull_mask = 1; spiegelkamera.far = 260; spiegelkamera.near = 0.3; spiegelbild.add_child(spiegelkamera); spiegelkamera.make_current()
	_groesse(); get_viewport().size_changed.connect(_groesse)

func _groesse() -> void:
	var g := Vector2(get_window().size); var h := clampf(g.y * maxf(STUFEN[_stufe].spiegel, 0.05), 96.0, 560.0)
	spiegelbild.size = Vector2i(int(h * g.x / maxf(g.y, 1.0)), int(h))

func _o(farbe: Color, abrieb := 0.3, rau := 0.5, metall := 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = _mat_objekt.duplicate(); m.set_shader_parameter("farbe", farbe); m.set_shader_parameter("abrieb", abrieb); m.set_shader_parameter("rau", rau); m.set_shader_parameter("metall", metall); return m

func _baue_netze() -> void:
	# Sprühnebel
	var g := Gradient.new(); g.colors = PackedColorArray([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)]); g.offsets = PackedFloat32Array([0, 0.4, 1])
	var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5); gt.width = 64; gt.height = 64
	_dunst.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _dunst.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _dunst.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; _dunst.billboard_keep_scale = true; _dunst.albedo_texture = gt
	canyon.dunst = QuadMesh.new(); canyon.mat_dunst = _dunst
	# Ring, Verbandskasten
	var q := []
	for i in 48: q.append(Vector3(cos(TAU * i / 48), sin(TAU * i / 48), 0) * 3.4)
	_netze.ring = Formen.ring(q, 0.20, 10, true); _netze.ring_mat = _o(Color(1.0, 0.72, 0.12), 0.0, 0.3); _netze.ring_mat.set_shader_parameter("leuchten", 0.8)
	_netze.boden_mat = _o(Color(1.0, 0.33, 0.04), 0.0, 0.3); _netze.boden_mat.set_shader_parameter("leuchten", 1.1); _netze.warn_mat = _o(Color(0.95, 0.93, 0.85), 0.0, 0.5); _netze.warn_mat.set_shader_parameter("leuchten", 0.6)
	_netze.weiss = _o(Color(0.95, 0.94, 0.9), 0.05, 0.4); _netze.rot = _o(Color(0.92, 0.12, 0.04), 0.05, 0.4)
	for k in ["weiss", "rot"]: _netze[k].set_shader_parameter("leuchten", 0.3)
	_netze.muenze = Formen.ring([Vector3(0, 0, -0.07), Vector3(0, 0, -0.05), Vector3(0, 0, 0.05), Vector3(0, 0, 0.07)], [0.42, 0.52, 0.52, 0.42], 20); _netze.muenze_mat = _o(Color(1.0, 0.70, 0.10), 0.0, 0.2, 0.3); _netze.muenze_mat.set_shader_parameter("leuchten", 0.55)
	_netze.stein = Formen.ring([Vector3(0, -0.75, 0), Vector3(0, 0.12, 0), Vector3(0, 0.42, 0)], [0.02, 0.55, 0.32], 6); _netze.stein_mat = _o(Color(0.10, 0.95, 0.80), 0.0, 0.1); _netze.stein_mat.set_shader_parameter("leuchten", 0.8)
	_netze.kasten = Formen.kasten(Vector3(1.3, 1.0, 0.5), 0.12); _netze.quer = Formen.kasten(Vector3(0.7, 0.22, 0.56), 0.03); _netze.hoch = Formen.kasten(Vector3(0.22, 0.7, 0.56), 0.03)
	# Kondor
	var v := PackedVector3Array(); var ix := PackedInt32Array(); var n := PackedVector3Array()
	for i in 7:
		var x := i / 6.0 * 1.7; var t := lerpf(0.42, 0.16, i / 6.0)
		v.append_array([Vector3(x, 0.05 * x, -t * 0.7 - 0.05 + 0.1 * x * x), Vector3(x, 0.05 * x, t * 0.6 + 0.10 * (i % 2) + 0.1 * x * x)]); n.append_array([Vector3.UP, Vector3.UP])
		if i < 6: ix.append_array([i * 2, i * 2 + 2, i * 2 + 1, i * 2 + 1, i * 2 + 2, i * 2 + 3, i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2])
	_netze.fluegel = Formen.netz(v, n, ix); _netze.vogel = Formen.ring([Vector3(0, 0, -0.75), Vector3(0, 0.02, -0.55), Vector3(0, 0, -0.35), Vector3(0, 0, 0.2), Vector3(0, 0, 0.75)], [0.05, 0.09, 0.17, 0.18, 0.05], 10)
	_netze.feder = _o(Color(0.06, 0.055, 0.05), 0.1, 0.8)
	# Heißluftballon
	var p := []; var r := []
	for i in 19: var w := i / 18.0; p.append(Vector3(0, lerpf(-4.6, 4.2, w), 0)); r.append(maxf(0.02, 4.3 * pow(sin(PI * pow(w, 0.80) * 0.985 + 0.02), 0.75)) if i > 0 else 0.9)
	_netze.huelle = Formen.ring(p, r, 32); _netze.korb = Formen.kasten(Vector3(1.4, 1.0, 1.4), 0.1); _netze.korb_mat = _o(Color(0.45, 0.28, 0.13), 0.3, 0.9)
	_netze.wimpel = Formen.ring([Vector3(0, 0.75, 0), Vector3(0, -0.75, 0)], [0.5, 0.02], 3); _netze.wimpel_mat = _o(Color(1.0, 0.25, 0.04), 0.0, 0.6); _netze.wimpel_mat.set_shader_parameter("leuchten", 0.7)
	_netze.leine = Formen.ring([Vector3.ZERO, Vector3(0, 1, 0)], 0.03, 5); _netze.kopf = Formen.kasten(Vector3(0.12, 0.11, 0.2), 0.04)
	_baue_hindernisse(); _netze.tore = []
	for i in 3: _netze.tore.append(canyon.tor_netz(TOR_RADIUS[i], i * 31.7))
	_netze.bruecken = []; _netze.nadeln = []; _netze.bretter = []; var hl := []
	for i in 3: _netze.bruecken.append(canyon.bruecke_netz(i * 17.3))
	for i in 4: _netze.nadeln.append(canyon.nadel_netz(i * 23.1))
	var bm := BoxMesh.new(); bm.size = Vector3(0.34, 0.06, 1.5)
	for i in 173: var bx := (i - 86) * 0.6; _netze.bretter.append(Transform3D(Basis(), Vector3(bx, 5.0 * pow(bx / Canyon.BOGEN, 2.0), 0)))
	for i in 41: var bx := (i - 20) * 2.6; hl.append(Vector3(bx, 5.0 * pow(bx / Canyon.BOGEN, 2.0), 0))
	_netze.handlauf = Formen.ring(hl, 0.05, 5)
	_netze.brett = bm; _netze.holz = _o(Color(0.40, 0.25, 0.14), 0.4, 0.9)

## Bauteile der Parkour-Karten: Bäume, Kristalle, Laternen, Inseln, Lava, Wolken und die neuen Hindernisse
func _vfarbe(rau := 0.85) -> ShaderMaterial: var m := _o(Color.WHITE, 0.15, rau); m.set_shader_parameter("vertexfarbe", 1.0); return m
func _leucht(f: Color, k: float) -> ShaderMaterial: var m := _o(f, 0.0, 0.3); m.set_shader_parameter("leuchten", k); return m
func _baue_kartenteile() -> void:
	canyon.mat_lava = _shader("lava", {karte="wasser"}); canyon.mat_wolke = _shader("wolke", {karte="wasser"}); canyon.mat_haus = _shader("haus")
	for i in 2: canyon.inseln.append(Formen.insel(5 + i * 9))
	var haus := BoxMesh.new(); haus.size = Vector3.ONE; var farn: ShaderMaterial = canyon.mat_blatt.duplicate(); farn.set_shader_parameter("gruen", 1.0)
	canyon.netz_deko = {busch = Formen.busch(), farn = Formen.busch(), baum = Formen.baum(), tanne = Formen.tanne(), kristall = Formen.kristall(), kristallb = Formen.kristall(21), kristallc = Formen.kristall(34), glut = Formen.felsblock(77, 8, 5), haus = haus,
		laterne = Formen.mische([[Formen.ring([Vector3.ZERO, Vector3(0, 5.0, 0), Vector3(0.4, 5.6, 0), Vector3(1.6, 5.7, 0)], 0.07, 6), Transform3D.IDENTITY, Color(0.12, 0.13, 0.15)]]),
		lampe = Formen.mische([[Formen.kasten(Vector3(0.9, 0.14, 0.34), 0.04), Transform3D(Basis(), Vector3(1.6, 5.6, 0)), Color.WHITE]])}
	canyon.mat_deko = {busch = canyon.mat_blatt, farn = farn, baum = _vfarbe(), tanne = _vfarbe(), kristall = _leucht(Color(0.15, 0.80, 1.0), 0.9), kristallb = _leucht(Color(1.0, 0.25, 0.75), 0.8), kristallc = _leucht(Color(0.55, 0.35, 1.0), 0.9), glut = _leucht(Color(1.0, 0.22, 0.03), 0.9), laterne = _vfarbe(0.5), lampe = _leucht(Color(1.0, 0.82, 0.52), 2.2)}

## Flammenmaterial einer Ringsorte, an = nächster Ring (große Flammen), sonst klein glimmend
func _feuermat(sorte: String, an: bool) -> ShaderMaterial:
	var k := sorte + ("1" if an else "0")
	if not _feuer.has(k):
		var q: Array = Karten.RINGE[sorte]; var m := _shader("ring", {karte="wasser"}); m.set_shader_parameter("art", q[0]); m.set_shader_parameter("kraft", 1.0 if an else 0.18)
		for i in 3: m.set_shader_parameter(["kern", "mitte", "rand"][i], q[i + 1])
		_feuer[k] = m
	return _feuer[k]
func _feuerring(k: Node3D, r: float, sorte: String, an := true) -> MeshInstance3D:
	var i := Formen.instanz(k, _netze.kranz, _feuermat(sorte, an)); i.scale = Vector3(r / 3.4, r / 3.4, 1.0); i.layers = 2; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return i

## Durchflogen: Druckwelle und Funken in der Farbe des Rings, kurz glüht auch die Spur
func _ring_knall(sorte: String, r: float) -> void:
	var q: Array = Karten.RINGE[sorte]; var m: ShaderMaterial = _welle.material_override; m.set_shader_parameter("art", q[0])
	for i in 3: m.set_shader_parameter(["kern", "mitte", "rand"][i], q[i + 1])
	_welle_t = 0.0; _welle_r = r; _welle.visible = true; _spur_t = 0.9; _spur_glut = q[2]; _funken.color = q[2]; _funken.restart(); _funken.emitting = true
func _bewege_knall(dt: float) -> void:
	_spur_t = maxf(0.0, _spur_t - dt); _funken.position = flieger.position
	if _welle_t >= 1.0: return
	_welle_t = minf(1.0, _welle_t + dt / 0.30); var g := 1.0 - pow(1.0 - _welle_t, 2.2)
	_welle.position = flieger.position + Vector3(-sin(_kam_gier), 0.02, -cos(_kam_gier)) * lerpf(1.5, 15.0, g);   # läuft dem Piloten voraus
	_welle.rotation.y = _kam_gier; _welle.scale = Vector3.ONE * _welle_r / 3.4 * lerpf(0.22, 0.85, g); _welle.material_override.set_shader_parameter("blass", 0.75 * (1.0 - _welle_t)); _welle.visible = _welle_t < 1.0

func _baue_hindernisse() -> void:
	_netze.kranz = Formen.kranz(3.4); var wm := _shader("ring", {karte="wasser"}); _welle = Formen.instanz(self, _netze.kranz, wm); _welle.layers = 2; _welle.visible = false; _welle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_funken = CPUParticles3D.new(); add_child(_funken); _funken.emitting = false; _funken.one_shot = true; _funken.explosiveness = 0.95; _funken.amount = 56; _funken.lifetime = 0.7; _funken.layers = 2; _funken.local_coords = true; _funken.direction = Vector3(0, 0.3, 1); _funken.spread = 80.0; _funken.initial_velocity_min = 5.0; _funken.initial_velocity_max = 15.0; _funken.gravity = Vector3(0, -7, 0); _funken.scale_amount_min = 0.4; _funken.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fm := StandardMaterial3D.new(); fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; fm.billboard_keep_scale = true; fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; fm.albedo_texture = _dunst.albedo_texture; fm.vertex_color_use_as_albedo = true; var fq := QuadMesh.new(); fq.size = Vector2.ONE * 0.17; fq.material = fm; _funken.mesh = fq
	_netze.gruen_mat = _leucht(Color(0.35, 1.0, 0.25), 1.2); _netze.blau_mat = _leucht(Color(0.10, 0.55, 1.0), 1.1); _netze.ziel_mat = _leucht(Color(1.0, 0.85, 0.15), 1.3); _netze.laser_mat = _leucht(Color(1.0, 0.05, 0.12), 3.0); _netze.stahl = _o(Color(0.20, 0.21, 0.24), 0.35, 0.45); _netze.gelb = _o(Color(0.95, 0.62, 0.05), 0.3, 0.5)
	var kugel := SphereMesh.new(); kugel.radius = 1.0; kugel.height = 2.0; kugel.radial_segments = 24; kugel.rings = 12; _netze.kugel = kugel; _netze.stab = Formen.ring([Vector3(0, -0.5, 0), Vector3(0, 0.5, 0)], 0.5, 10)
	var st := []; for i in 14: var y := 1.0 - 2.0 * (i + 0.5) / 14.0; var w := i * 2.39996; var d := Vector3(cos(w) * sqrt(1.0 - y * y), y, sin(w) * sqrt(1.0 - y * y)); st.append([Formen.ring([Vector3.ZERO, Vector3(0, 0.38, 0)], [0.15, 0.01], 6), Transform3D(Basis(Quaternion(Vector3.UP, d)), d * 0.95), Color(0.75, 0.75, 0.78)])
	_netze.stacheln = Formen.mische(st); _netze.vfarbe = _vfarbe(0.4); _netze.balken = Formen.kasten(Vector3.ONE, 0.03)
	var zp := []; var zr := []
	for i in 14: var t := i / 13.0; zp.append(Vector3(0.12 * sin(t * 9.0), t * 26.0, 0)); zr.append(0.03 + 1.7 * pow(t, 0.72) * (1.0 + 0.10 * sin(t * 31.0)))
	_netze.zapfen = canyon._rauer(Formen.ring(zp, zr, 12), 3.0, 0.22)
	var dt2 := [[Formen.kasten(Vector3(1.1, 0.34, 0.8), 0.12), Transform3D.IDENTITY, Color(0.16, 0.17, 0.20)], [Formen.kasten(Vector3(0.4, 0.2, 0.2), 0.05), Transform3D(Basis(), Vector3(0, 0, 0.45)), Color(1.0, 0.1, 0.05)]]
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]: dt2.append([Formen.ring([Vector3(0, 0, 0), Vector3(0, 0.05, 0)], 0.62, 12), Transform3D(Basis(), Vector3(x * 1.05, 0.2, z * 0.95)), Color(0.45, 0.47, 0.52)]); dt2.append([Formen.kasten(Vector3(1.0, 0.09, 0.12), 0.02), Transform3D(Basis(Vector3.UP, -x * z * 0.75), Vector3(x * 0.6, 0.08, z * 0.5)), Color(0.10, 0.10, 0.12)])
	_netze.drohne = Formen.mische(dt2)

## Wetter treibt vor der Kamera: Schnee, Funken, Blätter, Regen, Glitzer
func _setze_wetter(art: String) -> void:
	if _wetter != null: _wetter.queue_free(); _wetter = null
	if art == "": return
	var c := CPUParticles3D.new(); _wetter = c; c.layers = 2; c.amount = {schnee = 150, funken = 70, blaetter = 34, regen = 130, sturm = 170, glitzer = 60}[art]; c.lifetime = 2.4; c.preprocess = 2.4; c.local_coords = false
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; c.emission_box_extents = Vector3(24, 14, 34); c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; c.spread = 25.0; c.gravity = Vector3.ZERO
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.billboard_keep_scale = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_texture = _dunst.albedo_texture; m.vertex_color_use_as_albedo = true
	var q := QuadMesh.new(); q.size = Vector2.ONE * 0.16
	match art:
		"schnee": c.color = Color(1, 1, 1, 0.95); c.direction = Vector3(0.4, -1, 0); c.initial_velocity_min = 2.0; c.initial_velocity_max = 5.0; q.size = Vector2.ONE * 0.20
		"funken": c.color = Color(3.0, 0.9, 0.15, 1); c.direction = Vector3(0.2, 1, 0); c.initial_velocity_min = 2.0; c.initial_velocity_max = 7.0
		"blaetter": c.color = Color(0.55, 0.62, 0.18, 1); c.direction = Vector3(1, -0.4, 0); c.initial_velocity_min = 1.5; c.initial_velocity_max = 4.0; q.size = Vector2(0.20, 0.12); m.albedo_texture = null
		"glitzer": c.color = Color(0.5, 1.6, 2.2, 0.9); c.initial_velocity_min = 0.2; c.initial_velocity_max = 0.8; q.size = Vector2.ONE * 0.13
		_:
			c.color = Color(0.75, 0.85, 1.0, 0.45); c.direction = Vector3(0.25 if art == "regen" else 0.8, -1, 0); c.spread = 3.0; c.initial_velocity_min = 26.0; c.initial_velocity_max = 34.0; c.lifetime = 1.0; c.preprocess = 1.0; q.size = Vector2(0.03, 1.5); m.albedo_texture = null; m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m; c.mesh = q; add_child(c)

func _lade_karte(name_: String, versatz: float, schmal: float) -> void:
	if _karte == name_ and Fluss.versatz == versatz and Fluss.schmal == schmal: return
	canyon.leere(); Fluss.versatz = versatz; Fluss.schmal = schmal; _karte = name_; canyon.setze_karte(Karten.KARTEN[name_]); _setze_wetter(Karten.KARTEN[name_].get("wetter", "")); _licht_stand = -1.0

func starte_level(n: int) -> void:
	if n > laden.level_frei(): return
	_schliesse_fenster()
	_jagd_aus(); modus = PARKOUR; zustand = FLUG; var l: Dictionary = Karten.LEVEL[n]; _raeume(); ueber = 0.0; _tunnel.visible = false; canyon.eile = false; film.leere()
	_lade_karte(l.karte, l.versatz, l.get("schmal", Karten.KARTEN[l.karte].schmal)); kurs.baue(n, canyon)
	strecke = 0; fang = 0; muenzen = 0; kraft_max = 1.0; kraft = 1.0; leben = 99; herzen = Parkour.HERZEN; ringe_ok = 0; ringe_weg = 0; pzeit = 0.0; geschafft = false; gelandet = false; am_boden = false; preisgeld = 0
	katapult = 0.0; ladung = 0.3; kombo = 0; topf = 0; nah_zeit = 0; weg_zeit = 0; schub_zeit = 0; _abschnitt = 0; _boden_frei = 0.0; _pi = 0; _phase = 0.0; _kp = 60.0; _kp_ringe = [0, 0]; _s_start = 60.0; naechster = {}
	flieger.oeffne_schirm(false); lenkung.eiche(); _an_kontrolle(); canyon.halte_ab = _s; hud.neu(); hud.ansage(l.name, l.tipp); _spiele("schub", 0.8)

## Setzt den Piloten an den letzten Kontrollpunkt
func _an_kontrolle() -> void:
	film.schneide(_kp); _s = _kp; flieger._punkte.clear(); var b := kurs.bahn_bei(_s); _x = b.x; _h = b.y; _vx = 0; _vh = 0; tempo = kurs.level.tempo; schub_zeit = 0; _rolle = 0; _salto = 0; _schutz = 1.6; _zurueck_in = 0.0; wind = 0.0; _ein = Vector2.ZERO
	ringe_ok = _kp_ringe[0]; ringe_weg = _kp_ringe[1]; _phase += _rng.randf() * 4.0   # nach einem Unfall kommt nicht genau dieselbe Lage wieder
	for d in _dinge:
		if d.s > _kp: d.weg = false; d.erase("ruf"); d.knoten.visible = true
	canyon.aktualisiere(_s, true); _setze(0.016); _kamera(1.0); _licht()

func _herz_weg(text: String) -> void:
	herzen -= 1; hud.treffer(); hud.melde(text, Hud.GLUT); _wackeln = 1.0
	if herzen <= 0: _parkour_ende(false)

## Unfall im Parkour: kurz trudeln, dann zurück zum Kontrollpunkt
func _unfall(text: String) -> void:
	if _schutz > 0 or _zurueck_in > 0 or zustand != FLUG: return
	if modus == JAGD: _rempler(text); return
	_spiele("stoss", 0.85); if mobil(): Input.vibrate_handheld(120)
	_herz_weg(text)
	if zustand == FLUG: _zurueck_in = 0.75; tempo *= 0.35

func _parkour_ende(gut: bool) -> void:
	zustand = ENDE; geschafft = gut; ende_pzeit = pzeit; ende_anteil = clampf((_s - 60.0) / (kurs.ziel - 60.0), 0.0, 1.0); schub_zeit = 0; wind = 0.0; naechster = {}
	if gut:
		sterne_neu = [true, ringe_weg == 0, pzeit <= kurs.zielzeit()]; preisgeld = laden.parkour_ergebnis(kurs.nr, sterne_neu, pzeit)
	flieger.oeffne_schirm(true); hud.neu(); _spiele("leben" if gut else "ende")

## Stellt die Hindernisse des Levels auf, sobald sie in Sichtweite kommen
func _erzeuge_parkour() -> void:
	while _pi < kurs.dinge.size() and kurs.dinge[_pi].s < _s + 340.0: _ding2(kurs.dinge[_pi]); _pi += 1
	while not _dinge.is_empty() and _dinge[0].s < (minf(_s, _kp) if modus == PARKOUR else _s) - 40.0: _dinge.pop_front().knoten.queue_free()

func _ding2(d: Dictionary) -> void:
	var s: float = d.s; var r: float = d.r; var k: Node3D
	if not (d.art in NEU):
		_ding(d.art, s, d.x, d.h, r); var neu: Dictionary = _dinge[-1]; neu.merge(d); return   # Bauteile aus dem Endlosflug
	k = Node3D.new(); add_child(k); k.position = Vector3(Fluss.mitte(s) + d.x, Fluss.glatt(s) + d.h, -s); k.rotation.y = -atan(Fluss.steigung(s)); var klein := true
	match d.art:
		"pring", "kontrolle", "ziel":
			d.ring = _feuerring(k, r, _karte if d.art == "pring" else d.art, d.art != "pring")
			if d.art != "pring": var r2 := Formen.instanz(k, _netze.ring, _netze.weiss, Vector3(0, 0, -1.2)); r2.scale = Vector3(r / 3.7, r / 3.7, 0.7)
			if d.art == "ziel":
				for i in 12: var w := TAU * i / 12; Formen.instanz(k, _netze.wimpel, _netze.wimpel_mat if i % 2 else _netze.gruen_mat, Vector3(cos(w), sin(w), 0) * (r + 1.0), Vector3(0, 0, w - PI / 2))
		"portal":
			var zu: String = d.get("zu", _folgewelt()); _feuerring(k, r, zu).scale.z = 1.6; var pm := _shader("portal", {karte="wasser"}); pm.set_shader_parameter("tief", Karten.RINGE[zu][3]); pm.set_shader_parameter("hell", Karten.RINGE[zu][2]); var pq := QuadMesh.new(); pq.size = Vector2.ONE * r * 1.98; Formen.instanz(k, pq, pm, Vector3(0, 0, -0.3)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; d.zu = zu
		"zapfen": Formen.instanz(k, _netze.zapfen, canyon.mat_fels, Vector3.ZERO, Vector3(0, d.takt, 0)).scale = Vector3(r, 1.0, r); klein = false
		"steg":
			k.position.x = Fluss.mitte(s); var br := Fluss.breite(s) + 16.0
			Formen.instanz(k, _netze.balken, _netze.stahl).scale = Vector3(br * 2.0, 3.6, 4.4); Formen.instanz(k, _netze.balken, canyon.mat_deko.lampe).scale = Vector3(br * 2.0, 0.9, 4.5)
			for y in [-1.95, 1.95]: Formen.instanz(k, _netze.balken, _netze.gelb, Vector3(0, y, 0)).scale = Vector3(br * 2.0, 0.35, 4.8)
			klein = false
		"drohne": Formen.instanz(k, _netze.drohne, _netze.vfarbe).scale = Vector3.ONE * 1.25; Formen.instanz(k, _netze.kugel, _netze.laser_mat, Vector3(0, -0.3, 0)).scale = Vector3.ONE * 0.22
		"pendel":
			var a := Node3D.new(); a.position.y = 18.0; k.add_child(a); d.arm = a
			Formen.instanz(a, _netze.stab, _netze.stahl, Vector3(0, -9.0, 0)).scale = Vector3(0.22, 18.0, 0.22); Formen.instanz(a, _netze.kugel, _netze.stahl, Vector3(0, -18.0, 0)).scale = Vector3.ONE * r; Formen.instanz(a, _netze.stacheln, _netze.vfarbe, Vector3(0, -18.0, 0)).scale = Vector3.ONE * r
			Formen.instanz(k, _netze.balken, _netze.gelb, Vector3(0, 18.4, 0)).scale = Vector3(90.0, 0.9, 1.1)
		"rotor":
			var a := Node3D.new(); k.add_child(a); d.arm = a
			for i in d.arme:
				var q := Node3D.new(); q.rotation.z = TAU * i / d.arme; a.add_child(q); Formen.instanz(q, _netze.balken, _netze.holz if _karte == "tempel" else _netze.stahl, Vector3(0, r * 0.5, 0)).scale = Vector3(1.5, r, 1.2)
				for j in 3: Formen.instanz(q, _netze.balken, _netze.rot, Vector3(0, r * (0.45 + j * 0.25), 0)).scale = Vector3(1.6, 0.9, 1.3)
			var na := Formen.instanz(k, _netze.stab, _netze.gelb, Vector3.ZERO, Vector3(PI / 2, 0, 0)); na.scale = Vector3(3.0, 2.4, 3.0); Formen.instanz(k, _netze.nadeln[0], canyon.mat_fels, Vector3(0, -1.0, -2.6)).scale = Vector3(1.0, 1, 1.0)
		"schieber":
			d.fl = []
			for x in [-1.0, 1.0]:
				var q := Node3D.new(); k.add_child(q); d.fl.append(q); Formen.instanz(q, _netze.balken, canyon.mat_fels if _karte != "neon" else _netze.stahl, Vector3(x * 20.0, -6.0, 0)).scale = Vector3(40.0, 66.0, 2.6)
				Formen.instanz(q, _netze.balken, _netze.warn_mat if _karte != "neon" else _netze.laser_mat, Vector3(x * 0.1, 0, 0)).scale = Vector3(0.5, 22.0, 2.8)
			klein = false
		"laser":
			var a := Node3D.new(); k.add_child(a); d.arm = a
			if d.hoch: a.rotation.z = PI / 2
			var la := Formen.instanz(a, _netze.stab, _netze.laser_mat, Vector3.ZERO, Vector3(0, 0, PI / 2)); la.scale = Vector3(0.5, 60.0, 0.5)
			for x in [-1.0, 1.0]: Formen.instanz(a, _netze.kugel, _netze.stahl, Vector3(x * 12.0, 0, 0)).scale = Vector3(1.2, 0.5, 0.5)
		"fontaene":
			k.position.y = Fluss.pegel(s); var sa := Formen.instanz(k, _netze.stab, canyon.mat_lava if canyon.karte.get("lava", false) else _netze.weiss, Vector3(0, 24.0, 0)); sa.scale = Vector3(r * 2.0, 48.0, r * 2.0); d.arm = sa
			var c := CPUParticles3D.new(); c.amount = 36; c.lifetime = 1.5; c.preprocess = 1.5; c.direction = Vector3.UP; c.spread = 7.0; c.initial_velocity_min = 24.0; c.initial_velocity_max = 40.0; c.gravity = Vector3(0, -22, 0); c.color = Color(3.0, 0.9, 0.15); var qm := QuadMesh.new(); qm.size = Vector2.ONE * 1.6; var ma: StandardMaterial3D = _dunst.duplicate(); ma.albedo_color = Color(1, 1, 1, 0.9) if not canyon.karte.get("lava", false) else Color(1.0, 0.45, 0.12, 0.95); qm.material = ma; c.mesh = qm; k.add_child(c); d.funken = c
			var gl := Formen.instanz(k, _netze.ring, _netze.boden_mat, Vector3(0, 0.6, 0), Vector3(PI / 2, 0, 0)); gl.scale = Vector3.ONE * (r + 0.8) / 3.4
		"insel":
			Formen.instanz(k, canyon.inseln[int(s) % 2], canyon.mat_fels, Vector3.ZERO, Vector3(0, d.takt, 0)).scale = Vector3.ONE * r; klein = false
			for j in 5: var w: float = d.takt + j * 2.4; Formen.instanz(k, canyon.netz_deko.baum, canyon.mat_deko.baum, Vector3(cos(w), 0, sin(w)) * r * (0.25 + 0.1 * j), Vector3(0, w, 0)).scale = Vector3.ONE * (0.9 + 0.2 * j)
		"wind":
			var c := CPUParticles3D.new(); c.position.z = -d.lang * 0.5; c.amount = 60; c.lifetime = 1.1; c.preprocess = 1.1; c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; c.emission_box_extents = Vector3(24, 13, d.lang * 0.5); c.direction = Vector3(signf(d.kraft), 0, 0); c.spread = 2.0; c.gravity = Vector3.ZERO; c.initial_velocity_min = 24.0; c.initial_velocity_max = 38.0; c.color = Color(1, 1, 1, 0.55)
			var qm := BoxMesh.new(); qm.size = Vector3(4.5, 0.06, 0.06); var ma := StandardMaterial3D.new(); ma.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; ma.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; ma.albedo_color = Color(1, 1, 1, 0.5); qm.material = ma; c.mesh = qm; k.add_child(c)
	if klein: _nur_direkt(k)
	film.nimm_ding(true, d); d.knoten = k; _dinge.append(d)

## Für die Wiederholung: stellt ein aufgezeichnetes Ding wieder hin
func _stelle_auf(neu: bool, d: Dictionary) -> void:
	var q := d.duplicate(); q.weg = false
	if neu: _ding2(q)
	else: _ding(q.art, q.s, q.x, q.h, q.r); _dinge[-1].merge(q, true)
func _kondor(d: Dictionary, dt: float) -> void:
	d.takt += dt * 5.0; d.x += cos(d.takt * 0.35) * 2.2 * dt; d.knoten.position = _ort(d.s, d.x, d.h)
	for i in 2: d.fl[i].rotation.z = (1.0 if i == 0 else -1.0) * (0.15 + 0.35 * sin(d.takt))
func _ort(s: float, x: float, h: float) -> Vector3: return Vector3(Fluss.mitte(s) + x, Fluss.glatt(s) + h, -s)

## Bewegt die Hindernisse des Parkours
func _bewege(d: Dictionary) -> void:
	var k: Node3D = d.knoten; var t := pzeit + _phase
	match d.art:
		"pring", "kontrolle", "ziel":
			if d.has("wx"): d.x = d.x0 + sin(t * d.tempo + d.takt) * d.wx; d.h = d.h0 + sin(t * d.tempo + d.takt) * d.wy; k.position = Vector3(Fluss.mitte(d.s) + d.x, Fluss.glatt(d.s) + d.h, -d.s)
			if d.art == "pring": d.ring.material_override = _feuermat(_karte, d == naechster)
		"drohne": d.x = d.x0 + sin(t * d.tempo + d.takt) * d.wx; k.position = Vector3(Fluss.mitte(d.s) + d.x, Fluss.glatt(d.s) + d.h + 0.4 * sin(t * 3.0 + d.takt), -d.s); k.rotation.z = -cos(t * d.tempo + d.takt) * 0.3
		"pendel": d.w = 0.95 * sin(t * d.tempo + d.takt); d.arm.rotation.z = d.w
		"rotor": d.w = fposmod(t * d.tempo + d.takt, TAU); d.arm.rotation.z = d.w
		"schieber":
			d.auf = lerpf(0.6, d.r, clampf(0.90 + 0.95 * sin(t * d.tempo + d.takt), 0.0, 1.0)); d.fl[0].position.x = -d.auf; d.fl[1].position.x = d.auf
		"laser": d.w = d.r * sin(t * d.tempo + d.takt); d.arm.position = Vector3(d.w, 0, 0) if d.hoch else Vector3(0, d.w, 0)
		"fontaene":
			var f := sin(t * d.tempo + d.takt); d.an = f > 0.45; d.voll = move_toward(d.get("voll", 0.0), 1.0 if d.an else 0.0, 0.10); d.arm.scale.y = maxf(0.01, 48.0 * d.voll); d.arm.position.y = 24.0 * d.voll; d.arm.visible = d.voll > 0.02; d.funken.emitting = f > -0.05

## Abstand zu den neuen Hindernissen, 0 = Berührung
func _luftweg2(d: Dictionary) -> float:
	var ds: float = d.s - _s; var dx: float = _x - d.x; var dh: float = _h - d.h
	match d.art:
		"zapfen":   # hängt von der Decke, Spitze bei h
			var o := dh; var r: float = 1.7 * d.r * pow(clampf(o / 26.0, 0.0, 1.0), 0.72); return Vector2(dx, ds).length() - r - 0.3 if o > 0 else Vector2(Vector2(dx, ds).length(), o).length()
		"steg": return Vector2(maxf(absf(ds) - 2.4, 0.0), maxf(absf(dh) - 2.1, 0.0)).length() - 0.3
		"drohne": return Vector3(dx, ds, dh).length() - 1.7
		"pendel": var b := Vector2(sin(d.get("w", 0.0)) * 18.0, 18.0 - cos(d.get("w", 0.0)) * 18.0); return Vector3(dx - b.x, dh - b.y, ds).length() - d.r - 0.35
		"rotor":
			var l := Vector2(dx, dh); if l.length() > d.r: return Vector2(l.length() - d.r, ds).length()
			var w := fposmod(atan2(-dx, dh) - d.get("w", 0.0), TAU / d.arme); w = minf(w, TAU / d.arme - w)
			return Vector2(maxf(l.length() * sin(minf(w, PI / 2)) - 0.75, 0.0), maxf(absf(ds) - 0.6, 0.0)).length() - 0.35
		"schieber": return maxf(d.get("auf", 9.0) - absf(dx) - 0.55, 0.0) if absf(ds) < 1.5 and dh > -39.0 and dh < 27.0 else maxf(absf(ds) - 1.5, 0.4)
		"laser": return Vector2((dx if d.hoch else dh) - d.get("w", 0.0), ds).length() - 0.45
		"fontaene": return Vector2(dx, ds).length() - d.r - 0.2 if d.get("voll", 0.0) > 0.5 else 9.0
		"insel":
			var ob: float = dh; if ob > 0: return Vector2(maxf(Vector2(dx, ds).length() - d.r, 0.0), ob).length() - 0.5
			return Vector2(dx, ds).length() - d.r * 1.05 * pow(clampf(1.0 + ob / (1.55 * d.r), 0.0, 1.0), 0.72) - 0.4
	return 99.0

func _pruefe_parkour(dt: float) -> void:
	pzeit += dt; var li := _x + _grenze(_s, _h, -1.0); var re := _grenze(_s, _h, 1.0) - _x; var bo := _h - canyon.boden(_s, _x); naehe = minf(minf(li, re), bo); bodenhoehe = bo; wind = 0.0; var nr := {}
	if naehe < 0.55:
		if _schutz > 0:
			if bo <= minf(li, re): _h += 0.7 - bo
			else: _x += 0.6 - li if li < re else re - 0.6
		else: _unfall("In die Wolken gefallen" if canyon.karte.art == "himmel" else "Bodenkontakt!" if bo <= minf(li, re) else "An der Wand!"); if zustand != FLUG or _zurueck_in > 0: return
	for d in _dinge:
		_bewege(d); var ds: float = d.s - _s; var art: String = d.art
		if art in ["pring", "tor"] and not d.weg and ds > 0 and nr.is_empty(): nr = d
		match art:
			"pring", "kontrolle", "ziel":
				if d.weg or ds > 0: continue
				d.weg = true; var ab := Vector2(d.x - _x, d.h - _h).length()
				if art == "ziel": _ring_knall("ziel", d.r); _parkour_ende(true); return
				if art == "kontrolle":
					_kp = d.s; _kp_ringe = [ringe_ok, ringe_weg]; canyon.halte_ab = _kp; _spiele("leben", 1.2); hud.melde("Kontrollpunkt", Hud.GOLD); _ring_knall("kontrolle", d.r)
					if ab < d.r and herzen < Parkour.HERZEN: herzen += 1; hud.melde("+1 Herz", Hud.KNOCHEN)
				elif ab < d.r + 0.5:
					ringe_ok += 1; d.knoten.visible = false; tempo += 3.0; _ring_knall(_karte, d.r); _spiele("tor", 1.5 + 0.04 * (ringe_ok % 8))
					if schub_zeit <= 0: ladung = minf(1.0, ladung + 0.14)
					if modus == JAGD: vorsprung = minf(VORSPRUNG_MAX, vorsprung + RING_PLUS); hud.melde("+%d m" % int(RING_PLUS + 2.0), Hud.GOLD)
				elif modus == JAGD: ringe_weg += 1; _spiele("ende", 1.5); vorsprung -= 4.0; hud.melde("Ring verpasst", Hud.GLUT)
				else:
					ringe_weg += 1; _spiele("ende", 1.5); _herz_weg("Ring verpasst!")
					if zustand != FLUG: return
				continue
			"portal":
				if ds <= 0: _durch_portal(d.zu); return
				if ds < 260.0 and not d.has("ruf"): d.ruf = true; hud.melde("Portal voraus!", Hud.GOLD)
				continue
			"wind":
				if ds < 0 and ds > -d.lang: wind = d.kraft * minf(1.0, minf(-ds, d.lang + ds) / 10.0)
				continue
			"kondor":
				_kondor(d, dt)
		if absf(ds) < 32.0 and not d.weg:
			var a := _luftweg(d) if art in ["nadel", "bruecke", "seil", "tor", "kondor", "ballon"] else _luftweg2(d); naehe = minf(naehe, maxf(a, 0.0))
			if a < 0.35 and _schutz <= 0:
				_unfall({nadel = "Felssäule!", bruecke = "Brücke!", seil = "Hängebrücke!", tor = "Loch verfehlt!", kondor = "Vogel!", ballon = "Ballon!", zapfen = "Tropfstein!", steg = "Steg!", drohne = "Drohne!", pendel = "Abrissbirne!", rotor = "Drehbalken!", schieber = "Tor war zu!", laser = "Laser!", fontaene = "Verbrannt!", insel = "Insel gerammt!"}.get(art, "Unfall!"))
				if modus != JAGD or zustand != FLUG: return
				d.weg = true
				if art in ["tor", "schieber"]: _x = lerpf(_x, d.x, 0.7); _vx = 0.0
				if art == "tor": _h = lerpf(_h, d.h, 0.7); _vh = 0.0
				continue
		if ds < -3.0 and not d.weg:
			d.weg = true
			if art == "tor": ringe_ok += 1; _spiele("tor", 1.2); _ring_knall(_karte, d.r)
	naechster = nr
	if naehe < NAH and _schutz <= 0: if schub_zeit <= 0: ladung = minf(1.0, ladung + dt * (1.0 - naehe / NAH) * 0.14)

func _wetter_blitz(dt: float) -> void:
	if _wetter != null: _wetter.position = kamera.position + Vector3(sin(_kam_gier), 0.1, -cos(_kam_gier)) * 26.0
	if _karte != "sturm" or zustand == PAUSE: return
	_blitz_in -= dt; _blitzt = maxf(0.0, _blitzt - dt * 3.2)
	if _blitz_in <= 0: _blitz_in = _rng.randf_range(2.5, 7.0); _blitzt = 1.0; _spiele("ende", 0.35)
	umwelt.tonemap_exposure = 1.12 + 1.3 * _blitzt * (0.6 + 0.4 * sin(Fluss.zeit * 60.0))

func _baue_klang() -> void:
	for n in ["stoss", "fund", "leben", "tor", "schub", "ende", "schrei"]:
		var a := AudioStreamPlayer.new(); a.stream = load("res://assets/%s.wav" % n); a.volume_db = -5; a.max_polyphony = 3; add_child(a); _klang[n] = a
	var w := AudioStreamPlayer.new(); w.stream = load("res://assets/wind.ogg"); w.stream.loop = true; w.volume_db = -12; add_child(w); w.play(); _klang.wind = w
	var gr := AudioStreamPlayer.new(); gr.stream = load("res://assets/grollen.ogg"); gr.stream.loop = true; gr.volume_db = -60; add_child(gr); _klang.grollen = gr
	musik = Musik.new(); add_child(musik)
func _ton() -> void: AudioServer.set_bus_mute(0, not ton_an)
func _spiele(n: String, hoehe := 1.0) -> void: _klang[n].pitch_scale = hoehe; _klang[n].play()

# ---------------------------------------------------------------- Eingabe
func _stelle_ein(nr: int) -> void:
	match nr:
		0: lenkung.an = not lenkung.an
		1: lenkung.stufe = (lenkung.stufe + 1) % 3
		2: laden.stick_rechts = not laden.stick_rechts
		3: laden.stick_groesse = (laden.stick_groesse + 1) % 3
		4: laden.stick_umgekehrt = not laden.stick_umgekehrt
		5: ton_an = not ton_an; _ton()
		6:
			laden.grafik = (laden.grafik + 1) % 3
			if laden.grafik == 0: laden.auto_stufe = -1
			_grafik()
	_loslassen(); _spiele("fund", 1.3); _speichere()

func _loslassen() -> void: _finger = -1; _wisch_finger = -1; knueppel = Vector2.ZERO

## Der Analogstick ist zu sehen, wenn er gewählt ist oder das Handy keinen Neigungssensor liefert.
func stick_da() -> bool: return not lenkung.aktiv() and (mobil() or not lenkung.an)

func _stick(p: Vector2) -> void: knueppel = ((p - hud.stick_mitte()) / hud.stick_radius()).limit_length(1.0)

## Stick mit kleiner Totzone; die Empfindlichkeit bestimmt, wie früh er voll ausschlägt.
func _stick_wert() -> Vector2:
	var l := knueppel.length()
	if l < 0.08: return Vector2.ZERO
	var v := knueppel / l * pow((l - 0.08) / 0.92, [1.9, 1.35, 0.95][lenkung.stufe])
	return Vector2(v.x, v.y if laden.stick_umgekehrt else -v.y)

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			if hud.beruehrt(e.position): return
			if stick_da() and _finger < 0 and e.position.distance_to(hud.stick_mitte()) < hud.stick_radius() * 2.0: _finger = e.index; _stick(e.position)
			elif _wisch_finger < 0: _wisch_finger = e.index; _wisch = Vector2.ZERO
		elif e.index == _finger: _finger = -1; knueppel = Vector2.ZERO
		elif e.index == _wisch_finger: _wisch_finger = -1
	elif e is InputEventScreenDrag and zustand == SHOP: buehne.gezogen = clampf(e.relative.x * 0.006, -0.12, 0.12) if hud.auf_buehne(e.position) else buehne.gezogen
	elif e is InputEventScreenDrag and (zustand == FLUG or hud.einstellungen):
		if e.index == _finger: _stick(e.position)
		elif e.index == _wisch_finger:   # der freie Daumen wischt Kunststücke
			_wisch += e.relative
			var g := get_viewport().get_visible_rect().size
			if absf(_wisch.x) > g.x * 0.17 and absf(_wisch.x) > absf(_wisch.y): rolle(signf(_wisch.x)); _wisch = Vector2.ZERO
			elif _wisch.y < -g.y * 0.08: salto(); _wisch = Vector2.ZERO
	elif e is InputEventKey and e.pressed and not e.echo:
		if hud.einstellungen: hud.einstellungen = not (e.keycode in [KEY_ESCAPE, KEY_ENTER]); return
		if e.keycode in [KEY_SPACE, KEY_ENTER]:
			if zustand == FLUG: schub()
			elif zustand == PAUSE: pause()
			elif zustand == FILM: beende_film()
			elif zustand == ENDE and modus != ENDLOS: neustart()
			elif zustand in [START, ENDE]: modus = ENDLOS; starte()
		elif e.keycode == KEY_R: rolle(0.0)
		elif e.keycode == KEY_F: salto()
		elif e.keycode in [KEY_ESCAPE, KEY_P]: pause()

func _notification(was: int) -> void:
	if was == NOTIFICATION_APPLICATION_PAUSED or was == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if zustand == FLUG and mobil(): pause()
	elif was == NOTIFICATION_WM_GO_BACK_REQUEST:
		if hud.einstellungen: hud.einstellungen = false
		elif zustand == FLUG: pause()
		elif zustand == FILM: beende_film()
		elif zustand in [WERKSTATT, ENDE, LEVELWAHL, SHOP]: hud.start_bild_gewuenscht.emit()
		else: laden.speichere(); get_tree().quit()

func starte() -> void:
	_schliesse_fenster()
	_jagd_aus(); zustand = FLUG; strecke = 0; fang = 0; muenzen = 0; kraft_max = laden.wirkung("kraft"); kraft = kraft_max; leben = int(laden.wirkung("schutz")); gelandet = false; am_boden = false; tore = 0; _tor_ab = 330.0 + katapult_weg(); _boden_frei = 0.0; _rekord_da = false; _rekord_alt = laden.rekord; katapult = laden.wirkung("start"); ladung = 0.3; kombo = 0; topf = 0; nah_zeit = 0; weg_zeit = 0; ringe = 0; bruecken = 0; rollen = 0; laengster = 0; schub_zeit = 0; _schutz = 1.5; _abschnitt = 0; _rolle = 0; _salto = 0
	flieger.oeffne_schirm(false); lenkung.eiche(); _zurueck(); _h = 56.0; _vh = -8.0
	hud.neu(); hud.ansage("GRAND CANYON", "Alle 1.000 m eine neue Welt"); _spiele("schub", 0.8)
	if katapult > 0: hud.melde("Katapult: %d m" % int(katapult), Hud.GOLD); tempo = 70.0

func pause() -> void:
	if zustand == FLUG: zustand = PAUSE; _loslassen()
	elif zustand == PAUSE: zustand = FLUG; lenkung.eiche()

func schub() -> void:
	if zustand != FLUG or ladung < 1.0 or schub_zeit > 0: return
	schub_zeit = 2.2 if modus != ENDLOS else laden.wirkung("schub"); _spiele("schub"); hud.melde("Nachbrenner!", Hud.GOLD)

func rolle(r: float) -> void:
	if zustand != FLUG or _rolle > 0 or _salto > 0 or _rolle_pause > 0: return
	_rolle = 1.0; _rolle_r = r if r != 0.0 else (1.0 if _ein.x >= 0 else -1.0); _rolle_pause = 1.3; _vx += _rolle_r * 9.0; _spiele("schub", 1.8)
func salto() -> void:
	if zustand != FLUG or _rolle > 0 or _salto > 0 or _rolle_pause > 0: return
	_salto = 1.0; _rolle_pause = 1.8; _vh += 7.0; _spiele("schub", 2.0)

# ---------------------------------------------------------------- Flug
func _process(dt: float) -> void:
	_leistung(dt); dt = minf(dt, 0.05); lenkung.lies(dt)
	musik.spiele("flug" if zustand in [FLUG, PAUSE, ENDE, FILM] else "menue", zustand in [PAUSE, ENDE], ton_an)
	if zustand == PAUSE: _klang.grollen.volume_db = -60.0; return
	Fluss.zeit = fmod(Fluss.zeit + dt, 3600.0); RenderingServer.global_shader_parameter_set("fluss_zeit", Fluss.zeit)
	if zustand == SHOP: buehne.bewege(dt); return
	if zustand == FILM: _zeige_film(dt); return
	ende_zeit = ende_zeit + dt if zustand == ENDE else 0.0
	if ende_zeit > 2.3 and not fenster and film.da(): _oeffne_fenster()
	if fenster: _zeige_film(dt); return
	if zustand == FLUG and ueber > 0: _im_tunnel(dt); return
	if zustand == FLUG and _zurueck_in > 0:   # trudeln, dann an den Kontrollpunkt
		_zurueck_in -= dt; _s += tempo * dt * 0.4; _h = maxf(canyon.boden(_s, _x) + 0.8, _h - 7.0 * dt); hud.blende = clampf(1.0 - _zurueck_in / 0.35, 0.0, 1.0); hud.blende_aus = true
		if _zurueck_in <= 0: _an_kontrolle()
	else: _fliege(dt)
	if zustand == FLUG and modus == JAGD:
		_erzeuge_parkour(); _pruefe_parkour(dt)
		if zustand == FLUG and ueber <= 0: _jage(dt)
	elif zustand == FLUG and modus == PARKOUR:
		if _zurueck_in <= 0: _erzeuge_parkour(); _pruefe_parkour(dt)
	elif zustand == FLUG:
		if _karte == "canyon": _erzeuge()
		else: _erzeuge_parkour()
		_pruefe(dt); _rekordmarke()
	elif zustand == START and _s > 1500.0: _zurueck()
	canyon.aktualisiere(_s); _setze(dt)
	if zustand == FLUG and _zurueck_in <= 0 and ueber <= 0: film.nimm(dt)
	if modus == JAGD: _setze_jaeger(dt)
	_kamera(dt); _wetter_blitz(dt); _bewege_knall(dt)
	_licht_takt -= dt
	if _licht_takt <= 0: _licht_takt = 0.2; _licht()

func _fliege(dt: float) -> void:
	if zustand == ENDE or zustand == WERKSTATT:   # am Schirm
		tempo = lerpf(tempo, 5.0, 1.0 - exp(-dt * 1.8)); _s += tempo * dt; _vx = lerpf(_vx, 0.0, dt * 2.0); _x += _vx * dt
		_h = maxf(canyon.boden(_s, _x) + 3.5, _h - 2.2 * dt); _ein = Vector2.ZERO; return
	var z := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_down", "ui_up"))
	if z == Vector2.ZERO:
		z = Vector2(lenkung.wert(), lenkung.nick()) if lenkung.aktiv() else _stick_wert()
	var pk := modus != ENDLOS and zustand == FLUG
	var seit := 25.0 if pk else laden.wirkung("wendig") if zustand == FLUG and katapult <= 0 else 24.0
	var flieh := clampf(-Fluss.kurve(_s) * tempo * tempo * FLIEHKRAFT, -9.0, 9.0) if zustand == FLUG else 0.0
	var auto := autopilot or katapult > 0 or zustand != FLUG or vorspann > 0
	if auto:
		var b := kurs.bahn_bei(_s + tempo * 0.30) if pk or (zustand == FLUG and _karte != "canyon") else _bahn_bei(_s + tempo * 0.30) if zustand == FLUG else Vector2(sin(_s * 0.012) * 7.0, 30.0 + 7.0 * sin(_s * 0.017))
		if katapult > 0: b.y = maxf(b.y, 24.0)   # am Ende in sicherer Höhe loslassen
		z = Vector2(clampf(((b.x - _x) * 2.6 - flieh - wind) / seit, -1, 1), clampf((b.y - _h) * 0.22, -1, 1))
	_ein = _ein.lerp(z, 1.0 - exp(-dt * 7.0))
	var grund: float = kurs.level.tempo if pk else laden.wirkung("tempo") + minf(strecke * TEMPO_ZUWACHS, 8.0) if zustand == FLUG else 45.0
	var soll: float = grund - (_ein.y * 20.0 if _ein.y > 0 else _ein.y * STURZ) + ((20.0 if pk else 18.0 + 1.6 * laden.stufen.schub) if schub_zeit > 0 else 0.0) + (48.0 if katapult > 0 else 0.0)
	tempo = lerpf(tempo, maxf(soll, 33.0), 1.0 - exp(-dt * (0.9 if katapult <= 0 else 2.5)))
	# Steigen kostet Fahrt, ohne Fahrt sackt der Pilot durch
	var auftrieb := clampf((tempo - 27.0) / 11.0, 0.75 if _schutz > 0 else -0.2, 1.0)
	var svh := _ein.y * 17.0 * auftrieb if _ein.y > 0 else _ein.y * 25.0
	if tempo < 33.0: svh -= (33.0 - tempo) * 0.9
	if _h > 44.0: svh = minf(svh, (44.0 - _h) * 1.8)
	_vh = lerpf(_vh, svh, 1.0 - exp(-dt * 3.6)); _h += _vh * dt
	_vx = lerpf(_vx, _ein.x * seit * clampf(tempo / 45.0, 0.6, 1.25), 1.0 - exp(-dt * (3.4 + seit * 0.055))); _x += (_vx + flieh + wind) * dt
	var ds := tempo * dt / Fluss.laenge(_s); _s += ds
	_rolle_pause = maxf(0.0, _rolle_pause - dt); _schutz = maxf(0.0, _schutz - dt)
	if zustand != FLUG: return
	strecke += ds; _boden_frei = maxf(0.0, _boden_frei - dt)
	if pk: pass
	elif katapult > 0:
		katapult -= ds; _schutz = maxf(_schutz, 0.05); _boden_frei = 1.5
		if katapult <= 0: katapult = 0; _schutz = 1.2; lenkung.eiche(); hud.melde("Du fliegst!", Hud.KNOCHEN)
	elif schub_zeit <= 0:   # Kraft: Steigen kostet mehr, Nahflug und Sturzflug schonen
		var v := 1.0 + strecke / 13000.0 + 0.5 * maxf(0.0, _ein.y) - 0.35 * maxf(0.0, -_ein.y)
		if naehe < NAH: v *= 0.80
		kraft -= dt * v
		if kraft <= 0: kraft = 0; _sichere(); gelandet = true; _ende(); return
	if schub_zeit > 0: schub_zeit -= dt; ladung = maxf(0.0, schub_zeit / (2.2 if pk else laden.wirkung("schub")))
	if _rolle > 0:
		_rolle -= dt / 0.55
		if _rolle <= 0: _rolle = 0; rollen += 1; _trick("Fassrolle", 2)
	if _salto > 0:
		_salto -= dt / 0.85
		if _salto <= 0: _salto = 0; rollen += 1; _trick("Salto", 4)

func _setze(dt: float) -> void:
	var st := Fluss.steigung(_s); var gier := -atan(st) - _vx * 0.012; var nick := atan2(_vh, tempo) - atan(Fluss.gefaelle) + 0.10 * maxf(0.0, _ein.y)
	var roll := -_ein.x * 0.85
	if _rolle > 0: roll -= _rolle_r * TAU * smoothstep(0.0, 1.0, 1.0 - _rolle)
	if _salto > 0: nick += TAU * smoothstep(0.0, 1.0, 1.0 - _salto)
	flieger.position = Vector3(Fluss.mitte(_s) + _x, Fluss.glatt(_s) + _h, -_s)
	flieger.rotation = Vector3(nick, gier, roll) if not (zustand in [ENDE, WERKSTATT, SHOP]) else Vector3(0, gier, 0.12 * sin(Fluss.zeit * 1.3))
	flieger.visible = _schutz <= 0 or katapult > 0 or vorspann > 0 or fmod(_schutz, 0.2) > 0.07 or zustand != FLUG
	flieger.schub = move_toward(flieger.schub, 1.0 if schub_zeit > 0 or (katapult > 0 and zustand == FLUG) else 0.0, dt * 5.0); flieger.animiere(dt, tempo, _ein.x, _ein.y)
	flieger.force_update_transform()
	if not (zustand in [ENDE, WERKSTATT, SHOP]): flieger.spur(dt, _spurfarbe.lerp(Color(_spur_glut, 0.95), minf(_spur_t * 2.0, 1.0)))
	_klang.wind.volume_db = lerpf(-20.0, -4.0, clampf((tempo - 25.0) / 55.0, 0.0, 1.0)) if _klang.has("wind") else 0.0
	if _klang.has("wind"): _klang.wind.pitch_scale = clampf(0.6 + tempo / 90.0, 0.6, 1.7)

# ---------------------------------------------------------------- Hindernisse
func katapult_weg() -> float: return laden.wirkung("start")

func _bahn_bei(s: float) -> Vector2:
	var s0 := _s - 10.0; var v := Vector2(0, 34)
	for p in _spuren:
		if p[0] >= s: return v.lerp(p[1], smoothstep(s0, p[0], s))
		s0 = p[0]; v = p[1]
	return v

func _grenze(s: float, h: float, seite: float) -> float: return Fluss.breite(s) + canyon.abstand(s, h, seite)

func _erzeuge() -> void:
	if welt_ende < _s + 370.0 and _naechstes >= welt_ende - 60.0 and not _portal_da:   # am Ende der Welt steht das Portal
		_portal_da = true; var ph := clampf(_bahn.y, 16.0, 32.0); var px := (_grenze(welt_ende, ph, 1.0) - _grenze(welt_ende, ph, -1.0)) * 0.5; _bahn = Vector2(px, ph); _spuren.append([welt_ende, _bahn]); _ding2({art = "portal", s = welt_ende, x = px, h = ph, r = 9.0, weg = false, takt = 0.0})
	while _naechstes < _s + 370.0 and _naechstes < welt_ende - 60.0:
		var s := _naechstes; var hart := clampf((s - _s_start) / 4500.0, 0.0, 1.0); var alt := _bahn
		var spr := lerpf(11.0, 17.0, hart)
		_bahn.y = clampf(_bahn.y + _rng.randf_range(-1, 1) * lerpf(11.0, 16.0, hart), 11.0, 37.0)
		var sa: float = _spuren[-1][0] if not _spuren.is_empty() else _s; var va: Vector2 = _spuren[-1][1] if not _spuren.is_empty() else Vector2(_x, _h)
		# Felswand mit Loch: Abstand mindestens 240 m
		var tor := s - _s_start > _tor_ab and _rng.randf() < lerpf(0.20, 0.34, hart)
		if tor: _tor_ab = s - _s_start + 240.0
		# Bodenring kurz vor einer Wasserfallkante: dort steigt der Grund der Bahn entgegen
		var kante := floorf(s / Fluss.BECKEN) * Fluss.BECKEN; var br := kante - _rng.randf_range(3.0, 24.0); var tief := Vector2.INF
		if br > sa + 16.0 and br < s - 14.0 and _rng.randf() < 0.85 and br > _s_start + 130.0:
			var bx := va.x + _rng.randf_range(-1.0, 1.0) * minf(7.0, (br - sa) * 0.2); bx = clampf(bx, -Fluss.breite(br) - 5.0, Fluss.breite(br) + 5.0); bx = clampf(bx, va.x - (br - sa) * 0.3, va.x + (br - sa) * 0.3)
			tief = Vector2(bx, maxf(canyon.boden(br, bx) + lerpf(6.0, 4.7, hart), va.y - (br - sa) * 0.42))
			_bahn.y = minf(_bahn.y, tief.y + (s - br) * 0.20); _bahn.x = clampf(_bahn.x, bx - (s - br) * 0.25, bx + (s - br) * 0.25)
		else: _bahn.y = minf(_bahn.y, va.y + (s - sa) * 0.20)
		_bahn.x += _rng.randf_range(-1, 1) * spr
		_bahn.x = clampf(_bahn.x, -_grenze(s, _bahn.y, -1.0) + 4.8, _grenze(s, _bahn.y, 1.0) - 4.8)
		while not _spuren.is_empty() and _spuren[0][0] < _s - 60.0: _spuren.pop_front()
		if _spuren.is_empty(): _spuren.append([_s, Vector2(_x, _h)])
		# Zwischenpunkte, damit die Bahn auch zwischen zwei Hindernissen von den Wänden wegbleibt
		sa = _spuren[-1][0]; va = _spuren[-1][1]
		for i in [0.25, 0.5, 0.75]:
			var si := lerpf(sa, s, i); var b := va.lerp(_bahn, smoothstep(0.0, 1.0, i))
			if tief != Vector2.INF:
				if i == 0.5: si = br; b = tief
				elif i == 0.25: si = lerpf(sa, br, 0.5); b = va.lerp(tief, 0.5)
				else: si = lerpf(br, s, 0.5); b = tief.lerp(_bahn, 0.5)
			var li := 99.0; var re := 99.0
			for u in [-5.0, 0.0, 5.0]: li = minf(li, _grenze(si + u, b.y, -1.0)); re = minf(re, _grenze(si + u, b.y, 1.0))
			b.x = clampf(b.x, 5.2 - li, re - 5.2); b.y = maxf(b.y, canyon.boden(si, b.x) + (4.6 if tief != Vector2.INF else 7.0)); _spuren.append([si, b])
		_spuren.append([s, _bahn])
		if tief != Vector2.INF: var tb := _bahn_bei(br); _ding("bodenring", br, tb.x, tb.y)
		if _rng.randf() < 0.30 and _bahn.y < 31.0 and not tor: _ding("seil", s + 6.0, 0.0, _rng.randf_range(39.0, 43.0))
		var w := _rng.randf(); var se := -1.0 if _bahn.x > 0 else 1.0
		if tor: _ding("tor", s, _bahn.x, _bahn.y, TOR_RADIUS[0 if s < 1800.0 else 1 if s < 5000.0 else 2])
		elif w < 0.36:
			var n := 1 + int(_rng.randf() < 0.45 + 0.45 * hart)
			for i in n:
				var r := _rng.randf_range(1.8, 3.0); var x := _bahn.x + se * (r * 1.3 + 3.4 + _rng.randf() * 4.0)
				_ding("nadel", s + i * 9.0, x, _bahn.y + _rng.randf_range(4.0, 26.0), r); se = -se
		elif w < 0.50:
			var hb := _bahn.y + 8.0 if _bahn.y < 30.0 else _bahn.y - 14.0
			_ding("bruecke", s, 0.0, hb)
		elif w < 0.62: _ding("seil", s, 0.0, _bahn.y + (6.5 if _bahn.y < 34.0 else -4.5))
		elif w < 0.76:
			for i in 3: _ding("kondor", s + i * 6.0, _bahn.x + se * (5.5 + i * 2.5), _bahn.y + _rng.randf_range(-3.0, 4.0))
		elif w < 0.84 and Fluss.enge(s) > 0.6: _ding("ballon", s, _bahn.x + se * _rng.randf_range(8.5, 11.0), _bahn.y + _rng.randf_range(-3.0, 5.0))
		elif w < 0.90: _ding("thermik", s, _bahn.x, 0.0)
		# Ringe auf der sicheren Bahn
		var m := s - 26.0
		var rb := _bahn_bei(m)
		if _rng.randf() < 0.80:   # Münzreihe entlang der Bahn
			for i in 5: var sm := s - 52.0 + i * 5.0; var bm := _bahn_bei(sm); _ding("muenze", sm, bm.x, bm.y - 0.3)
		if _rng.randf() < 0.30:   # Edelsteine dicht an der Wand
			var sw := -1.0 if _rng.randf() < 0.5 else 1.0; var hw := clampf(_bahn_bei(s - 30.0).y + _rng.randf_range(-6.0, 6.0), 8.0, 44.0)
			for i in 3: var sm := s - 34.0 + i * 6.0; _ding("stein", sm, sw * (minf(_grenze(sm, hw, sw), minf(_grenze(sm - 3.0, hw, sw), _grenze(sm + 3.0, hw, sw))) - 2.6), hw)
		if _rng.randf() < 0.045 + 0.05 * float(leben < int(laden.wirkung("schutz"))): _ding("kasten", m, rb.x, rb.y)
		elif tief == Vector2.INF and _rng.randf() < 0.40: _ding("ring", m, rb.x, rb.y)
		_naechstes += lerpf(64.0, 50.0, hart) + _rng.randf_range(-4.0, 6.0)

func _ding(art: String, s: float, x: float, h: float, r := 1.0) -> void:
	var k: Node3D; var d := {art=art, s=s, x=x, h=h, r=r, weg=false, takt=_rng.randf() * TAU}
	if art == "bruecke": k = Formen.instanz(canyon, _netze.bruecken[_rng.randi() % 3], canyon.mat_fels, Vector3(Fluss.mitte(s), Fluss.glatt(s) + h, -s))
	elif art == "nadel": k = Formen.instanz(canyon, _netze.nadeln[_rng.randi() % 4], canyon.mat_fels, Vector3(Fluss.mitte(s) + x, Fluss.glatt(s) + h, -s), Vector3(0, _rng.randf() * TAU, 0)); k.scale = Vector3(r, 1, r)
	else:
		k = Node3D.new(); add_child(k); k.position = Vector3(Fluss.mitte(s) + x, Fluss.glatt(s) + h, -s); k.rotation.y = -atan(Fluss.steigung(s))
	match art:
		"muenze", "stein":
			var mi := Formen.instanz(k, _netze[art], _netze[art + "_mat"]); mi.layers = 2; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"tor":
			var ti := TOR_RADIUS.find(r); Formen.instanz(k, _netze.tore[ti], canyon.mat_fels)
			var kr := Formen.instanz(k, _netze.ring, _netze.warn_mat, Vector3(0, 0, Canyon.TOR_DICKE + 0.4)); kr.scale = Vector3(r * 1.14 / 3.4, r * 1.14 / 3.4, 0.8); kr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _feuerring(k, r * 1.16, _karte).position.z = Canyon.TOR_DICKE + 0.9
		"bodenring": _feuerring(k, 3.4, "boden")
		"ring": _feuerring(k, 3.4, _karte)
		"kasten": Formen.instanz(k, _netze.kasten, _netze.weiss); Formen.instanz(k, _netze.quer, _netze.rot); Formen.instanz(k, _netze.hoch, _netze.rot)
		"kondor":
			d.fl = []; Formen.instanz(k, _netze.vogel, _netze.feder); Formen.instanz(k, _netze.kopf, _netze.rot, Vector3(0, 0.03, -0.8))
			for se in [1.0, -1.0]: var f := Formen.instanz(k, _netze.fluegel, _netze.feder, Vector3(0.1 * se, 0.05, -0.1), Vector3(0, 0, 0)); f.scale = Vector3(se, 1, 1); d.fl.append(f)
		"ballon":
			var farben := [Color(0.92, 0.16, 0.05), Color(0.05, 0.42, 0.62), Color(0.95, 0.70, 0.10)]; var ma := _o(farben[_rng.randi() % 3], 0.02, 0.6); ma.set_shader_parameter("streifen", 0.32); ma.set_shader_parameter("leuchten", 0.12)
			Formen.instanz(k, _netze.huelle, ma, Vector3(0, 1.5, 0)); Formen.instanz(k, _netze.korb, _netze.korb_mat, Vector3(0, -5.4, 0))
			for i in 4: Formen.instanz(k, _netze.leine, _netze.korb_mat, Vector3(-0.6 if i % 2 else 0.6, -4.9, -0.6 if i < 2 else 0.6)).scale = Vector3(1, 1.9, 1)
		"seil":
			k.position = Vector3(Fluss.mitte(s), Fluss.glatt(s) + h, -s); k.rotation = Vector3.ZERO
			canyon._klein(canyon._viele(k, _netze.brett, _netze.holz, _netze.bretter))
			for z in 2: Formen.instanz(k, _netze.handlauf, _netze.holz, Vector3(0, 1.0, -0.75 if z == 0 else 0.75))
		"thermik":
			k.position.y = Fluss.pegel(s); var c := CPUParticles3D.new(); c.amount = 30; c.lifetime = 2.6; c.preprocess = 2.6; c.layers = 2; c.gravity = Vector3.ZERO; c.direction = Vector3.UP; c.spread = 5; c.initial_velocity_min = 18; c.initial_velocity_max = 28
			c.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING; c.emission_ring_axis = Vector3.UP; c.emission_ring_radius = 5.0; c.emission_ring_inner_radius = 1.0; c.emission_ring_height = 4.0; c.orbit_velocity_min = 0.0
			var qm := QuadMesh.new(); qm.size = Vector2(3.2, 3.2); qm.material = _dunst; c.mesh = qm; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; k.add_child(c)
	if not (art in ["nadel", "bruecke", "tor"]): _nur_direkt(k)
	film.nimm_ding(false, d)
	d.knoten = k; _dinge.append(d)

## Kleine Dinge brauchen kein Spiegelbild im Wasser
func _nur_direkt(k: Node) -> void:
	if k is VisualInstance3D: k.layers = 2
	for c in k.get_children(): _nur_direkt(c)

## Abstand des Piloten zu einem festen Hindernis (0 = Berührung)
func _luftweg(d: Dictionary) -> float:
	var dx: float = d.x - _x; var ds: float = d.s - _s
	match d.art:
		"nadel":
			var a: float = Vector2(dx, ds).length() - d.r * 1.22; var o: float = _h - d.h
			return a if o < 0 else Vector2(maxf(a, 0.0), o).length()
		"bruecke":
			var t := _x / Canyon.BOGEN
			return Vector2(ds, _h - d.h - 5.0 * (1.0 - t * t)).length() - (3.0 + 2.0 * t * t)
		"seil":
			return Vector2(ds, _h - d.h - 0.5 - 5.0 * pow(_x / Canyon.BOGEN, 2.0)).length() - 0.95
		"tor":   # im Koordinatensystem der Wand rechnen, sie steht quer zur Flugrichtung
			var q: Vector3 = d.knoten.transform.affine_inverse() * Vector3(Fluss.mitte(_s) + _x, Fluss.glatt(_s) + _h, -_s)
			var frei: float = d.r - Vector2(q.x, q.y).length() - 0.35; var tz := absf(q.z) - Canyon.TOR_DICKE
			return frei if tz < 0 else Vector2(tz, maxf(frei, 0.0)).length()
		"kondor": return Vector3(dx, ds, d.h - _h).length() - 1.1
		"ballon": return minf(Vector3(dx, ds, d.h + 1.5 - _h).length() - 4.7, Vector3(dx, ds, d.h - 5.2 - _h).length() - 1.2)
	return 99.0

func _pruefe(dt: float) -> void:
	# Wände und Boden
	pzeit += dt; wind = 0.0; var li := _x + _grenze(_s, _h, -1.0); var re := _grenze(_s, _h, 1.0) - _x; var bo := _h - canyon.boden(_s, _x)
	naehe = minf(minf(li, re), bo); var treffer := false; bodenhoehe = bo
	if bo < 0.6 and bo <= minf(li, re):
		if katapult <= 0 and _boden_frei <= 0: _bodenkontakt(); return
		_h = canyon.boden(_s, _x) + 0.7; _vh = maxf(_vh, 16.0)
	elif naehe < 0.55:
		treffer = true; _treffer()
		if li < re: _x -= li - 0.6; _vx = 15.0
		else: _x += re - 0.6; _vx = -15.0
	for d in _dinge:
		var neu: bool = d.art in NEU
		if neu: _bewege(d)
		var k: Node3D = d.knoten; var ds: float = d.s - _s; var dx: float = d.x - _x
		match d.art:
			"portal":
				if ds <= 0: _sichere(); _durch_portal(d.zu); return
				if ds < 260.0 and not d.has("ruf"): d.ruf = true; hud.melde("Portal voraus!", Hud.GOLD)
				continue
			"wind":
				if ds < 0 and ds > -d.lang and katapult <= 0: wind = 0.7 * d.kraft * minf(1.0, minf(-ds, d.lang + ds) / 10.0)
				continue
			"muenze", "stein":
				if d.weg: continue
				k.rotation.y = Fluss.zeit * 3.0 + d.s * 0.3
				var weite := laden.wirkung("magnet"); var ab := Vector3(dx, d.h - _h, ds).length()
				if ab < weite + 4.0 and weite > 3.0 and ds < 30.0:   # Magnet zieht an
					var zug := dt * 46.0 / maxf(ab, 0.5); d.x -= dx * minf(zug, 1.0); d.h -= (d.h - _h) * minf(zug, 1.0)
					k.position = Vector3(Fluss.mitte(d.s) + d.x, Fluss.glatt(d.s) + d.h, -d.s)
				if absf(ds) < 2.0 and Vector2(d.x - _x, d.h - _h).length() < 2.4:
					d.weg = true; k.visible = false; muenzen += 1; fang += MUENZE if d.art == "muenze" else MUENZE * 6.0
					_spiele("fund", 1.25 + 0.05 * (muenzen % 6) if d.art == "muenze" else 1.9)
				continue
			"ring", "kasten", "bodenring":
				if d.art == "kasten": k.rotation.y = Fluss.zeit * 1.5
				if not d.weg and absf(ds) < 1.6 and Vector2(dx, d.h - _h).length() < (3.9 if d.art != "kasten" else 3.0):
					d.weg = true; k.visible = false
					if d.art == "bodenring":
						ringe += 1; tempo += 4.0; kraft = minf(kraft_max, kraft + 1.0); _verdiene(6, "Bodenring"); _spiele("tor", 1.9); _ring_knall("boden", 3.4)
						if schub_zeit <= 0: ladung = minf(1.0, ladung + 0.14)
					elif d.art == "ring":
						ringe += 1; _verdiene(2, ""); tempo += 3.0; kraft = minf(kraft_max, kraft + 0.35); _spiele("tor", 1.7); _ring_knall(_karte, 3.4)
						if schub_zeit <= 0: ladung = minf(1.0, ladung + 0.09)
					else:
						_spiele("leben")
						if leben < int(laden.wirkung("schutz")): leben += 1; hud.melde("Erste Hilfe: +1 Schutz", Hud.GOLD)
						else: kraft = minf(kraft_max, kraft + 3.0); hud.melde("Energieriegel: +3 s Kraft", Hud.GOLD)
				continue
			"thermik":
				if absf(ds) < 9.0 and absf(dx) < 7.0:
					_vh += dt * 75.0
					if not d.weg: d.weg = true; kraft = minf(kraft_max, kraft + 2.0); hud.melde("Aufwind: +2 s Kraft", Hud.KNOCHEN); _spiele("schub", 1.4); if schub_zeit <= 0: ladung = minf(1.0, ladung + 0.15)
				continue
			"kondor":
				d.takt += dt * 5.0; d.x += cos(d.takt * 0.35) * 2.2 * dt; d.h += sin(d.takt * 0.5) * 1.2 * dt; k.position = Vector3(Fluss.mitte(d.s) + d.x, Fluss.glatt(d.s) + d.h, -d.s); k.rotation.z = -cos(d.takt * 0.35) * 0.4
				for i in 2: d.fl[i].rotation.z = (1.0 if i == 0 else -1.0) * (0.15 + 0.35 * sin(d.takt))
			"ballon": k.position.y = Fluss.glatt(d.s) + d.h + 0.6 * sin(Fluss.zeit * 0.7 + d.takt)
		if d.art == "tor" and not d.has("ruf") and ds < 190.0: d.ruf = true; hud.melde("Felswand! Durch das Loch!", Hud.GOLD)
		if absf(ds) < (30.0 if d.art == "tor" or neu else 14.0):
			var a := _luftweg2(d) if neu else _luftweg(d); naehe = minf(naehe, maxf(a, 0.0))
			if a < 0.35 and not d.weg:
				d.weg = true; treffer = true; _treffer(2 if d.art == "tor" else 1)
				if d.art == "tor": _x = lerpf(_x, d.x, 0.7); _h = lerpf(_h, d.h, 0.7); _vx = 0.0; _vh = 0.0; continue
				if d.art == "schieber": _x = lerpf(_x, d.x, 0.8); _vx = 0.0
				elif d.art in ["nadel", "ballon", "kondor", "zapfen", "drohne", "insel", "fontaene", "pendel"]: _vx = -signf(dx) * 17.0
				else: _vh = -7.0 if _h < d.h + 2.5 else 14.0   # nicht in den Boden drücken
		if not d.weg and ds < 0:
			d.weg = true
			if d.art == "tor": tore += 1; _verdiene(10, "Durchs Loch"); _ring_knall(_karte, d.r); _spiele("tor", 1.2); kraft = minf(kraft_max, kraft + 1.0)
			elif d.art in ["bruecke", "seil"]:
				var unter: bool = _h < d.h + 2.5
				if unter: bruecken += 1; _verdiene(6, "Unterflogen"); _spiele("tor", 1.4)
			elif d.art in ["kondor", "ballon"] and absf(dx) < 9.0 and absf(d.h - _h) < 8.0: _verdiene(2, "Knapp!")
		if zustand != FLUG: return
	while not _dinge.is_empty() and _dinge[0].s < _s - 40.0: _dinge.pop_front().knoten.queue_free()
	# Nahflug: Punkte sammeln sich im Topf und zählen erst, wenn du heil wegkommst
	if naehe < NAH and not treffer and _schutz <= 0:
		var f := 1.0 - naehe / NAH; nah_zeit += dt * (0.5 + f); weg_zeit = 0.0; kombo = mini(1 + int(nah_zeit / 1.1), 10)
		topf += dt * 4.0 * (0.25 + f) * kombo; laengster = maxf(laengster, nah_zeit)
		if schub_zeit <= 0: ladung = minf(1.0, ladung + dt * f * 0.22)
		_wackeln = maxf(_wackeln, f * f * 0.42)
	elif topf > 0:
		weg_zeit += dt
		if weg_zeit > 1.3: _sichere()

func _sichere() -> void:
	if topf >= 3: hud.melde("Nahflug +" + Hud.zahl(int(topf)), Hud.GOLD); _spiele("fund", 0.8)
	fang += topf; topf = 0; kombo = 0; nah_zeit = 0; weg_zeit = 0

func _trick(name_: String, n: int) -> void:
	if modus != ENDLOS: ladung = minf(1.0, ladung + 0.05) if schub_zeit <= 0 else ladung; return
	if topf > 0: topf += n * maxi(kombo, 1); weg_zeit = 0.0; hud.melde("%s +%d" % [name_, n * maxi(kombo, 1)], Hud.GOLD)
	else: _verdiene(n, name_)
	if schub_zeit <= 0: ladung = minf(1.0, ladung + 0.10)

func _verdiene(n: float, text: String) -> void:
	fang += n
	if text != "": hud.melde(text + " +" + str(int(n)), Hud.KNOCHEN)

## Wer den Boden oder das Wasser berührt, hat den Versuch verpatzt: Flug vorbei, halbes Geld
func _bodenkontakt() -> void:
	am_boden = true; topf = 0; kombo = 0; nah_zeit = 0; _wackeln = 1.0; _spiele("stoss", 0.8); hud.treffer()
	if mobil(): Input.vibrate_handheld(160)
	_h = canyon.boden(_s, _x) + 0.8; _ende()

func _treffer(staerke := 1) -> void:
	if _schutz > 0: return
	leben = maxi(0, leben - staerke); _schutz = 1.8; kraft = maxf(1.0, kraft - 2.0); tempo = maxf(tempo * 0.8, 38.0); _wackeln = 1.0; _spiele("stoss"); hud.treffer()
	if topf >= 3: hud.melde("Nahflug verloren", Hud.KNOCHEN)
	topf = 0; kombo = 0; nah_zeit = 0
	if mobil(): Input.vibrate_handheld(90)
	if leben <= 0: _ende()

## Flug zu Ende: abrechnen, Prämien und Aufträge gutschreiben
func _ende() -> void:
	zustand = ENDE; schub_zeit = 0; katapult = 0
	var f := laden.wirkung("wert"); var weit := int(strecke); neuer_rekord = weit > laden.rekord
	ergebnis = {gesammelt = int(fang * f), strecke = int(strecke / METER_JE_MUENZE * f), praemie = 0, auftraege = []}
	var e := int(strecke / Fluss.ABSCHNITT)
	while laden.etappe < e: laden.etappe += 1; ergebnis.praemie += int(70.0 * pow(laden.etappe, 1.6) / 5.0) * 5
	laden.rekord = maxi(laden.rekord, weit); laden.fluege += 1
	ergebnis.auftraege = laden.rechne_ab({ringe = ringe, muenzen = muenzen, bruecken = bruecken, rollen = rollen, nah = int(laengster), strecke = weit, tore = tore})
	ergebnis.gesamt = ergebnis.gesammelt + ergebnis.strecke + ergebnis.praemie
	for a in ergebnis.auftraege: ergebnis.gesamt += a.lohn
	ergebnis.abzug = ergebnis.gesamt - int(ergebnis.gesamt * BODEN_ANTEIL) if am_boden else 0; ergebnis.gesamt -= ergebnis.abzug
	laden.geld += ergebnis.gesamt; laden.speichere(); flieger.oeffne_schirm(true); hud.neu(); _spiele("leben" if gelandet else "ende")

func _speichere() -> void: laden.neigen = lenkung.an; laden.empfindlich = lenkung.stufe; laden.speichere()
func _lade() -> void: laden.lade(); lenkung.an = laden.neigen; lenkung.stufe = laden.empfindlich

## Wimpelkette quer durch die Schlucht an der bisherigen Bestweite
func _rekordmarke() -> void:
	if laden.rekord < 300 or _rekord_da: return
	var s := _s_start + _rekord_alt
	if _rekord_tor == null and s - _s < 360.0 and s > _s:
		_rekord_tor = Node3D.new(); add_child(_rekord_tor); _rekord_tor.position = Vector3(Fluss.mitte(s), Fluss.glatt(s) + 44.0, -s)
		Formen.instanz(_rekord_tor, _netze.handlauf, _netze.holz)
		var w := []
		for i in 61: var bx := (i - 30) * 1.1; w.append(Transform3D(Basis(), Vector3(bx, 5.0 * pow(bx / Canyon.BOGEN, 2.0) - 0.75, 0)))
		canyon._viele(_rekord_tor, _netze.wimpel, _netze.wimpel_mat, w)
	if strecke > _rekord_alt: _rekord_da = true; hud.ansage("NEUER REKORD", "Jeder Meter zählt"); _spiele("leben")

# ---------------------------------------------------------------- Welten und Portale
func _folgewelt() -> String:
	if modus == JAGD: return Karten.LEVEL[Karten.JAGD[(welt + 1) % 3].level].karte
	return Karten.LEVEL[(welt + 1) % 10].karte

func _baue_tunnel() -> void:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array(); var n := 28; var l := 12
	for j in l + 1:
		for i in n + 1:
			var w := TAU * i / n; var t := j / float(l); var r := 11.0 * (1.0 - 0.96 * smoothstep(0.93, 1.0, t)); v.append(Vector3(cos(w) * r, sin(w) * r, lerpf(16.0, -230.0, t))); uv.append(Vector2(i / float(n), t))
			if i < n and j < l: var q := j * (n + 1) + i; ix.append_array([q, q + 1, q + n + 1, q + 1, q + n + 2, q + n + 1])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = ix; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_tunnel = Formen.instanz(self, am, _shader("tunnel", {karte="wasser"})); _tunnel.layers = 2; _tunnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _tunnel.visible = false; _tunnel.extra_cull_margin = 40.0

## Hinein ins Portal: Der Pilot fliegt durch eine Röhre, dahinter wird die nächste Welt gebaut
func _durch_portal(zu: String) -> void:
	if ueber > 0: return
	ueber = 0.001; _gewechselt = false; _tunnel.visible = true; var m: ShaderMaterial = _tunnel.material_override; m.set_shader_parameter("a", Karten.RINGE[_karte][2]); m.set_shader_parameter("b", Karten.RINGE[zu][2]); m.set_shader_parameter("weiter", 0.0)
	hud.leuchte(Karten.RINGE[zu][1]); _spiele("tor", 0.6); _spiele("schub", 0.6); wind = 0.0; naechster = {}; _rolle = 0; _salto = 0; _ball_weg(); jaeger.visible = false; rueckspiegel.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _im_tunnel(dt: float) -> void:
	ueber += dt; tempo = lerpf(tempo, 60.0, dt * 2.0); _ein = _ein.lerp(Vector2(sin(ueber * 3.0) * 0.5, 0), dt * 6.0); _vx = lerpf(_vx, 0.0, dt * 5.0); _vh = lerpf(_vh, 0.0, dt * 5.0)
	if not _gewechselt:
		if ueber > 0.25: _gewechselt = true; _neue_welt()
	else: canyon.aktualisiere(_s)
	_setze(dt); _kamera(dt); _wackeln = maxf(_wackeln, 0.35); _tunnel.position = flieger.position + Vector3(0, 1.0, 0); _tunnel.rotation = Vector3(-atan(Fluss.gefaelle) * 0.6, _kam_gier, 0); _tunnel.material_override.set_shader_parameter("weiter", clampf(ueber / 1.6, 0.0, 1.0))
	if ueber > 1.5 and canyon.bereit(_s, 5):
		ueber = 0.0; canyon.eile = false; _tunnel.visible = false; _schutz = 1.0; hud.leuchte(Karten.RINGE[_karte][1]); _spiele("tor", 1.0); flieger._punkte.clear(); lenkung.eiche()
		if modus == JAGD: _beginne_etappe()
		else: hud.ansage(Karten.LEVEL[welt % 10].name.to_upper(), "Welt %d" % (welt + 1))

func _neue_welt() -> void:
	_raeume(); welt += 1; film.leere(); canyon.eile = true; pzeit = 0.0; _phase = _rng.randf() * 6.0
	if modus == JAGD: _lade_etappe()
	else:
		welt_ende = _s_start + (welt + 1) * Fluss.ABSCHNITT; var i := welt % 10; var l: Dictionary = Karten.LEVEL[i].duplicate(); var runde := welt / 10
		if i == 0: _lade_karte("canyon", 0.0, 0.0); _bahn = Vector2(0, 32); _naechstes = _s + 150.0; _x = 0.0; _h = 32.0
		else:
			_lade_karte(l.karte, l.versatz + runde * 0.9, l.get("schmal", Karten.KARTEN[l.karte].schmal) * maxf(0.75, 1.0 - 0.012 * welt))
			var v: float = laden.wirkung("tempo") + minf(strecke * TEMPO_ZUWACHS, 8.0); l.abst = 70.0 * maxf(1.0, v / 46.0); l.ring = 3.4; var vorrat := Array((l.folge as String).split(" ")).filter(func(a): return a != "k" and a != "ring")
			kurs.baue_welt(l, vorrat, canyon, _s, welt_ende - _s, 150.0, clampf((welt - 1) / 14.0, 0.0, 1.0), _rng.randi()); _fuelle_welt(); var b := kurs.bahn_bei(_s); _x = b.x; _h = b.y
	_vx = 0.0; _vh = 0.0; canyon.aktualisiere(_s); _setze(0.016); _kamera(1.0); _licht()

## Münzen, Edelsteine und Verbandskästen für eine fertig gebaute Welt, dafür weniger Ringe
func _fuelle_welt() -> void:
	var neu := []; var kasten := false
	for d in kurs.dinge:
		if d.art == "pring":
			if _rng.randf() < 0.55: continue
			d.art = "kasten" if not kasten and _rng.randf() < (0.35 if leben < int(laden.wirkung("schutz")) else 0.12) else "ring"; kasten = kasten or d.art == "kasten"; d.erase("wx"); d.r = 1.0
		neu.append(d)
	var s := _s + 95.0; var karg: bool = canyon.karte.art == "himmel"
	while s < welt_ende - 60.0:
		if _rng.randf() < 0.80:
			for i in 5: var sm := s + i * 5.0; var b := kurs.bahn_bei(sm); neu.append({art = "muenze", s = sm, x = b.x, h = b.y - 0.3, r = 1.0, weg = false})
		if not karg and _rng.randf() < 0.32:
			var sw := -1.0 if _rng.randf() < 0.5 else 1.0; var hw: float = kurs.bahn_bei(s + 30.0).y + _rng.randf_range(-4.0, 4.0)
			for i in 3: var sm := s + 24.0 + i * 6.0; var gz := minf(_grenze(sm, hw, sw), minf(_grenze(sm - 3.0, hw, sw), _grenze(sm + 3.0, hw, sw))); if hw > canyon.boden(sm, sw * (gz - 2.6)) + 2.5: neu.append({art = "stein", s = sm, x = sw * (gz - 2.6), h = hw, r = 1.0, weg = false})
		s += _rng.randf_range(52.0, 74.0)
	neu.sort_custom(func(a, b): return a.s < b.s); kurs.dinge = neu

# ---------------------------------------------------------------- Verfolgungsjagd
const RING_PLUS := 3.0
func starte_jagd() -> void:
	_schliesse_fenster()
	_shop_bild(false); modus = JAGD; zustand = FLUG; _raeume(); ueber = 0.0; _tunnel.visible = false; canyon.eile = false; film.leere(); welt = 0
	strecke = 0; fang = 0; muenzen = 0; kraft_max = 1.0; kraft = 1.0; leben = 99; ringe_ok = 0; ringe_weg = 0; pzeit = 0.0; geschafft = false; gelandet = false; am_boden = false; katapult = 0.0; ladung = 0.4; kombo = 0; topf = 0; nah_zeit = 0; weg_zeit = 0; schub_zeit = 0; _boden_frei = 0.0; _phase = 0.0; _s = 60.0; _s_start = 60.0; _zurueck_in = 0.0; _rolle = 0; _salto = 0; vorsprung = VORSPRUNG_START; _ein = Vector2.ZERO; wind = 0.0
	flieger.oeffne_schirm(false); lenkung.eiche(); _loslassen(); _lade_etappe(); canyon.aktualisiere(_s, true); hud.neu(); _beginne_etappe(); _setze(0.016); _kamera(1.0); _licht()
	spiegelbild.render_target_update_mode = SubViewport.UPDATE_DISABLED; _mat_wasser.set_shader_parameter("spiegel_an", 0.0); _klang.grollen.play()

func _lade_etappe() -> void:
	var e: Dictionary = Karten.JAGD[welt % 3]; var l: Dictionary = Karten.LEVEL[e.level].duplicate(); l.tempo = minf(43.0 + 1.6 * welt, 58.0); l.abst = 68.0 * l.tempo / 44.0; l.ring = 3.9
	_lade_karte(l.karte, l.versatz + welt * 0.8, Karten.KARTEN[l.karte].schmal); welt_ende = _s + Karten.JAGD_LAENGE
	kurs.baue_welt(l, e.vorrat, canyon, _s, Karten.JAGD_LAENGE, 170.0, clampf(welt * 0.12, 0.0, 0.95), _rng.randi()); var b := kurs.bahn_bei(_s); _x = b.x; _h = b.y; _vx = 0.0; _vh = 0.0; tempo = l.tempo; jaeger.setze_art(e.jaeger); jaeger.speien = 0.0

func _beginne_etappe() -> void:
	var e: Dictionary = Karten.JAGD[welt % 3]; vorspann = 2.4; vorsprung = clampf(vorsprung + 15.0, 40.0, VORSPRUNG_MAX); _jx = _x; _jh = _h; _schutz = 2.6; _ball_in = 6.0; _schrei_in = 0.3; jaeger.visible = true; hud.ansage(e.name, e.tipp); rueckspiegel.render_target_update_mode = SubViewport.UPDATE_ALWAYS

func _jagd_aus() -> void:
	vorspann = 0.0; jaeger.visible = false; _ball_weg(); rueckspiegel.render_target_update_mode = SubViewport.UPDATE_DISABLED; _klang.grollen.stop()
	_setze_stufe()

func _rempler(text: String) -> void:
	_spiele("stoss", 0.85); hud.treffer(); hud.melde(text, Hud.GLUT); _wackeln = 1.0; _schutz = 1.5; tempo *= 0.72; vorsprung -= 11.0; _rolle = 0; _salto = 0
	if mobil(): Input.vibrate_handheld(110)

func _jage(dt: float) -> void:
	canyon.halte_ab = _s - 100.0; _schrei_in -= dt
	if vorspann > 0:
		vorspann -= dt
		if vorspann <= 0: vorspann = 0.0; lenkung.eiche(); hud.melde("Flieg!", Hud.KNOCHEN); _kamera(1.0)
	else:
		var dv: float = tempo - (float(kurs.level.tempo) + 1.5 + 0.55 * welt); vorsprung = minf(VORSPRUNG_MAX, vorsprung + (dv if dv < 0 else dv * 0.6) * dt)
	if jaeger.art == "drache" and _schrei_in <= 0: _schrei_in = _rng.randf_range(6.0, 9.0); _spiele("schrei", _rng.randf_range(0.85, 1.05))
	if jaeger.art == "drache" and vorspann <= 0: _feuerball(dt)
	if vorsprung <= 0: _erwischt()

## Der Drache spuckt auf die Stelle, an der du gerade fliegst: ausweichen!
func _feuerball(dt: float) -> void:
	if _ball.is_empty():
		_ball_in -= dt
		if _ball_in > 0 or _schutz > 0: return
		_ball_in = _rng.randf_range(4.5, 7.0) / (1.0 + 0.06 * welt); var k := Node3D.new(); add_child(k); Formen.instanz(k, _netze.kugel, _netze.boden_mat).scale = Vector3.ONE * 1.1; var fk: CPUParticles3D = jaeger.feuer.duplicate(); fk.position = Vector3.ZERO; fk.emitting = true; fk.local_coords = false; fk.direction = Vector3(0, 0.2, 1); fk.initial_velocity_min = 1.0; fk.initial_velocity_max = 5.0; k.add_child(fk)
		_ball = {knoten = k, t = 0.0, x = _x + _vx * 0.25, h = _h, von = Vector2(_jx, _jh + 4.0), traf = false}; jaeger.speien = 0.9; _spiele("schrei", 1.35); hud.melde("Ausweichen!", Hud.GLUT); return
	_ball.t += dt / 1.45; var t: float = _ball.t; var ds := lerpf(-maxf(vorsprung, 12.0) + 9.0, 0.0, t) if t < 1.0 else (t - 1.0) * 70.0; var p: Vector2 = (_ball.von as Vector2).lerp(Vector2(_ball.x, _ball.h), minf(t, 1.0)); _ball.knoten.position = _ort(_s + ds, p.x, p.y)
	if t >= 0.97 and not _ball.traf:
		_ball.traf = true
		if Vector2(_x - _ball.x, _h - _ball.h).length() < 2.9 and _schutz <= 0: _rempler("Feuerball!")
		else: vorsprung = minf(VORSPRUNG_MAX, vorsprung + 3.0); hud.melde("Ausgewichen!", Hud.GOLD)
	if t > 1.7: _ball_weg()
func _ball_weg() -> void:
	if not _ball.is_empty(): _ball.knoten.queue_free(); _ball = {}

func _erwischt() -> void:
	vorsprung = 0.0; zustand = ENDE; schub_zeit = 0; wind = 0.0; vorspann = 0.0; naechster = {}; var weit := int(strecke); neuer_rekord = weit > laden.jagd_rekord; laden.jagd_rekord = maxi(laden.jagd_rekord, weit)
	var f := laden.wirkung("wert"); ergebnis = {strecke = int(weit / METER_JE_MUENZE * f), ringe = int(ringe_ok * 3 * f)}; ergebnis.gesamt = ergebnis.strecke + ergebnis.ringe; laden.geld += ergebnis.gesamt; laden.speichere()
	hud.leuchte({lawine = Color.WHITE, lava = Color(1.0, 0.35, 0.05), drache = Color(1.0, 0.5, 0.1)}[jaeger.art]); jaeger.visible = false; _ball_weg(); rueckspiegel.render_target_update_mode = SubViewport.UPDATE_DISABLED; _klang.grollen.stop(); canyon.halte_ab = INF
	flieger.oeffne_schirm(true); hud.neu(); _spiele("ende"); _spiele("stoss", 0.6)
	if mobil(): Input.vibrate_handheld(250)

func _setze_jaeger(dt: float) -> void:
	if not jaeger.visible: return
	var js := _s - vorsprung; jaeger.bewege(dt); jaeger.rotation.y = -atan(Fluss.steigung(js))
	if jaeger.art == "drache":
		_jx = lerpf(_jx, _x, 1.0 - exp(-dt * 1.6)); _jh = lerpf(_jh, _h + 1.5, 1.0 - exp(-dt * 1.6)); jaeger.position = _ort(js, _jx, maxf(_jh, canyon.boden(js, _jx) + 5.0)) + jaeger.basis.z * 6.0; jaeger.rotation.x = -atan(Fluss.gefaelle) * 0.6
	else:   # die Welle türmt sich immer über den Piloten
		_jh = lerpf(_jh, _h, 1.0 - exp(-dt * 2.0)); jaeger.walze.scale.y = maxf(1.0, (_jh + 10.0 + Fluss.glatt(js) - Fluss.pegel(js)) / 23.0); jaeger.position = Vector3(Fluss.mitte(js), Fluss.pegel(js) - 1.0, -js) + jaeger.basis.z * 17.0; jaeger.rotation.x = 0.0
	var nah := clampf(1.0 - vorsprung / 45.0, 0.0, 1.0); _klang.grollen.volume_db = lerpf(-16.0, 1.0, nah) if zustand == FLUG else -20.0; _klang.grollen.pitch_scale = 0.9 + 0.25 * nah
	if zustand == FLUG: _wackeln = maxf(_wackeln, nah * 0.55)
	_rueckkamera.position = flieger.position + Vector3(0, 2.2, 0); _rueckkamera.rotation = Vector3(atan(Fluss.gefaelle) * 0.6, _kam_gier + PI, 0)

## Zu Beginn jeder Etappe: Blick zurück auf den Verfolger, dann schwenkt die Kamera nach vorn
func _vorspann_kamera() -> void:
	var t := 1.0 - vorspann / 2.4; var w := smoothstep(0.70, 1.0, t) * PI; var vor := Vector3(-sin(_kam_gier), 0, -cos(_kam_gier)); var o := vor.rotated(Vector3.UP, w + 0.25 * (1.0 - t)); var f := flieger.position
	kamera.position = f + o * lerpf(7.5, 6.0, t) + Vector3(0, lerpf(0.6, 2.6, t), 0); kamera.look_at(f - o * 8.0 + Vector3(0, lerpf(3.4, 1.0, t), 0)); kamera.fov = lerpf(66.0, 74.0, t)

# ---------------------------------------------------------------- Wiederholung
func starte_film() -> void:
	if not film.da(): return
	zustand = FILM; hud.neu()
	if fenster: _fenster_aus()   # läuft im Großformat einfach weiter
	else: _film_laedt = true
	if _film_laedt: hud.blende = 1.0; hud.blende_aus = false

## Kleines Fenster auf dem Ergebnisbild: eigenes Bild derselben Welt, die große Ansicht ruht so lange
func _oeffne_fenster() -> void:
	fenster = true; _film_laedt = true; film.ende(); var q: Rect2 = hud.film_fenster(); var k: float = float(get_window().size.y) / hud._feld.size.y * (STUFEN[_stufe].skala if mobil() else 1.0)
	fensterbild.size = Vector2i((q.size * k).clamp(Vector2(160, 90), Vector2(960, 540))); fensterbild.render_target_update_mode = SubViewport.UPDATE_ALWAYS; get_viewport().disable_3d = true
	spiegelbild.render_target_update_mode = SubViewport.UPDATE_DISABLED; _mat_wasser.set_shader_parameter("spiegel_an", 0.0)
func _fenster_aus() -> void: fenster = false; fensterbild.render_target_update_mode = SubViewport.UPDATE_DISABLED; get_viewport().disable_3d = false; _setze_stufe()
func _schliesse_fenster() -> void:
	ende_zeit = 0.0
	if fenster: _fenster_aus(); beende_film()

func _zeige_film(dt: float) -> void:
	if _film_laedt:
		if not film.laeuft:
			_raeume(); film.start(); film_tempo = 1.0; flieger.oeffne_schirm(false); _s = film.bilder[0][Film.S]; canyon.eile = true; canyon.halte_ab = _s - 90.0; _ein = Vector2.ZERO
			if modus == JAGD: jaeger.visible = true; vorsprung = film.bilder[0][Film.VORSPRUNG]; _jx = film.bilder[0][Film.X]; _jh = film.bilder[0][Film.H]
		canyon.aktualisiere(_s)
		if not canyon.bereit(_s, 4): return
		_film_laedt = false; canyon.eile = false; hud.blende_aus = true
	canyon.halte_ab = _s - 90.0
	if not film.spiele(dt):
		if fenster: film.ende(); _film_laedt = true   # von vorn
		else: beende_film()
		return
	canyon.aktualisiere(_s); _bewege_knall(dt * film_tempo)
	if modus == JAGD: _setze_jaeger(dt * film_tempo)
	_spiegle(); _wetter_blitz(dt)
	if fenster: _fensterkamera.global_transform = kamera.global_transform; _fensterkamera.fov = kamera.fov * 0.86

func beende_film() -> void:
	film.ende(); _film_laedt = false; ende_zeit = 0.0; hud.hell(); zustand = ENDE; canyon.eile = false; canyon.halte_ab = INF; jaeger.visible = false; _raeume(); hud.blende_aus = true; schub_zeit = 0; _vx = 0.0; _vh = 0.0; _schutz = 0.0; flieger.oeffne_schirm(true); hud._seit = 5.0; hud.leuchte(Color(0.12, 0.06, 0.045)); _setze(0.016); _kamera(1.0)

# ---------------------------------------------------------------- Bild
func _kamera(dt: float) -> void:
	var sofort := dt >= 1.0; _wackeln = maxf(0.0, _wackeln - dt * 2.4)
	var g := func(k: float) -> float: return 1.0 if sofort else 1.0 - exp(-dt * k)
	_kam_gier = lerpf(_kam_gier, -atan((Fluss.mitte(_s + 34.0) - Fluss.mitte(_s)) / 34.0), g.call(4.0))
	_kam_nick = lerpf(_kam_nick, clampf(_vh / maxf(tempo, 20.0) * 0.55, -0.32, 0.2) if not (zustand in [ENDE, WERKSTATT, SHOP]) else -0.10, g.call(3.5))
	_kam_roll = lerpf(_kam_roll, -_ein.x * 0.30, g.call(4.5))
	var fern := 5.4 if not (zustand in [ENDE, WERKSTATT, SHOP]) else 11.0; var hoch := 3.0
	var off := Vector3(sin(_kam_gier) * fern, hoch, cos(_kam_gier) * fern) + Vector3(-_vx * 0.045, -_vh * 0.055, 0)
	_kam = _kam.lerp(off, g.call(7.0)); var auge := flieger.position + _kam
	var cs := -auge.z; var ch := auge.y - Fluss.glatt(cs); var m := Fluss.mitte(cs)
	auge.x = clampf(auge.x, m - _grenze(cs, ch, -1.0) + 0.9, m + _grenze(cs, ch, 1.0) - 0.9)
	auge.y = maxf(auge.y, Fluss.glatt(cs) + canyon.boden(cs, auge.x - m) + 1.0)
	if canyon.karte.art == "hoehle": auge.y = minf(auge.y, Fluss.glatt(cs) + canyon.decke(cs) - 2.2)
	auge += Vector3(sin(Fluss.zeit * 47.0), sin(Fluss.zeit * 39.0 + 1.0), 0) * _wackeln * _wackeln * 0.30
	_fov = lerpf(_fov, 74.0 + clampf((tempo - 40.0) * 0.45, -3.0, 18.0), g.call(3.0))
	var hin := atan2(auge.x - flieger.position.x, auge.z - flieger.position.z); var quer := wrapf(hin - _kam_gier, -PI, PI)
	kamera.position = auge; kamera.rotation = Vector3(-0.27 + (0.26 - Fluss.gefaelle) * 0.55 + _kam_nick, _kam_gier + quer - clampf(quer, -0.13, 0.13), _kam_roll); kamera.fov = _fov
	if vorspann > 0 and zustand == FLUG: _vorspann_kamera()
	_spiegle()
func _spiegle() -> void:
	var auge := kamera.position; var ebene := Fluss.pegel(_s + 45.0); RenderingServer.global_shader_parameter_set("wasser_y", ebene)
	var p := auge; p.y = 2.0 * ebene - p.y; var kb := kamera.basis; var sp := Vector3(1, -1, 1)
	spiegelkamera.position = p; spiegelkamera.basis = Basis(kb.x * sp, -kb.y * sp, kb.z * sp); spiegelkamera.fov = kamera.fov

var _schatten_an := true
var _licht_takt := 0.0; var _licht_stand := -1.0
func _licht() -> void:
	umwelt.tonemap_exposure = 1.12
	if zustand != START and modus != PARKOUR and _karte != "canyon":
		if _licht_stand == 2000.0 + welt: return
		_licht_stand = 2000.0 + welt; var lw: Dictionary = Karten.LICHT[_karte]; _wende_licht(lw, lw, 0.0); return
	if modus == PARKOUR and zustand != START:
		if _licht_stand == 1000.0 + kurs.nr: return
		_licht_stand = 1000.0 + kurs.nr; var l = kurs.level.licht; var z: Dictionary = ZEITEN[l] if l is int else Karten.LICHT[l]; _wende_licht(z, z, 0.0); return
	var q := float(welt / 10) if zustand != START else 0.9
	var i := int(q); var t := smoothstep(0.80, 1.06, q - i)
	if is_equal_approx(i + t, _licht_stand): return   # nur rechnen, wenn sich das Licht wirklich ändert
	_licht_stand = i + t
	_wende_licht(ZEITEN[i % ZEITEN.size()], ZEITEN[(i + 1) % ZEITEN.size()], t)

func _wende_licht(a: Dictionary, b: Dictionary, t: float) -> void:
	himmel.set_shader_parameter("berge", a.get("berge", 1.0)); himmel.set_shader_parameter("sterne", a.get("sterne", 0.0)); canyon.mat_haus.set_shader_parameter("himmel", a.unten)
	_schatten_an = a.get("schatten", true); sonne.shadow_enabled = _schatten_an and STUFEN[_stufe].schatten > 0
	var m := func(k: String): return lerp(a[k], b[k], t)
	var az := deg_to_rad(m.call("az")); var el := deg_to_rad(m.call("el"))
	var r := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
	var sf: Color = m.call("sonne"); var un: Color = m.call("unten")
	sonne.basis = Basis.looking_at(-r, Vector3.UP); sonne.light_color = sf; sonne.light_energy = m.call("kraft")
	RenderingServer.global_shader_parameter_set("sonne_richtung", r); RenderingServer.global_shader_parameter_set("sonne_farbe", sf)
	for k in ["oben", "unten", "schein", "berg", "staub"]: himmel.set_shader_parameter(k, m.call(k))
	himmel.set_shader_parameter("sonne", r); _mat_wasser.set_shader_parameter("himmel", un)
	var hell: float = clampf(un.get_luminance() * 1.5, 0.22, 1.0); _dunst.albedo_color = Color(0.95 * hell, 0.95 * hell, 0.93 * hell, 0.30); _spurfarbe = Color(0.85 * hell + 0.1, 0.10 * hell, 0.03 * hell, 0.55)
	for u in [umwelt, umwelt_spiegel]:
		u.ambient_light_color = m.call("umg"); u.ambient_light_energy = m.call("umk"); u.fog_light_color = m.call("nebel"); u.fog_density = m.call("dichte") * 0.62

## Grafikstufen von schön (0) bis sparsam (4)
const STUFEN := [
	{skala = 0.85, msaa = true, glanz = true, spiegel = 0.30, schatten = 2048, leicht = false, weit = 7},
	{skala = 0.70, msaa = false, glanz = true, spiegel = 0.20, schatten = 1024, leicht = true, weit = 7},
	{skala = 0.60, msaa = false, glanz = false, spiegel = 0.14, schatten = 1024, leicht = true, weit = 6},
	{skala = 0.52, msaa = false, glanz = false, spiegel = 0.0, schatten = 1024, leicht = true, weit = 6},
	{skala = 0.42, msaa = false, glanz = false, spiegel = 0.0, schatten = 0, leicht = true, weit = 5},
]
## Wendet die Wahl aus den Einstellungen an: 0 automatisch, 1 flüssig, 2 schön
func _grafik() -> void:
	_stufe = [laden.auto_stufe if laden.auto_stufe >= 0 else (1 if mobil() else 0), 3, 0][laden.grafik]
	_setze_stufe(); _bildzeit = -2.5; _bilder = 0

func _setze_stufe() -> void:
	var g: Dictionary = STUFEN[_stufe]
	get_viewport().scaling_3d_scale = g.skala if mobil() else minf(1.0, g.skala + 0.15)
	get_viewport().msaa_3d = Viewport.MSAA_2X if g.msaa else Viewport.MSAA_DISABLED
	umwelt.glow_enabled = g.glanz; sonne.shadow_enabled = g.schatten > 0 and _schatten_an; canyon.VORAUS = g.weit
	if g.schatten > 0:
		RenderingServer.directional_shadow_atlas_set_size(g.schatten, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if _stufe == 0 else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	sonne.directional_shadow_max_distance = 130.0 if _stufe == 0 else 90.0
	spiegelbild.render_target_update_mode = SubViewport.UPDATE_ALWAYS if g.spiegel > 0 else SubViewport.UPDATE_DISABLED
	_mat_wasser.set_shader_parameter("spiegel_an", 1.0 if g.spiegel > 0 else 0.0)
	for m in [_mat_wasser, canyon.mat_fels, canyon.mat_stein]: m.set_shader_parameter("leicht", g.leicht)
	_groesse()

## Automatik: geht herunter, wenn das Gerät keine flüssigen 50 Bilder schafft, und merkt sich die Stufe.
func _leistung(dt: float) -> void:
	if laden.grafik != 0 or not (zustand in [START, FLUG]) or hud.blende > 0 or ueber > 0: return   # möglichst schon auf dem Startbild einpendeln
	_bildzeit += dt; _bilder += 1
	if _bildzeit < 0.0: _bilder = 0
	if _bildzeit < 1.6: return
	var fps := _bilder / _bildzeit; _bildzeit = -0.6; _bilder = 0
	if fps < 50.0 and _stufe < STUFEN.size() - 1:
		_stufe = mini(_stufe + (2 if fps < 30.0 else 1), STUFEN.size() - 1); _setze_stufe(); laden.auto_stufe = _stufe; laden.speichere()

## Zeigt beim Start jedes Hindernis kurz hinter einer Blende, damit die Shader nicht erst im Flug übersetzt werden.
func _warmlauf() -> void:
	hud.blende = 1.0
	var arten := ["ring", "bodenring", "muenze", "stein", "kasten", "kondor", "ballon", "seil", "thermik", "nadel", "bruecke", "tor"]
	for i in arten.size(): _ding(arten[i], _s + 45.0 + i * 3.0, (i % 5 - 2) * 4.0, 28.0 + (i % 3) * 5.0, 5.5 if arten[i] == "tor" else 2.0)
	for i in NEU.size(): _ding2({art = NEU[i], s = _s + 60.0 + i * 3.0, x = (i % 5 - 2) * 4.0, h = 28.0, r = 3.0, weg = false, takt = 0.0, arme = 2, hoch = false, lang = 20.0, kraft = 5.0, tempo = 1.0})
	var probe := Node3D.new(); add_child(probe); probe.position = flieger.position + Vector3(0, 0, -30); var n := 0
	for k in canyon.netz_deko: Formen.instanz(probe, canyon.netz_deko[k], canyon.mat_haus if k == "haus" else canyon.mat_deko[k], Vector3(n - 6, 2, 0)); n += 1
	for m in [canyon.mat_lava, canyon.mat_wolke]: Formen.instanz(probe, _netze.balken, m, Vector3(n - 6, 2, 0)); n += 1
	_tunnel.visible = true; _tunnel.position = flieger.position + Vector3(0, 0, -40); jaeger.visible = true; jaeger.position = flieger.position + Vector3(0, 0, -60); flieger._schirm.visible = true; film.leere()
	for i in 2: await get_tree().process_frame
	jaeger.setze_art("drache"); jaeger.speien = 0.3; jaeger.bewege(0.02)
	for i in 2: await get_tree().process_frame
	probe.queue_free(); film.leere(); jaeger.setze_art("lawine"); jaeger.speien = 0.0
	if zustand == START: _tunnel.visible = false; jaeger.visible = false; flieger._schirm.visible = false
	if zustand == START:
		for d in _dinge: d.knoten.queue_free()
		_dinge.clear()
	hud.blende_aus = true
