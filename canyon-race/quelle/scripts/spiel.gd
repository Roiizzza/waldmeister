extends Node3D
## Canyon Race: Rennablauf, Fahrphysik der vier Etappen, Wechsel, Gegner und Kamera.

enum { START, RENNEN, PAUSE, ENDE }
const A := Kurs.AUTO
const R := Kurs.RAD
const F := Kurs.FLUG
const K := Kurs.KANU

# --- Hier lässt sich das Fahrgefühl einstellen: je Etappe Buggy, Rad, Wingsuit, Kajak ---
const TEMPO := [46.0, 19.5, 48.0, 19.0]         ## m/s
const NITRO := [17.0, 7.0, 24.0, 9.0]           ## zusätzliche m/s mit Schub
const SEITE := [15.0, 5.6, 24.0, 12.5]          ## m/s zur Seite bei vollem Einschlag
const ANTWORT := [3.8, 7.5, 4.7, 7.5]           ## wie schnell das Fahrzeug der Lenkung folgt
const FLIEHKRAFT := [0.30, 0.22, 0.22, 0.30]
const NITRO_DAUER := 2.4
const UNFALL_ZEIT := 1.7                        ## Sekunden bis zum Weiterfahren
const SPRUNG := [0.0, 6.4, 0.0, 7.6]
const AKTION := ["DRIFT", "SPRUNG", "ROLLE", "SPRUNG"]
const NAMEN := ["BUGGY", "MOUNTAINBIKE", "WINGSUIT", "WILDWASSER"]
## Tempo des stärksten Gegners je Rennen, 1 = fehlerfreie Fahrt ohne Schub
const LIGA := [1.01, 1.035, 1.058, 1.08, 1.10]
const GEGNERFARBEN := [Color(1.0, 0.30, 0.03), Color(0.95, 0.06, 0.32), Color(0.98, 0.78, 0.05), Color(0.10, 0.55, 0.95), Color(0.93, 0.93, 0.90)]
## Tageszeit je Etappe: Das Rennen dauert vom Morgen bis zum Abend
const LICHT := [[0, 0, 1, 1], [0, 0, 1, 3], [1, 2, 2, 1], [1, 3, 3, 4], [3, 4, 4, 4]]
const ZEITEN := [
	{name="Morgen am Rim", az=48.0, el=38.0, sonne=Color(1.0, 0.93, 0.80), kraft=1.75, oben=Color(0.17, 0.42, 0.78), unten=Color(0.70, 0.82, 0.90), schein=Color(1.0, 0.92, 0.72), berg=Color(0.55, 0.33, 0.27), umg=Color(0.62, 0.70, 0.86), umk=0.62, nebel=Color(0.72, 0.76, 0.80), dichte=0.0022, staub=0.0},
	{name="Goldene Stunde", az=16.0, el=16.0, sonne=Color(1.0, 0.77, 0.50), kraft=2.1, oben=Color(0.33, 0.44, 0.60), unten=Color(0.97, 0.74, 0.52), schein=Color(1.0, 0.70, 0.36), berg=Color(0.50, 0.25, 0.18), umg=Color(0.80, 0.66, 0.60), umk=0.66, nebel=Color(0.93, 0.68, 0.48), dichte=0.0031, staub=0.15},
	{name="Staubsturm", az=-8.0, el=17.0, sonne=Color(1.0, 0.70, 0.38), kraft=1.5, oben=Color(0.80, 0.56, 0.34), unten=Color(0.96, 0.66, 0.36), schein=Color(1.0, 0.74, 0.36), berg=Color(0.72, 0.42, 0.24), umg=Color(0.92, 0.68, 0.48), umk=0.72, nebel=Color(0.93, 0.61, 0.33), dichte=0.0125, staub=0.9},
	{name="Abendrot", az=26.0, el=15.0, sonne=Color(1.0, 0.62, 0.38), kraft=1.9, oben=Color(0.20, 0.22, 0.46), unten=Color(0.98, 0.58, 0.38), schein=Color(1.0, 0.52, 0.24), berg=Color(0.34, 0.17, 0.20), umg=Color(0.72, 0.62, 0.76), umk=0.70, nebel=Color(0.80, 0.50, 0.40), dichte=0.0034, staub=0.05},
	{name="Mondnacht", az=-14.0, el=24.0, sonne=Color(0.62, 0.76, 1.0), kraft=1.25, oben=Color(0.015, 0.03, 0.09), unten=Color(0.10, 0.17, 0.30), schein=Color(0.55, 0.68, 0.95), berg=Color(0.03, 0.04, 0.08), umg=Color(0.32, 0.42, 0.72), umk=0.55, nebel=Color(0.09, 0.14, 0.25), dichte=0.0045, staub=0.0},
]

var zustand := START
var rennen := 0; var uebung := -1            ## uebung >= 0: nur diese Etappe, ohne Gegner
var zeit := 0.0; var teile := [0.0, 0.0, 0.0, 0.0]; var countdown := 0.0
var platz := 6; var endplatz := 6; var ladung := 0.3; var nitro := 0.0; var tempo := 0.0; var unfaelle := 0; var neue_bestzeit := false; var freigeschaltet := false
var stand := Stand.new(); var lenkung := Lenkung.new(); var knueppel := Vector2.ZERO; var autopilot := false
var etappe := 0; var wechsel := {}           ## laufender Wechsel: {art, t, tipp, guete, ...}
var aktion_an := false                       ## Aktionsknopf gehalten (Drift)
var gegner := []; var plan := Plan.new()

var _s := 0.0; var _x := 0.0; var _y := 0.0; var _vx := 0.0; var _vy := 0.0; var _h := 0.0; var _vh := 0.0; var _luft := false; var _vg := 0.0
var _ein := Vector2.ZERO; var _schutz := 0.0; var _unfall := 0.0; var _sturz := false; var _wackeln := 0.0; var _rolle := 0.0; var _rolle_r := 1.0; var _pause := 0.0; var _drift := 0.0; var _dreh := 0.0; var _neig := Vector2.ZERO; var _kante := 0.0
var _stelle_s := -999.0; var _stelle_n := 0
var _finger := -1; var _knopf_finger := -1; var _wisch_finger := -1; var _wisch := Vector2.ZERO
var _naechstes := 0; var _nah := []; var _bauten := []
var _kam_gier := 0.0; var _kam_nick := 0.0; var _kam_roll := 0.0; var _kam_x := 0.0; var _kam_y := 0.0; var _fov := 74.0; var _kam_p := [7.5, 3.2, -0.15]; var _kam_schwenk := 0.0
var _rng := RandomNumberGenerator.new(); var _bildzeit := 0.0; var _bilder := 0; var _stufe := 0; var _spurfarbe := Color(0.9, 0.1, 0.03, 0.5)

var welt: Welt; var hud: Hud; var buggy: Buggy; var rad: Rad; var flieger: Flieger; var kajak: Kajak; var laeufer: MeshInstance3D; var kielwasser: MeshInstance3D
var leeres_rad: Node3D; var geparkt: Node3D
var kamera: Camera3D; var spiegelbild: SubViewport; var spiegelkamera: Camera3D
var sonne: DirectionalLight3D; var umwelt: Environment; var umwelt_spiegel: Environment; var himmel: ShaderMaterial
var _mat_wasser: ShaderMaterial; var _mat_objekt: ShaderMaterial; var _mat_schaum: ShaderMaterial; var _mat_flussfels: ShaderMaterial; var _dunst: StandardMaterial3D; var _netze := {}; var _klang := {}

static func mobil() -> bool: return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")

func _shader(name_: String, tex := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % name_)
	for k in tex: m.set_shader_parameter(k, load("res://assets/%s.png" % tex[k]))
	return m

func _ready() -> void:
	_rng.randomize(); stand.lade(); lenkung.an = stand.neigen; lenkung.stufe = stand.empfindlich; rennen = stand.frei - 1
	if OS.has_feature("mobile"): Engine.max_fps = 60
	_dunst = StandardMaterial3D.new(); _baue_licht()
	var mf := _shader("fels", {fels="fels", sand="sand", schichten="schichten"}); mf.set_shader_parameter("skala", 0.055)
	var st: ShaderMaterial = mf.duplicate(); st.set_shader_parameter("skala", 0.23); st.set_shader_parameter("sandig", 0.25); st.set_shader_parameter("helligkeit", 1.45)
	_mat_flussfels = st.duplicate(); _mat_flussfels.set_shader_parameter("nass_radius", 1.0)
	_mat_wasser = _shader("wasser", {karte="wasser", sand="sand"}); _mat_wasser.set_shader_parameter("spiegel", spiegelbild.get_texture())
	_mat_objekt = _shader("objekt", {fels="fels"}); _mat_schaum = _shader("schaum", {karte="wasser"})
	welt = Welt.new(); welt.mat_fels = mf; welt.mat_stein = st; welt.mat_wasser = _mat_wasser; welt.mat_blatt = _shader("blatt")
	for i in 5: welt.bloecke.append(Formen.felsblock(31 + i * 7, 10, 7))
	welt.busch = Formen.busch(); welt.kaktus = welt.kaktus_netz(); welt.mat_kaktus = _o(Color(0.20, 0.34, 0.14), 0.12, 0.8)
	_baue_netze(); _baue_hindernisnetze(); add_child(welt)
	buggy = Buggy.new(); add_child(buggy); buggy.baue(_mat_objekt, _dunst)
	rad = Rad.new(); add_child(rad); rad.baue(_mat_objekt, _dunst)
	flieger = Flieger.new(); add_child(flieger); flieger.baue(_mat_objekt, self)
	kajak = Kajak.new(); add_child(kajak); kajak.baue(_mat_objekt, _shader("flagge", {karte="wasser"}))
	laeufer = Formen.instanz(self, rad.laeufer(), rad.vertexmat(0.5, 0.05)); laeufer.visible = false
	kielwasser = _schaum(1, Vector2(3.6, 9.5)); add_child(kielwasser)
	_baue_gegner(); _baue_klang()
	hud = Hud.new(); hud.spiel = self; add_child(hud)
	hud.start_gewuenscht.connect(func(): starte(-1)); hud.uebung_gewuenscht.connect(func(e): starte(e)); hud.pause_gewuenscht.connect(pause)
	hud.menue_gewuenscht.connect(func(): zustand = START; _zurueck(0); hud.neu())
	hud.rennen_gewuenscht.connect(func(d): rennen = clampi(rennen + d, 0, 4); _zurueck(0); _spiele("fund"))
	hud.einstellung_gewuenscht.connect(_stelle_ein)
	hud.ton_gewuenscht.connect(func(): stand.ton = not stand.ton; _ton(); stand.speichere())
	_grafik(); _zurueck(0); _ton(); _warmlauf()

## Lage auf dem Streckenbalken: nach Fahrzeit gewichtet, nicht nach Metern
const GRENZE_ANTEIL := [0.0, 0.22, 0.46, 0.73, 1.0]
func anteil(s: float) -> float:
	var e := Kurs.etappe(clampf(s, 0.0, Kurs.ZIEL - 1.0)); return lerpf(GRENZE_ANTEIL[e], GRENZE_ANTEIL[e + 1], clampf(inverse_lerp(Kurs.GRENZEN[e], Kurs.GRENZEN[e + 1], s), 0.0, 1.0))

const STARTPUNKTE := [24.0, Kurs.AUTO_ENDE - 6.0, Kurs.RAD_ENDE + 40.0, Kurs.STEG]
func _zurueck(e: int) -> void:
	for d in _nah: d.knoten.queue_free()
	for b in _bauten: b.queue_free()
	_nah.clear(); _bauten.clear(); welt.leere(); plan.baue(rennen, welt); wechsel = {}; etappe = e; _naechstes = 0
	_s = STARTPUNKTE[e] if zustand != START else Kurs.RAD_ENDE + 420.0; if zustand == START: etappe = F
	var b := plan.bahn_bei(_s); _x = 0.0 if etappe != F else b.x; _vx = 0; _vy = 0; _vh = 0; _luft = false; _unfall = 0; _sturz = false; _schutz = 0; nitro = 0; _rolle = 0; _drift = 0; _dreh = 0; _neig = Vector2.ZERO; tempo = 0.0 if etappe != F else 42.0
	_h = b.y if etappe == F else 0.0; _y = _boden(_s, _x) if etappe != F else Kurs.glatt(_s) + _h; _vg = 0; _kante = Kurs.kante(_s)
	while _naechstes < plan.dinge.size() and plan.dinge[_naechstes].s < _s: _naechstes += 1
	_ein = Vector2.ZERO; _loslassen(); _baue_bauten(); flieger.oeffne_schirm(false); buggy.fahrer.visible = true; laeufer.visible = false; _stelle_s = -999.0; _stelle_n = 0; _kam_schwenk = 0; _licht_stand = -1.0
	welt.aktualisiere(_s, true); _setze(0.016); _kamera(1.0); _licht()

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
	welt.dunst = QuadMesh.new(); welt.mat_dunst = _dunst
	# Ring, Verbandskasten
	var q := []
	for i in 48: q.append(Vector3(cos(TAU * i / 48), sin(TAU * i / 48), 0) * 3.4)
	_netze.ring = Formen.ring(q, 0.20, 10, true); _netze.ring_mat = _o(Color(1.0, 0.72, 0.12), 0.0, 0.3); _netze.ring_mat.set_shader_parameter("leuchten", 0.8)
	_netze.boden_mat = _o(Color(1.0, 0.33, 0.04), 0.0, 0.3); _netze.boden_mat.set_shader_parameter("leuchten", 1.1); _netze.warn_mat = _o(Color(0.95, 0.93, 0.85), 0.0, 0.5); _netze.warn_mat.set_shader_parameter("leuchten", 0.6)
	_netze.weiss = _o(Color(0.95, 0.94, 0.9), 0.05, 0.4); _netze.rot = _o(Color(0.92, 0.12, 0.04), 0.05, 0.4)
	for k in ["weiss", "rot"]: _netze[k].set_shader_parameter("leuchten", 0.3)
	_netze.kasten = Formen.kasten(Vector3(1.3, 1.0, 0.5), 0.12); _netze.quer = Formen.kasten(Vector3(0.7, 0.22, 0.56), 0.03); _netze.hoch = Formen.kasten(Vector3(0.22, 0.7, 0.56), 0.03)
	# Kondor
	var v := PackedVector3Array(); var ix := PackedInt32Array(); var n := PackedVector3Array()
	for i in 7:
		var x := i / 6.0 * 1.7; var t := lerpf(0.42, 0.16, i / 6.0)
		v.append_array([Vector3(x, 0.05 * x, -t * 0.7 - 0.05 + 0.1 * x * x), Vector3(x, 0.05 * x, t * 0.6 + 0.10 * (i % 2) + 0.1 * x * x)]); n.append_array([Vector3.UP, Vector3.UP])
		if i < 6: ix.append_array([i * 2, i * 2 + 2, i * 2 + 1, i * 2 + 1, i * 2 + 2, i * 2 + 3, i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2])
	_netze.fluegel = Formen.netz(v, n, ix); _netze.vogel = Formen.ring([Vector3(0, 0, -0.75), Vector3(0, 0.02, -0.55), Vector3(0, 0, -0.35), Vector3(0, 0, 0.2), Vector3(0, 0, 0.75)], [0.05, 0.09, 0.17, 0.18, 0.05], 10)
	_netze.feder = _o(Color(0.06, 0.055, 0.05), 0.1, 0.8)
	_netze.wimpel = Formen.ring([Vector3(0, 0.75, 0), Vector3(0, -0.75, 0)], [0.5, 0.02], 3); _netze.wimpel_mat = _o(Color(1.0, 0.25, 0.04), 0.0, 0.6); _netze.wimpel_mat.set_shader_parameter("leuchten", 0.7)
	_netze.leine = Formen.ring([Vector3.ZERO, Vector3(0, 1, 0)], 0.03, 5); _netze.kopf = Formen.kasten(Vector3(0.12, 0.11, 0.2), 0.04)
	_netze.tore = []
	for i in 3: _netze.tore.append(welt.tor_netz(Plan.TOR_RADIUS[i], i * 31.7))
	_netze.bruecken = []; _netze.nadeln = []; _netze.bretter = []; var hl := []
	for i in 3: _netze.bruecken.append(welt.bruecke_netz(i * 17.3))
	for i in 4: _netze.nadeln.append(welt.nadel_netz(i * 23.1))
	var bm := BoxMesh.new(); bm.size = Vector3(0.34, 0.06, 1.5)
	for i in 173: var bx := (i - 86) * 0.6; _netze.bretter.append(Transform3D(Basis(), Vector3(bx, 5.0 * pow(bx / Welt.BOGEN, 2.0), 0)))
	for i in 41: var bx := (i - 20) * 2.6; hl.append(Vector3(bx, 5.0 * pow(bx / Welt.BOGEN, 2.0), 0))
	_netze.handlauf = Formen.ring(hl, 0.05, 5)
	_netze.brett = bm; _netze.holz = _o(Color(0.40, 0.25, 0.14), 0.4, 0.9)


func _schaum(art: int, gr: Vector2) -> MeshInstance3D:
	var x: ShaderMaterial = _mat_schaum.duplicate(); x.set_shader_parameter("art", art)
	var i := MeshInstance3D.new(); i.mesh = Formen.flaeche(gr.x, gr.y, 12, 16); i.material_override = x; i.layers = 2
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.extra_cull_margin = 2.0; return i

func _baue_hindernisnetze() -> void:
	_netze.fass = Formen.ring([Vector3(0, 0, 0), Vector3(0, 0.02, 0), Vector3(0, 0.30, 0), Vector3(0, 0.33, 0), Vector3(0, 0.60, 0), Vector3(0, 0.63, 0), Vector3(0, 0.92, 0), Vector3(0, 0.94, 0)], [0.28, 0.31, 0.30, 0.33, 0.30, 0.33, 0.31, 0.28], 18); _netze.fass_mat = _o(Color(0.80, 0.16, 0.04), 0.5, 0.45); _netze.fass_blau = _o(Color(0.06, 0.26, 0.45), 0.5, 0.45)
	var p := []; var r := []
	for i in 12: p.append(Vector3((i - 5.5) * 0.42, 0.05 * sin(i * 1.7), 0.06 * cos(i * 2.1))); r.append(0.29 + 0.04 * sin(i * 2.3) - (0.05 if i in [0, 11] else 0.0))
	_netze.stamm = Formen.ring(p, r, 12); _netze.ast = Formen.ring([Vector3.ZERO, Vector3(0.15, 0.4, 0.1), Vector3(0.4, 0.72, 0.1)], [0.09, 0.06, 0.03], 8); _netze.stamm_mat = _o(Color(0.40, 0.29, 0.20), 0.55, 0.95); _netze.stamm_mat.set_shader_parameter("relief", 1.3)
	_netze.flasche = Formen.ring([Vector3(0, -0.42, 0), Vector3(0, -0.36, 0), Vector3(0, 0.22, 0), Vector3(0, 0.36, 0), Vector3(0, 0.40, 0), Vector3(0, 0.52, 0)], [0.17, 0.22, 0.22, 0.12, 0.08, 0.08], 16); _netze.flasche_mat = _o(Color(0.05, 0.72, 0.95), 0.03, 0.15); _netze.flasche_mat.set_shader_parameter("leuchten", 0.9)
	var q := []
	for i in 28: q.append(Vector3(cos(TAU * i / 28), sin(TAU * i / 28), 0) * 0.78)
	_netze.reif = Formen.ring(q, 0.045, 8, true)
	var stange := CylinderMesh.new(); stange.top_radius = 0.045; stange.bottom_radius = 0.045; stange.height = 1.0; stange.radial_segments = 10; _netze.stange = stange
	_netze.gruen = _o(Color(0.05, 0.75, 0.25), 0.05, 0.35); _netze.gruen.set_shader_parameter("leuchten", 0.35); _netze.dunkel = _o(Color(0.07, 0.07, 0.075), 0.2, 0.6); _netze.stoff = _o(Color(0.92, 0.89, 0.80), 0.25, 0.9); _netze.orange = _o(Color(0.98, 0.28, 0.03), 0.1, 0.5); _netze.orange.set_shader_parameter("leuchten", 0.25)
	# Absprungrampe aus Brettern: 1 breit, 1 lang, 1 hoch, wird skaliert
	var v := PackedVector3Array([Vector3(-.5, 0, .5), Vector3(.5, 0, .5), Vector3(.5, 1, -.5), Vector3(-.5, 1, -.5), Vector3(-.5, 0, .5), Vector3(-.5, 1, -.5), Vector3(-.5, 0, -.5), Vector3(.5, 0, .5), Vector3(.5, 0, -.5), Vector3(.5, 1, -.5), Vector3(-.5, 0, -.5), Vector3(-.5, 1, -.5), Vector3(.5, 1, -.5), Vector3(.5, 0, -.5)])
	var n := PackedVector3Array()
	for q2 in [[4, Vector3(0, 0.7, 0.7)], [3, Vector3.LEFT], [3, Vector3.RIGHT], [4, Vector3.FORWARD]]:
		for i in q2[0]: n.append(q2[1])
	_netze.keil = Formen.netz(v, n, PackedInt32Array([0, 2, 1, 0, 3, 2, 4, 6, 5, 7, 9, 8, 10, 13, 12, 10, 12, 11]))

func _baue_klang() -> void:
	for n in ["platsch", "stoss", "fund", "leben", "tor", "schub", "ende"]:
		var a := AudioStreamPlayer.new(); a.stream = load("res://assets/%s.wav" % n); a.volume_db = -5; a.max_polyphony = 3; add_child(a); _klang[n] = a
	for n in ["wind", "fluss", "motor", "kies", "musik"]:
		var a := AudioStreamPlayer.new(); a.stream = load("res://assets/%s.ogg" % n); a.stream.loop = true; a.volume_db = -11 if n == "musik" else -60; add_child(a); a.play(); _klang[n] = a
func _ton() -> void: AudioServer.set_bus_mute(0, not stand.ton)
func _spiele(n: String, hoehe := 1.0) -> void: _klang[n].pitch_scale = hoehe; _klang[n].play()

# ---------------------------------------------------------------- Bauten: Start, Lager, Rampe, Steg, Ziel
func _bogen(s: float, text: String, breit: float, hoch: float, x := 0.0, y0 := NAN) -> void:
	var k := Node3D.new(); add_child(k); _bauten.append(k); k.position = Vector3(Kurs.weg(s) + x, y0 if not is_nan(y0) else _boden(s, x), -s); k.rotation.y = -atan(Kurs.steigung(s))
	for se in [-1.0, 1.0]: Formen.instanz(k, _netze.stange, _netze.dunkel, Vector3(se * breit * 0.5, hoch * 0.5 - 0.6, 0)).scale = Vector3(2.6, hoch + 1.2, 2.6)
	Formen.instanz(k, Formen.kasten(Vector3(breit + 0.5, 1.15, 0.14), 0.05), _netze.orange, Vector3(0, hoch, 0))
	var l := Label3D.new(); l.text = text; l.font = load("res://assets/schrift.ttf"); l.font_size = 110; l.pixel_size = 0.0088; l.position = Vector3(0, hoch, 0.09); l.modulate = Color(0.10, 0.05, 0.04); l.outline_size = 0; l.shaded = false; k.add_child(l)
	for i in int(breit / 0.55): var wi := Formen.instanz(k, _netze.wimpel, _netze.weiss if i % 2 else _netze.gruen, Vector3((i + 0.5) * 0.55 - breit * 0.5, hoch - 0.85, 0)); wi.scale = Vector3(0.42, 0.36, 0.42)

func _baue_bauten() -> void:
	_bogen(34.0, "START", 13.0, 5.6)
	# Lager an der Abbruchkante: hier ist für den Buggy Schluss
	var s := Kurs.AUTO_ENDE; _bogen(s - 46.0, "RADWECHSEL", 13.0, 5.4)
	var k := Node3D.new(); add_child(k); _bauten.append(k); k.position = Vector3(Kurs.weg(s - 8.0), 0, -(s - 8.0)); k.rotation.y = -atan(Kurs.steigung(s - 8.0))
	for i in 5: Formen.instanz(k, _netze.fass, _netze.fass_mat if i % 2 else _netze.weiss, Vector3(-3.2 - i * 0.95, welt.wueste(s - 6.0, -4.0) - 0.05, -2.6))   # Sperre: Autos dürfen nicht weiter
	Formen.instanz(k, Formen.kasten(Vector3(4.6, 0.32, 0.08), 0.02), _netze.orange, Vector3(-5.1, 1.05, -2.6))
	for z in [[7.0, 1.5, 0.3], [8.6, -3.0, -0.2], [-9.5, 6.0, 0.5]]:   # Zelte
		var ze := Node3D.new(); k.add_child(ze); ze.position = Vector3(z[0], welt.wueste(s - 8.0 - z[1], z[0]) - 0.1, z[1]); ze.rotation.y = z[2]
		var d := Formen.instanz(ze, Formen.ring([Vector3(0, 0, -1.6), Vector3(0, 0, 1.6)], 1.45, 3), _netze.stoff if z[0] > 0 else _netze.orange, Vector3(0, 0.72, 0)); d.rotation.z = -PI / 6.0
	for i in 4: _stelle_rad(k, Vector3(1.6 + i * 0.75, 0.05, 2.2 + i * 0.3), GEGNERFARBEN[i])
	# Rampe am Ende des Pfads
	s = Kurs.RAD_ENDE; var ra := Node3D.new(); add_child(ra); _bauten.append(ra); ra.position = Vector3(Kurs.weg(s - 4.0), Kurs.bahnhoehe(s - 4.0) - 0.05, -(s - 4.0)); ra.rotation.y = -atan(Kurs.steigung(s - 4.0))
	var ke := Formen.instanz(ra, _netze.keil, _netze.holz); ke.scale = Vector3(2.9, 1.7, 9.0); ke.position = Vector3(0, -0.9, 0)
	_bogen(s - 22.0, "ABSPRUNG", 4.4, 4.2)
	# Schwimmsteg mit Kajaks unter dem letzten Wasserfall
	s = Kurs.STEG; var st := Node3D.new(); add_child(st); _bauten.append(st); st.position = Vector3(Kurs.weg(s), Kurs.pegel(s) + 0.10, -s); st.rotation.y = -atan(Kurs.steigung(s))
	for i in 9: Formen.instanz(st, Formen.kasten(Vector3(5.4, 0.10, 0.62), 0.02), _netze.holz, Vector3(0, 0.28, -2.7 + i * 0.68))
	for x in [-2.2, 2.2]:
		for z in [-2.2, 0.0, 2.2]: Formen.instanz(st, _netze.fass, _netze.fass_blau, Vector3(x, 0.0, z - 0.46), Vector3(PI / 2, 0, 0))
	for i in 3: Formen.instanz(st, _netze.gegner_kajak, _mat_gegner, Vector3(2.0 - i * 0.0, 0.42 + i * 0.36, 0.2), Vector3(0, 0.08 * i, 0))
	var kr := Formen.instanz(st, _netze.reif, _netze.orange, Vector3(-0.4, 0.36, 0.9), Vector3(PI / 2, 0, 0)); kr.scale = Vector3(1.5, 1.5, 1.0)
	_bogen(s + 5.0, "KAJAK", 9.0, 5.0, 0.0, Kurs.pegel(s + 5.0))
	_bogen(Kurs.ZIEL, "ZIEL", 13.5, 5.8, 0.0, Kurs.pegel(Kurs.ZIEL))
	leeres_rad = Node3D.new(); add_child(leeres_rad); _bauten.append(leeres_rad); _stelle_rad(leeres_rad, Vector3.ZERO, Fahrzeug.HAUPT); leeres_rad.position = _ort(Kurs.AUTO_ENDE - 6.0, 0.6); leeres_rad.rotation.y = -atan(Kurs.steigung(Kurs.AUTO_ENDE - 6.0))
	geparkt = Node3D.new(); add_child(geparkt); _bauten.append(geparkt)
	var kj := Formen.instanz(geparkt, _netze.spieler_kajak, _mat_gegner); kj.position = Vector3(-1.4, 0.10, -4.6); geparkt.position = st.position; geparkt.rotation = st.rotation

func _stelle_rad(k: Node3D, p: Vector3, f: Color) -> void: Formen.instanz(k, Fahrzeug.faerbe(_netze.leer_rad, Fahrzeug.HAUPT, f), _mat_gegner, p)
func _ort(s: float, x: float) -> Vector3: return Vector3(Kurs.weg(s) + x, _boden(s, x), -s)

# ---------------------------------------------------------------- Gegner
var _mat_gegner: ShaderMaterial
func _baue_gegner() -> void:
	_mat_gegner = rad.vertexmat(0.35, 0.15); kajak._paddel.position = Vector3(0, 0.82, -0.32); for i in 12: kajak.animiere(0.03, 10.0, false)
	var ganz := [Fahrzeug.backe(buggy, [] + buggy._flammen), Fahrzeug.backe(rad), Fahrzeug.backe(flieger, [flieger._schirm] + flieger._flammen), Fahrzeug.backe(kajak, [] + kajak._flammen)]
	var weg := [rad.fahrer]; _netze.leer_rad = Fahrzeug.backe(rad, weg)
	_netze.spieler_kajak = Fahrzeug.backe(kajak, [kajak._koerper, kajak._paddel] + kajak._flammen + kajak._arme[0] + kajak._arme[1]); _netze.gegner_kajak = Fahrzeug.faerbe(_netze.spieler_kajak, Fahrzeug.HAUPT, GEGNERFARBEN[0])
	for i in 5:
		var k := Node3D.new(); add_child(k); var teil := []
		for g in ganz: var mi := Formen.instanz(k, Fahrzeug.faerbe(g, Fahrzeug.HAUPT, GEGNERFARBEN[i]), _mat_gegner); mi.visible = false; teil.append(mi)
		var w := _schaum(1, Vector2(3.0, 7.0)); k.add_child(w); w.position.z = 4.4
		gegner.append({knoten = k, teil = teil, welle = w, s = 0.0, x = 0.0, y = 0.0, sx = 0.0, tempo = 0.0, halt = 0.0, etappe = 0, vorn = true, stoss = 0.0, seite = (i - 2) * 0.5, fertig = 0.0, takt = i * 1.3, form = 1.0, luft = 0.0})

func _stelle_gegner_auf() -> void:
	for i in 5:
		var o = gegner[i]; o.s = _s + 9.0 + i * 8.0; o.x = -2.6 if i % 2 else 2.6; o.tempo = 0.0; o.halt = 0.0; o.etappe = 0; o.vorn = true; o.stoss = 0.0; o.fertig = 0.0; o.sx = 0.0; o.luft = 0.0
		o.form = LIGA[rennen] - (4 - i) * 0.018   # der vorderste ist der stärkste

func _bewege_gegner(dt: float) -> void:
	var vorn := 0
	for i in 5:
		var o = gegner[i]; var k: Node3D = o.knoten; var da: bool = zustand != START and uebung < 0
		if not da: k.visible = false; continue
		var e := Kurs.etappe(o.s); var ab: float = o.s - _s; var s0: float = o.s
		if countdown <= 0:
			if o.halt > 0: o.halt -= dt; o.tempo = 0.0
			else:
				var soll: float = TEMPO[e] * o.form * (1.0 + 0.05 * sin(zeit * 0.31 + o.takt))
				if ab > 150.0: soll *= 0.955      # leichtes Gummiband
				elif ab < -90.0: soll *= 1.05
				if e == A and o.s > Kurs.AUTO_ENDE - 80.0: soll = maxf(8.0, soll * (Kurs.AUTO_ENDE - 8.0 - o.s) / 80.0)
				if e == F and o.s > Kurs.FLUG_ENDE: soll *= 0.4
				if o.fertig > 0: soll = 6.0
				o.tempo = lerpf(o.tempo, soll, 1.0 - exp(-dt * (1.3 if e == A else 2.4)))
			o.s += o.tempo * dt / Kurs.laenge(o.s)
		# Wechselpausen
		for q in [Kurs.AUTO_ENDE - 12.0, Kurs.STEG]:
			if s0 < q and o.s >= q: o.halt = 1.75 + 0.35 * sin(o.takt * 3.0 + rennen); o.s = q + 0.01
		e = Kurs.etappe(o.s); if o.s > Kurs.FLUG_ENDE and o.s < Kurs.STEG: e = F
		if e != o.etappe: o.etappe = e; o.tempo = minf(o.tempo, TEMPO[e] * 0.7)
		if o.fertig <= 0 and o.s >= Kurs.ZIEL: o.fertig = zeit
		if o.s > _s: vorn += 1
		k.visible = absf(ab) < 240.0 and ab > -30.0
		if o.vorn and ab < -2.0: o.vorn = false; if zustand == RENNEN: hud.melde("Überholt!", Hud.GOLD); ladung = minf(1.0, ladung + 0.12); _spiele("fund", 0.8)
		elif not o.vorn and ab > 4.0: o.vorn = true
		if not k.visible: continue
		var b := plan.bahn_bei(o.s + o.tempo * 0.18); var rand: float = [4.6, 1.0, 30.0, Kurs.breite(o.s) - 0.8][e]; var zx: float = b.x + o.seite * [1.0, 0.25, 1.6, 0.7][e]
		if absf(ab) < 7.0 and absf(zx - _x) < 1.7 and e != R: zx = _x + (1.9 if o.x >= _x else -1.9)
		o.stoss = move_toward(o.stoss, 0.0, dt * 9.0); var alt: float = o.x
		o.x = clampf(o.x + (clampf((zx - o.x) * 3.0, -11.0, 11.0) + o.stoss) * dt, -rand, rand); o.sx = lerpf(o.sx, (o.x - alt) / maxf(dt, 0.001), 1.0 - exp(-dt * 8.0))
		var y: float; var nick := 0.0
		if e == F:
			y = Kurs.glatt(o.s) + b.y + o.seite * 1.2 if o.s < Kurs.FLUG_ENDE else lerpf(Kurs.pegel(o.s) + 1.0, Kurs.glatt(Kurs.FLUG_ENDE) + 22.0, smoothstep(Kurs.STEG, Kurs.FLUG_ENDE, o.s)); nick = -0.255
		else:
			y = _boden(o.s, o.x); nick = atan((_boden(o.s + 1.0, o.x) - _boden(o.s - 1.0, o.x)) * 0.5)
			var hopp := false   # springt über Lücken, Stämme und Wasserfälle
			if e == R: hopp = Kurs.in_luecke(o.s + 3.0) or Kurs.in_luecke(o.s) or _hopp_voraus(o.s)
			o.luft = move_toward(o.luft, 1.0 if hopp else 0.0, dt * 4.0); y += o.luft * 1.1; nick += o.luft * 0.12
		o.y = lerpf(o.y, y, 1.0 - exp(-dt * 14.0)) if absf(o.y - y) < 12.0 else y
		k.position = Vector3(Kurs.weg(o.s) + o.x, o.y, -o.s); k.rotation = Vector3(nick, -atan(Kurs.steigung(o.s)) - o.sx * [0.02, 0.05, 0.012, 0.05][e], -o.sx * [-0.008, 0.07, 0.035, 0.05][e])
		for j in 4: o.teil[j].visible = j == e
		o.welle.visible = e == K
		if zustand == RENNEN and _unfall <= 0 and wechsel.is_empty() and e == etappe and absf(ab) < [3.4, 1.9, 2.0, 2.9][e] and absf(o.x - _x) < [2.1, 0.75, 1.9, 0.85][e] and absf(o.y - _y) < 1.4:   # Rempler
			var r := 1.0 if o.x >= _x else -1.0
			if absf(o.stoss) < 1.0: _spiele("stoss", 1.5); _wackeln = maxf(_wackeln, 0.4)
			o.stoss = r * [7.0, 2.0, 7.0, 8.0][e]; _vx -= r * [4.0, 1.1, 4.0, 2.4][e]; o.tempo *= 0.95; tempo *= 0.985
	if zustand == RENNEN: platz = vorn + 1

func _hopp_voraus(s: float) -> bool:
	for d in _nah:
		if d.art == "stamm" and d.s - s > -1.0 and d.s - s < 4.0: return true
	return false

# ---------------------------------------------------------------- Eingabe
func _stelle_ein(nr: int) -> void:
	match nr:
		0: lenkung.an = not lenkung.an
		1: lenkung.stufe = (lenkung.stufe + 1) % 3
		2: stand.stick_rechts = not stand.stick_rechts
		3: stand.stick_groesse = (stand.stick_groesse + 1) % 3
		4: stand.stick_umgekehrt = not stand.stick_umgekehrt
		5: stand.ton = not stand.ton; _ton()
		6:
			stand.grafik = (stand.grafik + 1) % 3
			if stand.grafik == 0: stand.auto_stufe = -1
			_grafik()
	_loslassen(); _spiele("fund", 1.3); stand.neigen = lenkung.an; stand.empfindlich = lenkung.stufe; stand.speichere()

func _loslassen() -> void: _finger = -1; _wisch_finger = -1; _knopf_finger = -1; aktion_an = false; knueppel = Vector2.ZERO
func stick_da() -> bool: return not lenkung.aktiv() and (mobil() or not lenkung.an)
func _stick(p: Vector2) -> void: knueppel = ((p - hud.stick_mitte()) / hud.stick_radius()).limit_length(1.0)
## Bis 0,08 Totzone; im Flug lässt sich oben und unten tauschen, am Boden heißt zurückziehen immer bremsen.
func _stick_wert() -> Vector2:
	var l := knueppel.length()
	if l < 0.08: return Vector2.ZERO
	var v := knueppel / l * pow((l - 0.08) / 0.92, [1.9, 1.35, 0.95][lenkung.stufe])
	return Vector2(v.x, v.y if stand.stick_umgekehrt and etappe == F else -v.y)

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			var was: String = hud.beruehrt(e.position)
			if was == "aktion": aktion_an = true; _knopf_finger = e.index; aktion(); return
			if was == "nitro": zuende_nitro(); return
			if was != "": return
			if stick_da() and _finger < 0 and e.position.distance_to(hud.stick_mitte()) < hud.stick_radius() * 2.0: _finger = e.index; _stick(e.position); if _kann_tippen(): tippe()
			elif _kann_tippen(): tippe()
			elif _wisch_finger < 0: _wisch_finger = e.index; _wisch = Vector2.ZERO
		elif e.index == _finger: _finger = -1; knueppel = Vector2.ZERO
		elif e.index == _knopf_finger: _knopf_finger = -1; aktion_an = false
		elif e.index == _wisch_finger: _wisch_finger = -1
	elif e is InputEventScreenDrag and (zustand == RENNEN or hud.einstellungen):
		if e.index == _finger: _stick(e.position)
		elif e.index == _wisch_finger:   # Wischen: seitlich Rolle, hoch Sprung
			_wisch += e.relative; var g := get_viewport().get_visible_rect().size
			if etappe == F and absf(_wisch.x) > g.x * 0.17 and absf(_wisch.x) > absf(_wisch.y): _rolle_r = signf(_wisch.x); aktion(_rolle_r); _wisch = Vector2.ZERO
			elif _wisch.y < -g.y * 0.055 and etappe != F: aktion(); _wisch = Vector2.ZERO
	elif e is InputEventKey and not e.echo:
		if e.keycode in [KEY_SHIFT, KEY_X] and zustand == RENNEN: aktion_an = e.pressed; if e.pressed: aktion()
		if not e.pressed: return
		if hud.einstellungen: hud.einstellungen = not (e.keycode in [KEY_ESCAPE, KEY_ENTER]); return
		if e.keycode in [KEY_SPACE, KEY_ENTER]:
			if zustand == RENNEN:
				if _kann_tippen(): tippe()
				else: zuende_nitro()
			elif zustand == PAUSE: pause()
			elif zustand == START: starte(-1)
			elif hud.seit() > 1.0: starte(uebung)
		elif e.keycode in [KEY_ESCAPE, KEY_P]: pause()

func _notification(was: int) -> void:
	if was == NOTIFICATION_APPLICATION_PAUSED or was == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if zustand == RENNEN and mobil(): pause()
	elif was == NOTIFICATION_WM_GO_BACK_REQUEST:
		if hud.einstellungen: hud.einstellungen = false
		elif zustand == RENNEN: pause()
		elif zustand in [ENDE, PAUSE]: hud.menue_gewuenscht.emit()
		else: get_tree().quit()

func starte(e: int) -> void:
	uebung = e; zustand = RENNEN; zeit = 0; teile = [0.0, 0.0, 0.0, 0.0]; ladung = 0.35; unfaelle = 0; platz = 6; endplatz = 6; neue_bestzeit = false; freigeschaltet = false
	lenkung.eiche(); _zurueck(maxi(e, 0)); countdown = 3.4; _stelle_gegner_auf(); hud.neu(); hud.ansage(NAMEN[etappe], "Rennen %d: %s" % [rennen + 1, Plan.NAMEN[rennen]] if e < 0 else "Übung")
	if etappe == F: countdown = 0.0
	elif etappe == R: countdown = 1.4

func pause() -> void:
	if zustand == RENNEN: zustand = PAUSE; _loslassen()
	elif zustand == PAUSE: zustand = RENNEN; lenkung.eiche()

func zuende_nitro() -> void:
	if zustand != RENNEN or ladung < 1.0 or nitro > 0 or _unfall > 0 or not wechsel.is_empty() or countdown > 0: return
	nitro = NITRO_DAUER; ladung = 0.0; _spiele("schub")

func aktion(richtung := 0.0) -> void:
	if zustand != RENNEN or _unfall > 0 or countdown > 0: return
	if _kann_tippen(): tippe(); return
	if not wechsel.is_empty() or _pause > 0: return
	match etappe:
		R, K:
			if not _luft: _luft = true; _vy = _vg + SPRUNG[etappe]; _pause = 0.25 if etappe == R else 1.1; _spiele("schub", 1.7)
		F: _rolle = 1.0; _rolle_r = richtung if richtung != 0.0 else (1.0 if _ein.x >= 0 else -1.0); _pause = 1.3; _vx += _rolle_r * 9.0; _spiele("schub", 1.8)

# ---------------------------------------------------------------- Wechsel mit Timing
const TIPP_DAUER := 1.45
const TIPP_ZIEL := 0.74
func _kann_tippen() -> bool: return wechsel.has("lauf") and wechsel.lauf < 1.0 and wechsel.guete < 0
func tippe() -> void:
	var a: float = absf(wechsel.lauf - TIPP_ZIEL); wechsel.guete = 2 if a < 0.055 else 1 if a < 0.14 else 0
	hud.melde(["Verpatzt", "Gut", "PERFEKT!"][wechsel.guete], [Hud.GLUT, Hud.KNOCHEN, Hud.GOLD][wechsel.guete]); _spiele(["stoss", "fund", "leben"][wechsel.guete], 1.1)

func _starte_wechsel(art: int, text: String) -> void: wechsel = {art = art, t = 0.0, lauf = 0.0, guete = -1, text = text, phase = 0, dauer = 0.0}; _knopf_finger = -1; aktion_an = false; nitro = 0.0
func _guete() -> int: return maxi(0, int(wechsel.guete))

func _naechste_etappe(e: int) -> void:
	teile[etappe] = zeit - _summe(etappe); etappe = e; stand.etappe_frei = maxi(stand.etappe_frei, e); stand.speichere()
	if uebung >= 0: _ziel(); return
	hud.ansage(NAMEN[e], ["", "Links geht es 70 m hinab. SPRUNG über Lücken!", "Ringe geben Tempo. Nicht den Boden berühren!", "Felsen meiden, SPRUNG über Hindernisse"][e])
func _summe(bis: int) -> float:
	var x := 0.0
	for i in bis: x += teile[i]
	return x

## Liefert true, solange der Wechsel das Fahrzeug steuert
func _wechsle(dt: float) -> bool:
	if wechsel.is_empty():
		if etappe == A and _s > Kurs.AUTO_ENDE - 82.0: _starte_wechsel(A, "Aufs Rad!")
		elif etappe == R and _s > Kurs.RAD_ENDE - 30.0: _starte_wechsel(R, "Wingsuit öffnen!")
		elif etappe == F and _s > Kurs.FLUG_ENDE - 78.0: _starte_wechsel(F, "Schirm ziehen!")
		else: return false
	wechsel.t += dt
	if not wechsel.has("lauf"): return _wechsel_rad(dt)   # Anzug ist offen, nur das Rad fällt noch
	wechsel.lauf = minf(1.0, wechsel.lauf + dt / TIPP_DAUER)
	if autopilot and wechsel.guete < 0 and wechsel.lauf > TIPP_ZIEL - 0.02: tippe()
	if wechsel.lauf >= 1.0 and wechsel.guete < 0: wechsel.guete = 0; hud.melde("Zu spät!", Hud.GLUT)
	match wechsel.art:
		A: return _wechsel_auto(dt)
		R: return _wechsel_rad(dt)
	return _wechsel_flug(dt)

func _wechsel_auto(dt: float) -> bool:
	var halt := Kurs.AUTO_ENDE - 13.0
	if wechsel.phase == 0:   # ausrollen und quer an der Kante anhalten
		var rest := halt - _s; tempo = minf(maxf(tempo, 9.0), sqrt(maxf(0.0, 2.0 * 17.0 * maxf(rest, 0.0))) + 0.6); _s += tempo * dt / Kurs.laenge(_s); _x = lerpf(_x, -3.2, 1.0 - exp(-dt * 2.2)); _drift = lerpf(_drift, 0.9 * smoothstep(34.0, 4.0, rest), 1.0 - exp(-dt * 6.0)); _y = _boden(_s, _x)
		if rest < 0.7 and wechsel.guete >= 0: wechsel.phase = 1; wechsel.t = 0.0; wechsel.dauer = [2.3, 1.35, 0.85][_guete()]; tempo = 0; buggy.fahrer.visible = false; laeufer.visible = true
		elif rest < 0.7: tempo = 0; _s = halt - 0.6
	else:   # zum Rad laufen und aufspringen
		var t: float = clampf(wechsel.t / wechsel.dauer, 0.0, 1.0); var a := _ort(halt, -3.2 + 1.2); var b: Vector3 = leeres_rad.position
		laeufer.position = a.lerp(b, t) + Vector3(0, absf(sin(t * PI * 3.0)) * 0.22 + smoothstep(0.75, 1.0, t) * 0.5, 0); laeufer.rotation = Vector3(0, atan2(-(b.x - a.x), -(b.z - a.z)), sin(t * PI * 6.0) * 0.08)
		if t >= 1.0: laeufer.visible = false; leeres_rad.visible = false; _setze_ein(R, Kurs.AUTO_ENDE - 6.0, 0.6, [5.0, 9.0, 14.0][_guete()])
	return true

func _wechsel_rad(dt: float) -> bool:
	if wechsel.phase == 0:   # auf der Rampe steuert der Spieler noch mit
		if _s < Kurs.RAD_ENDE - 0.5: return false
		wechsel.phase = 1; wechsel.t = 0.0; _vy = 7.5; _y = Kurs.bahnhoehe(Kurs.RAD_ENDE) + 0.8; wechsel.rad = _y; wechsel.rv = 6.0; wechsel.rs = _s; wechsel.rx = _x; wechsel.rt = tempo; _spiele("schub", 0.9); leeres_rad.visible = true
	# Rad fällt in die Schlucht, der Fahrer breitet den Anzug aus
	wechsel.rv -= 16.0 * dt; wechsel.rad += wechsel.rv * dt; wechsel.rs += wechsel.rt * dt * 0.75; wechsel.rx -= 3.0 * dt
	leeres_rad.position = Vector3(Kurs.weg(wechsel.rs) + wechsel.rx, wechsel.rad, -wechsel.rs); leeres_rad.rotation += Vector3(-2.6, 0.4, 1.7) * dt
	if wechsel.phase == 2: if wechsel.t > 3.0: wechsel = {}
	if wechsel.is_empty() or wechsel.phase == 2: return false
	var offen: float = [1.35, 0.75, 0.40][_guete()] if wechsel.guete >= 0 else 9.0
	_vy -= 13.0 * dt; _y += _vy * dt; tempo = lerpf(tempo, 30.0, dt * 0.8); _s += tempo * dt / Kurs.laenge(_s); _x -= 7.0 * dt; _vx = -7.0
	if wechsel.t > offen or wechsel.t > 1.5:
		_h = _y - Kurs.glatt(_s); _vh = maxf(_vy + Kurs.GEFAELLE * tempo, -14.0); _naechste_etappe(F)
		if zustand != RENNEN: return true
		tempo = [30.0, 38.0, 50.0][_guete()]; _schutz = 1.2; wechsel.phase = 2; wechsel.erase("lauf")
	return true

func _wechsel_flug(dt: float) -> bool:
	if wechsel.phase == 0:
		if _s < Kurs.FLUG_ENDE + 6.0: return false
		wechsel.phase = 1; wechsel.t = 0.0; wechsel.von = Vector3(_s, _x, _y); wechsel.dauer = [4.3, 3.3, 2.6][_guete()]; flieger.oeffne_schirm(true); _spiele("tor", 0.8); _rolle = 0
	if wechsel.phase == 1:   # am Schirm auf den Steg
		var t: float = clampf(wechsel.t / wechsel.dauer, 0.0, 1.0); var v: Vector3 = wechsel.von; var u := 1.0 - pow(1.0 - t, 1.8)
		_s = lerpf(v.x, Kurs.STEG + 0.5, u); _x = lerpf(v.y, -0.4, smoothstep(0.0, 0.9, t)); _y = lerpf(v.z, Kurs.pegel(Kurs.STEG) + 1.3, t * t * 0.45 + t * 0.55); tempo = lerpf(34.0, 5.0, t); _vx = 0; _ein.x = 0.4 * sin(t * 9.0)
		if t >= 1.0: wechsel.phase = 2; wechsel.t = 0.0; flieger.oeffne_schirm(false); laeufer.visible = true; tempo = 0.0; wechsel.dauer = [1.7, 1.05, 0.7][_guete()]; _spiele("platsch", 1.4)
		return true
	var t2: float = clampf(wechsel.t / wechsel.dauer, 0.0, 1.0); var a := Vector3(Kurs.weg(Kurs.STEG) - 0.4, Kurs.pegel(Kurs.STEG) + 0.43, -Kurs.STEG); var b: Vector3 = geparkt.transform * Vector3(-1.4, 0.35, -4.5)
	laeufer.position = a.lerp(b, t2) + Vector3(0, absf(sin(t2 * PI * 2.0)) * 0.3, 0); laeufer.rotation = Vector3(0, atan2(-(b.x - a.x), -(b.z - a.z)), sin(t2 * PI * 5.0) * 0.08); _s = lerpf(Kurs.STEG, Kurs.STEG + 4.5, t2); _x = lerpf(-0.4, -1.4, t2); _y = Kurs.pegel(_s) + 0.5
	if t2 >= 1.0: laeufer.visible = false; geparkt.visible = false; _setze_ein(K, Kurs.STEG + 4.6, -1.4, [4.0, 9.0, 15.0][_guete()]); _spritz(26)
	return true

func _setze_ein(e: int, s: float, x: float, v: float) -> void:
	_s = s; _x = x; tempo = v; _vx = 0; _vy = 0; _luft = false; _drift = 0; _dreh = 0; _vg = 0; wechsel = {}; _naechste_etappe(e); _y = _boden(_s, _x); _kante = Kurs.kante(_s); _schutz = 1.0; _neig = Vector2.ZERO

# ---------------------------------------------------------------- Ablauf
func _process(dt: float) -> void:
	_leistung(dt); dt = minf(dt, 0.05); lenkung.lies(dt)
	if zustand == PAUSE: return
	Kurs.zeit = fmod(Kurs.zeit + dt, 3600.0); RenderingServer.global_shader_parameter_set("fluss_zeit", Kurs.zeit)
	if zustand == RENNEN and countdown > 0:
		var alt := ceili(countdown); countdown -= dt
		if ceili(countdown) < alt: _spiele("fund", 0.7) if countdown > 0 else _spiele("tor", 1.2)
	if zustand == RENNEN and countdown <= 0: zeit += dt
	_eingabe(dt)
	if zustand == START:
		tempo = 42.0; _s += tempo * dt / Kurs.laenge(_s); var b := plan.bahn_bei(_s); _vx = (b.x - _x) * 2.0; _x += _vx * dt; _vh = (b.y - _h) * 1.5; _h += _vh * dt; _ein.x = clampf(_vx / 12.0, -1, 1); _y = Kurs.glatt(_s) + _h
		if _s > Kurs.FLUG_ENDE - 220.0: _zurueck(0)
	elif _unfall > 0: _nach_unfall(dt)
	elif countdown <= 0 and not _wechsle(dt):
		_pause = maxf(0.0, _pause - dt); _schutz = maxf(0.0, _schutz - dt)
		if etappe == F: _fliege(dt)
		else: _fahre(dt)
		if zustand == RENNEN: _pruefe(dt)
		if zustand == RENNEN and _s >= Kurs.ZIEL: _ziel()
	_lade_dinge(); _bewege_gegner(dt); welt.aktualisiere(_s); _setze(dt); _kamera(dt); _klaenge()
	_licht_takt -= dt
	if _licht_takt <= 0: _licht_takt = 0.2; _licht(); _spiegel_schalten()

func _eingabe(dt: float) -> void:
	var z := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_down", "ui_up"))
	if z == Vector2.ZERO: z = Vector2(lenkung.wert(), lenkung.nick() if etappe == F else minf(0.0, -lenkung.nick())) if lenkung.aktiv() else _stick_wert()
	if autopilot or zustand == ENDE:
		var b := plan.bahn_bei(_s + tempo * [0.40, 0.16, 0.30, 0.22][etappe]); var fl: float = -Kurs.kurve(_s) * tempo * tempo * FLIEHKRAFT[etappe]
		z = Vector2(clampf(((b.x - _x) * [2.8, 4.5, 2.6, 5.0][etappe] - fl) / SEITE[etappe], -1, 1), clampf((b.y - _h) * 0.22, -1, 1) if etappe == F else 0.0)
		if zustand == RENNEN and wechsel.is_empty() and not _luft and _unfall <= 0:
			if etappe == R and (_hopp_voraus(_s + tempo * 0.12 - 1.0) or Kurs.in_luecke(_s + tempo * 0.10 + 0.6)): aktion()
			if ladung >= 1.0 and etappe != R: zuende_nitro()
	_ein = _ein.lerp(z, 1.0 - exp(-dt * 9.0))

## Fahrbahnhöhe: Wüste, Felspfad oder Wasser
func _boden(s: float, x: float) -> float:
	if s < Kurs.AUTO_ENDE: return welt.wueste(s, x)
	if s < Kurs.FLUG_ENDE: return Kurs.bahnhoehe(s)
	return Kurs.pegel(s) + Kurs.welle(Kurs.weg(s) + x, s)

func _fahre(dt: float) -> void:
	var e := etappe; var bremse := clampf((-_ein.y - 0.30) / 0.70, 0.0, 1.0); var soll: float = TEMPO[e] * (1.0 - 0.55 * bremse); _drift = lerpf(_drift, 0.0, 1.0 - exp(-dt * 5.0))
	var driftet: bool = e == A and aktion_an and absf(_ein.x) > 0.25 and not _luft and tempo > 20.0
	if driftet: soll *= 0.93; _drift = lerpf(_drift, _ein.x * 0.55, 1.0 - exp(-dt * 7.0)); if nitro <= 0: ladung = minf(1.0, ladung + dt * 0.20)
	if nitro > 0: nitro -= dt; soll += NITRO[e]
	else: ladung = minf(1.0, ladung + dt * 0.018)
	if e == A and absf(_x) > 5.8: soll *= 0.58; _wackeln = maxf(_wackeln, 0.22)   # tiefer Sand neben der Piste
	if e == K: soll *= 1.0 + 0.16 * Kurs.wild(_s)
	tempo = lerpf(tempo, soll, 1.0 - exp(-dt * ([1.0, 1.5, 1.0, 2.2][e] if soll > tempo else [2.2, 3.0, 1.0, 1.4][e])))
	var s0 := _s; _s += tempo * dt / Kurs.laenge(_s)
	var griff := (0.35 if _luft else 1.0) * clampf(tempo / (TEMPO[e] * 0.55), 0.25, 1.0); var seit: float = SEITE[e] * (1.22 if driftet else 1.0)
	_vx = lerpf(_vx, _ein.x * seit * clampf(tempo / (TEMPO[e] * 0.7), 0.3, 1.1), 1.0 - exp(-dt * ANTWORT[e] * griff))
	var flieh: float = -Kurs.kurve(_s) * tempo * tempo * FLIEHKRAFT[e] * (0.0 if _luft else 0.4 if driftet else 1.0); _x += (_vx + flieh) * dt
	# Boden, Kuppen, Sprünge
	var g := _boden(_s, _x); var steig := (Kurs.bahnhoehe(_s) - Kurs.bahnhoehe(s0)) / dt if e != K else 0.0
	if e == K and _s >= _kante: _kante = Kurs.kante(_s + 1.0); if not _luft: _luft = true; _vy = 3.6; _spiele("schub", 0.8)
	if not _luft and e == A and (steig - _vg) / dt < -30.0 and tempo > 34.0: _luft = true; _vy = maxf(_vg, 1.0)
	_vg = steig
	if _luft:
		_vy -= [24.0, 20.0, 0.0, 15.0][e] * dt; _y += _vy * dt
		if _y <= g and not (e == R and Kurs.in_luecke(_s)):
			_wackeln = maxf(_wackeln, clampf((_vg - _vy) * 0.05, 0.1, 0.8)); _luft = false; _y = g
			if e == K: _spritz(24); _spiele("platsch", 0.9)
			elif _vg - _vy > 6.0: _spiele("stoss", 1.4)
	else: _y = lerpf(_y, g, 1.0 - exp(-dt * (13.0 if e == K else 30.0)))
	match e:
		A:
			if absf(_x) > 11.5: _x = signf(_x) * 11.5; tempo *= 1.0 - dt * 1.5
		R:
			if _x > 1.22: _x = 1.22; _vx = minf(_vx, 0.0); tempo *= 1.0 - dt * 1.6; _wackeln = maxf(_wackeln, 0.25)   # schrammt an der Wand
			if _x < -1.50 and _y < g + 0.6 and _schutz <= 0: _verunglueckt("Abgestürzt!", true)
			elif _x < -1.40 and _schutz > 0: _x = -1.40; _vx = maxf(_vx, 0.0)
			elif not _luft and Kurs.in_luecke(_s, 0.35) and _schutz <= 0: _verunglueckt("Lücke verpasst!", true)
			elif _luft and _y < g - 1.0: _verunglueckt("Lücke verpasst!", true)
		K:
			var rand := Kurs.breite(_s) - 0.7
			if absf(_x) > rand: _x = signf(_x) * rand; tempo *= 1.0 - dt * 1.0; _wackeln = maxf(_wackeln, 0.3)

func _grenze(s: float, h: float, seite: float) -> float: return Kurs.breite(s) + welt.abstand(s, h, seite) - Kurs.versatz(s) * seite

func _fliege(dt: float) -> void:
	var soll: float = TEMPO[F] - (_ein.y * 19.0 if _ein.y > 0 else _ein.y * 21.0)
	if nitro > 0: nitro -= dt; soll += NITRO[F]
	else: ladung = minf(1.0, ladung + dt * 0.018)
	tempo = lerpf(tempo, maxf(soll, 33.0), 1.0 - exp(-dt * 0.9))
	var auftrieb := clampf((tempo - 28.0) / 13.0, 0.6 if _schutz > 0 else -0.2, 1.0); var svh := _ein.y * 17.0 * auftrieb if _ein.y > 0 else _ein.y * 25.0
	if _h > 42.0: svh = minf(svh, (42.0 - _h) * 1.6)
	_vh = lerpf(_vh, svh, 1.0 - exp(-dt * 3.6)); _h += _vh * dt
	var flieh := clampf(-Kurs.kurve(_s) * tempo * tempo * FLIEHKRAFT[F], -9.0, 9.0)
	_vx = lerpf(_vx, _ein.x * SEITE[F] * clampf(tempo / 45.0, 0.6, 1.25), 1.0 - exp(-dt * ANTWORT[F])); _x += (_vx + flieh) * dt; _s += tempo * dt / Kurs.laenge(_s); _y = Kurs.glatt(_s) + _h
	if _rolle > 0: _rolle = maxf(0.0, _rolle - dt / 0.55); if _rolle == 0.0 and nitro <= 0: ladung = minf(1.0, ladung + 0.05)

# ---------------------------------------------------------------- Unfall
func _verunglueckt(text: String, sturz := false) -> void:
	if _schutz > 0 or _unfall > 0: return
	_unfall = UNFALL_ZEIT; _sturz = sturz; unfaelle += 1; nitro = 0; ladung *= 0.6; _wackeln = 1.0; _luft = false; _vy = 4.0; hud.treffer(); hud.melde(text, Hud.GLUT); _spiele("stoss", 0.85)
	if etappe == K: _spritz(36)
	if mobil(): Input.vibrate_handheld(120)

func _nach_unfall(dt: float) -> void:
	_unfall -= dt; tempo = lerpf(tempo, 0.0 if not _sturz else 7.0, 1.0 - exp(-dt * 4.0)); _s += tempo * dt * 0.5; _dreh += dt * (7.0 if etappe != R else 4.0) * clampf(_unfall, 0.0, 1.0)
	if _sturz: _vy -= 18.0 * dt; _y += _vy * dt; _x -= 3.5 * dt
	elif etappe == F: _h -= 5.0 * dt; _y = Kurs.glatt(_s) + _h
	else: _vy -= 20.0 * dt; _y = maxf(_boden(_s, _x), _y + _vy * dt)
	if _unfall <= 0:   # zurück auf die freie Bahn
		if absf(_s - _stelle_s) < 70.0: _stelle_n += 1
		else: _stelle_s = _s; _stelle_n = 0
		if _stelle_n >= 2: _s += 45.0; _stelle_n = 0; hud.melde("Weiter geht's", Hud.KNOCHEN)   # dreimal an derselben Stelle: ein Stück vorsetzen
		if etappe == R:
			for l in Kurs.luecken: if _s > l[0] - 5.0 and _s < l[0] + l[1] + 2.0: _s = l[0] + l[1] + 2.5
		if etappe == K and _s > _kante - 6.0: _s = _kante - 6.0
		_s = minf(_s, Kurs.GRENZEN[etappe + 1] - [90.0, 45.0, 90.0, 0.0][etappe]) if etappe < K else _s
		var b := plan.bahn_bei(_s); _x = b.x; _vx = 0; _vy = 0; _vh = 0; _dreh = 0; _drift = 0; _sturz = false; _schutz = 1.9; _ein = Vector2.ZERO; tempo = TEMPO[etappe] * [0.35, 0.45, 0.75, 0.45][etappe]
		if etappe == F: _h = maxf(b.y, 20.0) + 4.0; _y = Kurs.glatt(_s) + _h
		else: _y = _boden(_s, _x); _vg = 0

## Leichter Zusammenstoß: kostet Tempo, aber die Fahrt geht weiter
func _gerammt(rest: float, seite: float) -> void:
	if _schutz > 0: return
	tempo *= rest; _vx = seite * SEITE[etappe] * 0.5; _wackeln = 0.9; _schutz = 0.5; _spiele("stoss"); hud.treffer(0.5)

# ---------------------------------------------------------------- Hindernisse
func _lade_dinge() -> void:
	var weit: float = [250.0, 130.0, 360.0, 170.0][etappe]
	while _naechstes < plan.dinge.size() and plan.dinge[_naechstes].s < _s + weit: _baue_ding(plan.dinge[_naechstes]); _naechstes += 1
	while not _nah.is_empty() and _nah[0].s < _s - 26.0: _nah.pop_front().knoten.queue_free()

func _baue_ding(d: Dictionary) -> void:
	var s: float = d.s; var x: float = d.x; var r: float = d.r; var flug := s > Kurs.RAD_ENDE and s < Kurs.FLUG_ENDE; var k := Node3D.new(); add_child(k); var art: String = d.art; d.weg = false
	k.position = Vector3(Kurs.weg(s) + x, Kurs.glatt(s) + d.h if flug else _boden(s, x) if s < Kurs.FLUG_ENDE else Kurs.pegel(s), -s); k.rotation.y = -atan(Kurs.steigung(s))
	match art:
		"fels": Formen.instanz(k, welt.bloecke[_rng.randi() % 5], welt.mat_stein, Vector3(0, r * 0.45, 0), Vector3(0.2, _rng.randf() * TAU, 0.1)).scale = Vector3(1.25, 1.35, 1.25) * r
		"brocken": Formen.instanz(k, welt.bloecke[_rng.randi() % 5], welt.mat_stein, Vector3(0, r * 0.35, 0), Vector3(0.2, _rng.randf() * TAU, 0.1)).scale = Vector3.ONE * r * 1.35
		"fass": d.netz = Formen.instanz(k, _netze.fass, _netze.fass_mat if int(s) % 2 else _netze.fass_blau)
		"kaktus": Formen.instanz(k, welt.kaktus, welt.mat_kaktus)
		"rampe": var ke := Formen.instanz(k, _netze.keil, _netze.holz); ke.scale = Vector3(4.6, 1.15, 6.5); ke.position.y = -0.05; for i in 2: Formen.instanz(k, Formen.kasten(Vector3(0.14, 0.02, 6.6), 0.005), _netze.orange, Vector3(-2.1 if i == 0 else 2.1, 0.56, 0), Vector3(atan(1.15 / 6.5), 0, 0))
		"stamm": Formen.instanz(k, _netze.stamm, _netze.stamm_mat, Vector3(0.1, 0.2, 0)).scale = Vector3(0.78, 0.8, 0.8)
		"schild":
			Formen.instanz(k, _netze.stange, _netze.dunkel, Vector3(-0.35, 1.5, 0)).scale = Vector3(1, 1.3, 1); var t := Formen.instanz(k, Formen.ring([Vector3(0, 0, -0.02), Vector3(0, 0, 0.02)], 0.42, 3), _netze.orange, Vector3(-0.35, 2.2, 0)); t.rotation.z = PI / 6.0
		"nitro":
			k.position.y += 0.95 if not flug else 0.0; Formen.instanz(k, _netze.flasche, _netze.flasche_mat); d.reif = Formen.instanz(k, _netze.reif, _netze.weiss); if flug: k.scale = Vector3.ONE * 2.0
			_nur_direkt(k)
		"ring": Formen.instanz(k, _netze.ring, _netze.boden_mat if r > 0.5 else _netze.ring_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _nur_direkt(k)
		"tor":
			Formen.instanz(k, _netze.tore[Plan.TOR_RADIUS.find(r)], welt.mat_fels); var kr := Formen.instanz(k, _netze.ring, _netze.warn_mat, Vector3(0, 0, Welt.TOR_DICKE + 0.4)); kr.scale = Vector3(r * 1.14 / 3.4, r * 1.14 / 3.4, 0.8); kr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"nadel": Formen.instanz(k, _netze.nadeln[_rng.randi() % 4], welt.mat_fels).scale = Vector3(r, 1, r)
		"bruecke": k.position.x = Kurs.mitte(s); k.rotation = Vector3.ZERO; Formen.instanz(k, _netze.bruecken[_rng.randi() % 3], welt.mat_fels)
		"seil":
			k.position.x = Kurs.mitte(s); k.rotation = Vector3.ZERO; welt._klein(welt._viele(k, _netze.brett, _netze.holz, _netze.bretter)); for z in 2: Formen.instanz(k, _netze.handlauf, _netze.holz, Vector3(0, 1.0, -0.75 if z == 0 else 0.75))
			_nur_direkt(k)
		"kondor":
			d.fl = []; Formen.instanz(k, _netze.vogel, _netze.feder); Formen.instanz(k, _netze.kopf, _netze.rot, Vector3(0, 0.03, -0.8)); d.x0 = x; d.h0 = d.h
			for se in [1.0, -1.0]: var f := Formen.instanz(k, _netze.fluegel, _netze.feder, Vector3(0.1 * se, 0.05, -0.1)); f.scale = Vector3(se, 1, 1); d.fl.append(f)
			_nur_direkt(k)
		"flussfels":
			Formen.instanz(k, welt.bloecke[_rng.randi() % 5], _mat_flussfels, Vector3(0, r * 0.1, 0), Vector3(0.15, _rng.randf() * TAU, 0.1)).scale = Vector3(1.25, 1.5, 1.25) * r
			var c := _schaum(0, Vector2(4.6, 7.4) * r); k.add_child(c); c.position.z = -1.67 * r; c.material_override.set_shader_parameter("wild", Kurs.wild(s))
		"treibholz":
			d.netz = Formen.instanz(k, _netze.stamm, _netze.stamm_mat); Formen.instanz(d.netz, _netze.ast, _netze.stamm_mat, Vector3(0.7, 0.18, 0)); var c := _schaum(0, Vector2(6.2, 3.2)); k.add_child(c); c.position.z = -0.7; c.material_override.set_shader_parameter("staerke", 0.7)
		"strudel": var c := _schaum(2, Vector2(2, 2) * r * 1.15); k.add_child(c); c.material_override.set_shader_parameter("wild", Kurs.wild(s))
		"welle": var c := _schaum(3, Vector2(5.0, 4.0)); k.add_child(c); c.material_override.set_shader_parameter("buckel", 0.75); c.material_override.set_shader_parameter("wild", Kurs.wild(s))
		"slalom":
			var b := Kurs.breite(s) + 3.0; var seil := Formen.instanz(k, _netze.stange, _netze.dunkel, Vector3(-x, 4.3, 0), Vector3(0, 0, PI / 2)); seil.scale = Vector3(0.4, b * 2.0, 0.4)
			for i in 2:
				for j in 5: Formen.instanz(k, _netze.stange, _netze.gruen if j % 2 == 0 else _netze.weiss, Vector3(-1.75 if i == 0 else 1.75, 3.55 - j * 0.66, 0)).scale = Vector3(1.6, 0.66, 1.6)
	d.knoten = k; _nah.append(d)

func _nur_direkt(k: Node) -> void:
	if k is VisualInstance3D: k.layers = 2
	for c in k.get_children(): _nur_direkt(c)

## Abstand im Flug (0 = Berührung)
func _luftweg(d: Dictionary) -> float:
	var dx: float = d.x - _x; var ds: float = d.s - _s; var xm := _x + Kurs.versatz(_s)
	match d.art:
		"nadel":
			var a: float = Vector2(dx, ds).length() - d.r * 1.22; var o: float = _h - d.h
			return a if o < 0 else Vector2(maxf(a, 0.0), o).length()
		"bruecke": var t := xm / Welt.BOGEN; return Vector2(ds, _h - d.h - 5.0 * (1.0 - t * t)).length() - (3.0 + 2.0 * t * t)
		"seil": return Vector2(ds, _h - d.h - 0.5 - 5.0 * pow(xm / Welt.BOGEN, 2.0)).length() - 0.95
		"tor":
			var q: Vector3 = d.knoten.transform.affine_inverse() * Vector3(Kurs.weg(_s) + _x, _y, -_s); var frei: float = d.r - Vector2(q.x, q.y).length() - 0.35; var tz := absf(q.z) - Welt.TOR_DICKE
			return frei if tz < 0 else Vector2(tz, maxf(frei, 0.0)).length()
		"kondor": return Vector3(dx, ds, d.h - _h).length() - 1.1
	return 99.0

func _pruefe(dt: float) -> void:
	if etappe == F:
		var li := _x + _grenze(_s, _h, -1.0); var re := _grenze(_s, _h, 1.0) - _x; var bo := _h - welt.boden(_s, _x + Kurs.versatz(_s))
		if bo < 0.6 and bo <= minf(li, re): _h += 1.0; _verunglueckt("Bodenkontakt!"); return
		if minf(li, re) < 0.5:
			if _schutz > 0: _x += 0.6 - li if li < re else re - 0.6
			else: _verunglueckt("An die Wand!"); return
		hud.bodenhoehe = bo
	var hoehe := _y - _boden(_s, _x) if etappe != F else 0.0
	for d in _nah:
		var ds: float = d.s - _s; if ds > 40.0: break
		var dx: float = d.x - _x; var k: Node3D = d.knoten
		match d.art:
			"nitro", "ring":
				if d.art == "nitro": k.rotation.y = Kurs.zeit * 2.5
				else: k.rotation.z = Kurs.zeit * 0.8
				if d.weg or absf(ds) > 1.7: continue
				var nah: bool = Vector2(dx, (d.h - _h) if etappe == F else (d.h - hoehe) * 0.6).length() < ([2.0, 1.0, 3.0, 1.5][etappe] if d.art == "nitro" else 3.9)
				if nah:
					d.weg = true; k.visible = false
					if d.art == "nitro": ladung = minf(1.0, ladung + 0.45) if nitro <= 0 else ladung; nitro = minf(NITRO_DAUER, nitro + 0.8) if nitro > 0 else 0.0; _spiele("leben", 1.4)
					else: tempo += 9.0 if d.r > 0.5 else 5.0; ladung = minf(1.0, ladung + (0.16 if d.r > 0.5 else 0.08)); _spiele("tor", 1.7)
			"fels":
				if not d.weg and hoehe < 0.5 + d.r * 0.6 and absf(dx) < d.r * 1.1 + 0.95 and absf(ds) < d.r + 1.7:
					d.weg = true
					if absf(dx) > d.r * 0.6 + 0.75: _gerammt(0.55, -signf(dx))
					else: _verunglueckt("Überschlag!")
					return
			"fass", "kaktus":
				if not d.weg and hoehe < 0.9 and absf(dx) < 1.35 and absf(ds) < 2.0: d.weg = true; _gerammt(0.78 if d.art == "fass" else 0.7, 0.0); d.flug = Vector3(signf(dx) * 5.0 + _vx * 0.4, 8.0, tempo * 1.15); d.netz = k
				if d.has("flug"): var f: Vector3 = d.flug; f.y -= 20.0 * dt; d.flug = f; k.position += Vector3(f.x, f.y, -f.z * 0.6) * dt; k.rotation += Vector3(-7, 2, 3) * dt
			"rampe":
				if not d.weg and not _luft and absf(dx) < 2.6 and ds < 1.5 and ds > -2.0: d.weg = true; _luft = true; _vy = _vg + 5.5 + tempo * 0.10; _spiele("schub", 1.4)
			"brocken":
				if not d.weg and hoehe < d.r * 1.1 and absf(dx) < d.r + 0.24 and absf(ds) < d.r + 0.7: d.weg = true; _verunglueckt("Sturz!"); return
			"stamm":
				if not d.weg and hoehe < 0.36 and absf(ds) < 0.85: d.weg = true; _verunglueckt("Baumstamm!"); return
			"flussfels":
				if not d.weg and hoehe < 0.45 + d.r * 0.65 and absf(dx) < d.r * 1.02 + 0.50 and absf(ds) < d.r * 1.02 + 1.2:
					d.weg = true
					if absf(dx) > d.r * 0.55 + 0.35: _gerammt(0.45, -signf(dx)); _spritz(18)
					else: _verunglueckt("Gekentert!")
					return
			"treibholz":
				d.netz.position.y = Kurs.welle(k.position.x, d.s) + 0.08; d.netz.rotation.x = sin(Kurs.zeit * 1.3 + d.s) * 0.25
				if not d.weg and hoehe < 0.8 and absf(dx) < 2.6 and absf(ds) < 1.6: d.weg = true; _gerammt(0.4, -signf(dx)); _spritz(18)
			"strudel":
				var a := Vector2(dx, ds).length()
				if a < 3.4 and not _luft: _x += signf(dx) * dt * 5.5 * (1.0 - a / 3.6); tempo *= 1.0 - dt * 1.6; _dreh += dt * 4.0 * (1.0 - a / 3.5)
				if a < 1.2 and not d.weg and not _luft: d.weg = true; _verunglueckt("Strudel!"); return
			"welle":
				if not d.weg and not _luft and absf(dx) < 2.5 and absf(ds) < 0.9: d.weg = true; _luft = true; _vy = 7.6; _spritz(20); ladung = minf(1.0, ladung + 0.1)
			"slalom":
				if not d.weg and ds < 0:
					d.weg = true
					if absf(dx) < 1.7: ladung = minf(1.0, ladung + 0.22); tempo += 2.5; _spiele("tor", 1.5); hud.melde("Slalomtor!", Hud.KNOCHEN)
			"kondor":
				d.takt += dt * 5.0; d.x = d.x0 + sin(d.takt * 0.35) * 1.3; d.h = d.h0 + sin(d.takt * 0.5) * 0.8; k.position = Vector3(Kurs.weg(d.s) + d.x, Kurs.glatt(d.s) + d.h, -d.s)
				for i in 2: d.fl[i].rotation.z = (1.0 if i == 0 else -1.0) * (0.15 + 0.35 * sin(d.takt))
		if etappe == F and not d.weg and absf(ds) < 30.0 and d.art in ["nadel", "bruecke", "seil", "tor", "kondor"]:
			if d.art == "tor" and ds < 0: d.weg = true; ladung = minf(1.0, ladung + 0.2); _spiele("tor", 1.2); hud.melde("Durchs Loch!", Hud.KNOCHEN); continue
			if _luftweg(d) < 0.35:
				if _schutz > 0: d.weg = true; continue
				d.weg = true; _verunglueckt({nadel = "Felsnadel!", bruecke = "Felsbrücke!", seil = "Hängebrücke!", tor = "Felswand!", kondor = "Kondor!"}[d.art]); return

func _spritz(n: int) -> void:
	var c: CPUParticles3D = kajak.gischt.duplicate(); c.amount = n; c.one_shot = true; c.explosiveness = 0.9; c.initial_velocity_min = 3.0; c.initial_velocity_max = 7.5; c.emission_box_extents = Vector3(1.0, 0.1, 1.4)
	c.scale_amount_max = 2.4; add_child(c); c.position = Vector3(Kurs.weg(_s) + _x, _y + 0.3, -_s - 0.6); c.emitting = true; c.finished.connect(c.queue_free)

func _ziel() -> void:
	zustand = ENDE; hud.neu(); nitro = 0; wechsel = {}; laeufer.visible = false
	if uebung >= 0: _spiele("leben"); return
	teile[3] = zeit - _summe(3); endplatz = platz; var b: Dictionary = stand.beste.get(rennen, {zeit = 0.0, platz = 9})
	neue_bestzeit = b.zeit <= 0.0 or zeit < b.zeit
	stand.beste[rennen] = {zeit = zeit if neue_bestzeit else b.zeit, platz = mini(b.platz, endplatz)}
	if endplatz <= 3 and stand.frei == rennen + 1 and rennen < 4: stand.frei += 1; freigeschaltet = true
	stand.speichere(); _spiele("leben" if endplatz <= 3 else "ende")

# ---------------------------------------------------------------- Bild
func _setze(dt: float) -> void:
	var st := Kurs.steigung(_s); var gier := -atan(st); var ort := Vector3(Kurs.weg(_s) + _x, _y, -_s); var an: bool = _schutz <= 0 or _unfall > 0 or fmod(_schutz, 0.2) > 0.07 or zustand != RENNEN or not wechsel.is_empty()
	var e := etappe if zustand != START else F; var umstieg: bool = not wechsel.is_empty() and wechsel.phase > 0
	buggy.visible = e == A and (an or umstieg); rad.visible = (e == R and an and not (umstieg and wechsel.art == R)); flieger.visible = (e == F and an and laeufer.visible == false) or (e == R and umstieg); kajak.visible = e == K and an
	flieger._spur.visible = e == F and not umstieg; kielwasser.visible = kajak.visible and not _luft
	match e:
		A:
			var nick := atan((_boden(_s + 1.4, _x) - _boden(_s - 1.4, _x)) / 2.8) if not _luft else clampf((_vy - _vg) * 0.02, -0.25, 0.25) + atan(Kurs.bahnhoehe(_s + 1) - Kurs.bahnhoehe(_s))
			var roll := atan((_boden(_s, _x + 1.0) - _boden(_s, _x - 1.0)) * 0.5); _neig = _neig.lerp(Vector2(nick, roll), 1.0 - exp(-dt * 12.0))
			buggy.position = ort; buggy.rotation = Vector3(_neig.x + (_dreh * 0.6 if _unfall > 0 else 0.0), gier - _vx * 0.022 - _drift, _neig.y + (_dreh if _unfall > 0 else 0.0)); if _unfall > 0: buggy.position.y += 0.7
			buggy.schub = move_toward(buggy.schub, 1.0 if nitro > 0 else 0.0, dt * 5.0); buggy.animiere(dt, tempo, _ein.x, _luft, maxf(0.0, -_ein.y), clampf(tempo / 40.0, 0.0, 1.0) * (2.2 if absf(_x) > 5.8 else 1.0))
		R:
			var nick := atan((Kurs.bahnhoehe(_s + 0.6) - Kurs.bahnhoehe(_s - 0.6)) / 1.2) + (clampf((_vy - _vg) * 0.03, -0.2, 0.22) if _luft else 0.0); if _s > Kurs.RAD_ENDE - 8.5 and not umstieg: nick += 0.20; ort.y += (_s - Kurs.RAD_ENDE + 8.5) * 0.17
			rad.position = ort; rad.rotation = Vector3(nick, gier - _vx * 0.05, -_vx * 0.075 + Kurs.kurve(_s) * tempo * tempo * -0.03 + (_dreh if _unfall > 0 else 0.0)); rad.animiere(dt, tempo, _ein.x, _luft); rad.staub.speed_scale = 1.0
			if umstieg: flieger.position = ort + Vector3(0, 1.0, 0); flieger.rotation = Vector3(0.25 - wechsel.t * 0.4, gier, 0); flieger.scale = Vector3(lerpf(0.45, 1.0, smoothstep(0.1, 0.9, wechsel.t)), 1, 1)
		F:
			var schirm: bool = flieger._schirm.visible; var roll := -_ein.x * 0.85; var nick := atan2(_vh, tempo) - 0.255 + 0.10 * maxf(0.0, _ein.y); flieger.scale = Vector3.ONE
			if _rolle > 0: roll -= _rolle_r * TAU * smoothstep(0.0, 1.0, 1.0 - _rolle)
			if _unfall > 0: roll += _dreh; nick -= 0.5
			flieger.position = ort; flieger.rotation = Vector3(nick, gier - _vx * 0.012, roll) if not schirm else Vector3(0, gier, _ein.x * 0.2)
			flieger.schub = move_toward(flieger.schub, 1.0 if nitro > 0 else 0.0, dt * 5.0); flieger.animiere(dt, tempo, _ein.x, _ein.y); flieger.force_update_transform()
			if flieger.visible and not schirm: flieger.spur(dt, _spurfarbe)
		K:
			var cx := Kurs.weg(_s) + _x; var nick := atan((Kurs.welle(cx, _s + 1.3) - Kurs.welle(cx, _s - 1.3)) / 2.6) if not _luft else clampf(_vy * 0.065, -0.62, 0.4); var roll := atan((Kurs.welle(cx + 0.9, _s) - Kurs.welle(cx - 0.9, _s)) / 1.8) - _vx * 0.045
			_neig = _neig.lerp(Vector2(nick, roll), 1.0 - exp(-dt * 9.0)); if _unfall <= 0: _dreh = lerpf(_dreh, 0.0, 1.0 - exp(-dt * 2.2))
			kajak.position = ort - Vector3(0, 0.10, 0); kajak.rotation = Vector3(_neig.x, gier - _vx * 0.045 + (_dreh if _unfall <= 0 else 0.0), _neig.y + (_dreh * 1.2 if _unfall > 0 else 0.0)); kajak.lenkung = clampf(_vx / 7.0, -1, 1); kajak.schub = move_toward(kajak.schub, 1.0 if nitro > 0 else 0.0, dt * 5.0); kajak.animiere(dt, tempo, _luft)
			var hin := _s - 5.0; kielwasser.position = Vector3(cx + (Kurs.weg(hin) - Kurs.weg(_s)) * 0.9 - _vx * 0.18, Kurs.pegel(hin), -hin); kielwasser.rotation.y = gier * 0.8; kielwasser.material_override.set_shader_parameter("wild", Kurs.wild(hin)); kielwasser.material_override.set_shader_parameter("staerke", clampf(tempo / 14.0, 0.0, 1.0))
	if e != A: buggy.staub.emitting = false
	if e != R: rad.staub.emitting = false
	kajak.gischt.emitting = e == K and not _luft and tempo > 8.0 and kajak.visible

func _klaenge() -> void:
	var lauf := zustand == RENNEN or zustand == ENDE; var e := etappe
	var ziel := {motor = -9.0 if lauf and e == A else -60.0, kies = lerpf(-30.0, -8.0, clampf(tempo / 20.0, 0, 1)) if lauf and e == R and not _luft else -60.0, wind = lerpf(-22.0, -5.0, clampf((tempo - 15.0) / 55.0, 0, 1)) if e == F or e == A else -26.0, fluss = -9.0 if e == K else -24.0 if e == F else -60.0}
	for n in ziel: _klang[n].volume_db = lerpf(_klang[n].volume_db, ziel[n], 0.12)
	_klang.motor.pitch_scale = clampf(0.55 + tempo / 48.0 + (0.12 if _luft else 0.0) + (0.15 if nitro > 0 else 0.0), 0.5, 2.0); _klang.kies.pitch_scale = clampf(0.6 + tempo / 30.0, 0.6, 1.6); _klang.wind.pitch_scale = clampf(0.6 + tempo / 90.0, 0.6, 1.7)

## Kamera: je Etappe Abstand, Höhe und Neigung, sie blendet beim Wechsel weich über
const KAMERA := [[8.3, 3.4, -0.15], [4.6, 2.95, -0.35], [5.4, 3.0, -0.27], [7.2, 4.1, -0.19]]
func _kamera(dt: float) -> void:
	var sofort := dt >= 1.0; _wackeln = maxf(0.0, _wackeln - dt * 2.4); var e := etappe if zustand != START else F
	var g := func(k: float) -> float: return 1.0 if sofort else 1.0 - exp(-dt * k)
	var um: bool = not wechsel.is_empty() and wechsel.phase > 0; var steil := -0.20 if um and wechsel.art == F else 0.0   # Blick auf den Steg
	for i in 3: _kam_p[i] = lerpf(_kam_p[i], KAMERA[e][i] + (steil if i == 2 else 0.0), g.call(2.6))
	_kam_schwenk = lerpf(_kam_schwenk, 0.42 if um and wechsel.art == A else 0.0, g.call(2.4))
	var weit: float = [24.0, 11.0, 34.0, 20.0][e]; _kam_gier = lerpf(_kam_gier, -atan((Kurs.weg(_s + weit) - Kurs.weg(_s)) / weit), g.call([4.2, 5.5, 4.0, 4.5][e]))
	_kam_x = lerpf(_kam_x, _x * [0.88, 0.9, 1.0, 0.82][e], g.call(7.0)); var ziel_y := _y
	if e == A: ziel_y = Kurs.bahnhoehe(_s) + (_y - Kurs.bahnhoehe(_s)) * 0.6
	elif e == K: ziel_y = Kurs.pegel(_s + 2.0) + (_y - Kurs.pegel(_s)) * 0.55
	if _unfall > 0 and _sturz: ziel_y = maxf(_y, _kam_y - 3.0)
	_kam_y = lerpf(_kam_y, ziel_y, g.call([9.0, 14.0, 12.0, 6.0][e])) if absf(_kam_y - ziel_y) < 25.0 else ziel_y
	_kam_nick = lerpf(_kam_nick, clampf(_vh / maxf(tempo, 20.0) * 0.55, -0.32, 0.2) if e == F and not um else 0.0, g.call(3.5))
	_kam_roll = lerpf(_kam_roll, -_ein.x * 0.30 if e == F else clampf(-Kurs.kurve(_s) * tempo * tempo * [0.006, 0.02, 0.0, 0.012][e] - _vx * 0.006, -0.2, 0.2), g.call(4.5))
	var gi := _kam_gier + _kam_schwenk; var fern: float = _kam_p[0] + (2.4 if um else 0.0); var auge := Vector3(Kurs.weg(_s) + _kam_x + sin(gi) * fern, _kam_y + _kam_p[1], -_s + cos(gi) * fern)
	var cs := -auge.z; var wx := Kurs.weg(cs)
	match e:
		A: auge.y = maxf(auge.y, welt.wueste(cs, auge.x - wx) + 1.3)
		R:
			if cs > Kurs.AUTO_ENDE + 2.0: auge.x = clampf(auge.x, wx - 5.0, wx + 1.15)
			else: auge.y = maxf(auge.y, welt.wueste(cs, auge.x - wx) + 1.3)
		F, K:
			var ch := auge.y - Kurs.glatt(cs); var m := Kurs.mitte(cs); auge.x = clampf(auge.x, wx - _grenze(cs, ch, -1.0) + 0.9, wx + _grenze(cs, ch, 1.0) - 0.9); auge.y = maxf(auge.y, Kurs.glatt(cs) + welt.boden(cs, auge.x - m) + 1.0)
	auge += Vector3(sin(Kurs.zeit * 47.0), sin(Kurs.zeit * 39.0 + 1.0), 0) * _wackeln * _wackeln * 0.30
	_fov = lerpf(_fov, [70.0, 72.0, 74.0, 74.0][e] + clampf((tempo / TEMPO[e] - 0.9) * 26.0, -4.0, 16.0), g.call(3.0))
	var ort := Vector3(Kurs.weg(_s) + _x, _y, -_s); var hin := atan2(auge.x - ort.x, auge.z - ort.z); var quer := wrapf(hin - gi, -PI, PI)
	kamera.position = auge; kamera.rotation = Vector3(_kam_p[2] + _kam_nick, gi + quer - clampf(quer, -0.13, 0.13), _kam_roll); kamera.fov = _fov
	var ebene := Kurs.pegel(_s + (45.0 if e == F else 5.0)); RenderingServer.global_shader_parameter_set("wasser_y", ebene if e >= F else -5000.0)
	var p := auge; p.y = 2.0 * ebene - p.y; var kb := kamera.basis; var sp := Vector3(1, -1, 1); spiegelkamera.position = p; spiegelkamera.basis = Basis(kb.x * sp, -kb.y * sp, kb.z * sp); spiegelkamera.fov = _fov

## Spiegelungen kosten Leistung und sind nur nah am Wasser zu sehen
func _spiegelt() -> bool: return STUFEN[_stufe].spiegel > 0 and (etappe >= F or zustand == START)
func _spiegel_schalten() -> void:
	var an := _spiegelt(); var soll := SubViewport.UPDATE_ALWAYS if an else SubViewport.UPDATE_DISABLED
	if spiegelbild.render_target_update_mode != soll: spiegelbild.render_target_update_mode = soll; _mat_wasser.set_shader_parameter("spiegel_an", 1.0 if an else 0.0)

var _licht_takt := 0.0; var _licht_stand := -1.0
func _licht() -> void:
	var e := Kurs.etappe(_s) if zustand != START else Kurs.FLUG; var p: Array = LICHT[rennen]
	var t := smoothstep(0.80, 1.0, inverse_lerp(Kurs.GRENZEN[e], Kurs.GRENZEN[e + 1], _s)) if zustand != START else 0.0
	var i := e * 10
	if is_equal_approx(i + t + rennen * 100, _licht_stand): return   # nur rechnen, wenn sich das Licht wirklich ändert
	_licht_stand = i + t + rennen * 100
	var a: Dictionary = ZEITEN[p[e]]; var b: Dictionary = ZEITEN[p[mini(e + 1, 3)]]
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
	_stufe = [stand.auto_stufe if stand.auto_stufe >= 0 else (1 if mobil() else 0), 3, 0][stand.grafik]
	_setze_stufe(); _bildzeit = -2.5; _bilder = 0

func _setze_stufe() -> void:
	var g: Dictionary = STUFEN[_stufe]
	get_viewport().scaling_3d_scale = g.skala if mobil() else minf(1.0, g.skala + 0.15)
	get_viewport().msaa_3d = Viewport.MSAA_2X if g.msaa else Viewport.MSAA_DISABLED
	umwelt.glow_enabled = g.glanz; sonne.shadow_enabled = g.schatten > 0; welt.VORAUS = g.weit
	if g.schatten > 0:
		RenderingServer.directional_shadow_atlas_set_size(g.schatten, true)
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if _stufe == 0 else RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW)
	sonne.directional_shadow_max_distance = 130.0 if _stufe == 0 else 90.0
	spiegelbild.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _spiegelt() else SubViewport.UPDATE_DISABLED
	_mat_wasser.set_shader_parameter("spiegel_an", 1.0 if _spiegelt() else 0.0)
	for m in [_mat_wasser, welt.mat_fels, welt.mat_stein]: m.set_shader_parameter("leicht", g.leicht)
	_groesse()

func _leistung(dt: float) -> void:
	if stand.grafik != 0 or not (zustand in [START, RENNEN]) or hud.blende > 0: return   # möglichst schon auf dem Startbild einpendeln
	_bildzeit += dt; _bilder += 1
	if _bildzeit < 0.0: _bilder = 0
	if _bildzeit < 1.6: return
	var fps := _bilder / _bildzeit; _bildzeit = -0.6; _bilder = 0
	if fps < 50.0 and _stufe < STUFEN.size() - 1:
		_stufe = mini(_stufe + (2 if fps < 30.0 else 1), STUFEN.size() - 1); _setze_stufe(); stand.auto_stufe = _stufe; stand.speichere()


## Zeigt beim Start jedes Hindernis kurz hinter einer Blende, damit die Shader nicht erst im Rennen übersetzt werden.
func _warmlauf() -> void:
	hud.blende = 1.0; var i := 0
	for art in ["fels", "fass", "kaktus", "rampe", "nitro", "stamm", "schild", "ring", "tor", "nadel", "bruecke", "seil", "kondor", "flussfels", "treibholz", "strudel", "welle", "slalom"]:
		_baue_ding({art = art, s = _s + 40.0 + i * 2.0, x = (i % 5 - 2) * 4.0, h = 28.0 + (i % 3) * 5.0, r = Plan.TOR_RADIUS[0] if art == "tor" else 1.0, weg = false, takt = 0.0}); i += 1
	for q in [buggy, rad, kajak]: q.position = flieger.position + Vector3(0, -3, -12)
	buggy.visible = true; rad.visible = true; kajak.visible = true
	for j in 4: await get_tree().process_frame
	if zustand == START: _zurueck(0)
	hud.blende_aus = true
