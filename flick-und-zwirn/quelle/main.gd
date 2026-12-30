extends Node3D
# Spielablauf, Bewegung, Online-Abgleich. Beim Onlinespiel rechnet der Gastgeber den Weltzustand.
const TEMPO := 4.3
var sim: Sim
var ansicht: Ansicht
var anzeige: Anzeige
var kamera := Camera3D.new()
var licht: DirectionalLight3D
var umgebung: Environment
var stand := {"weit": 0, "knopf": {}, "rolle": 0, "ton": true, "hilfe": true}
var ich := 0
var ton_an := true
var modus := ""            # "", "ki", "host", "gast"
var laeuft := false
var gewonnen := false
var lauf := 0              # Startnummer, damit der Gast Neustarts erkennt
var zeit := 0.0
var stern := false
var pos := [Vector2.ZERO, Vector2.ZERO]
var ziel := Vector2.ZERO   # zuletzt gemeldeter Ort des Freundes
var blick := [Vector2(0, 1), Vector2(0, 1)]
var tempo := [0.0, 0.0]
var sicher := [0, 0]
var maske := 0
var ki: KI
var auto: KI                # nur fuer Tests: spielt auch die eigene Rolle
var auto_an := false
var schieb := [0.0, 0.0]
var blase := [0.0, 0.0]
var blase_art := [-1, -1]
var fallen_zeit := 0.0
var tipp_zeit := 0.0
var tipp_planer: Planer
var sende := 0.0
var fz: JavaScriptObject
var toene := {}
var musik := AudioStreamPlayer.new()
var musik_nr := -1
var spieler: Array[AudioStreamPlayer] = []
var hoch := true             # Hochformat: Kamera schaut entlang des Levels nach oben
var kam_ort := 0.0
var kam_flug := 0.0
var kam_wackel := 0.0
var tempo_v := Vector2.ZERO  # weiches Anlaufen und Abbremsen
var berater: KI              # plant im Onlinespiel die Schritt-fuer-Schritt-Hilfe
var stillstand := 0.0

func _ready() -> void:
	randomize()
	if OS.has_feature("web"): fz = JavaScriptBridge.get_interface("FZ")
	var roh := ""
	if fz: roh = str(fz.laden())
	elif FileAccess.file_exists("user://flick-und-zwirn.json"): roh = FileAccess.get_file_as_string("user://flick-und-zwirn.json")
	var d = JSON.parse_string(roh) if roh != "" else null
	if d is Dictionary:
		stand.weit = clampi(int(d.get("weit", 0)), 0, Levels.ALLE.size() - 1)
		if d.get("knopf") is Dictionary: stand.knopf = d.knopf
		stand.rolle = clampi(int(d.get("rolle", 0)), 0, 1)
		stand.ton = bool(d.get("ton", true))
		stand.hilfe = bool(d.get("hilfe", true))
	ich = stand.rolle
	ton_an = stand.ton
	var li := Spiellicht.setze(self, Color.BLACK, false)
	umgebung = li[0]
	licht = li[1]
	kamera.fov = 30
	add_child(kamera)
	add_child(musik)
	musik.volume_db = -15
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		p.volume_db = -7
		spieler.append(p)
	for n in ["an", "faden", "knopf", "sieg", "aua", "funk", "wachs", "klick", "schub", "schritt"]: toene[n] = load("res://ton/%s.wav" % n)
	anzeige = Anzeige.new(self)
	add_child(anzeige)
	get_viewport().size_changed.connect(_groesse)
	schau_level()
	_groesse()
	anzeige.ordne(hoch)
	anzeige.start_menue()
	var args := OS.get_cmdline_user_args()
	if fz and str(fz.param("auto")) == "1" or "auto" in args:
		auto_an = true
		stand.weit = 14
	if fz and str(fz.raum()) != "":
		modus = "gast"
		fz.beitreten(str(fz.raum()))
	if fz and str(fz.param("level")) != "": # Direktsprung zum Ausprobieren
		modus = "ki"
		ich = clampi(int(str(fz.param("rolle"))), 0, 1)
		waehle(clampi(int(str(fz.param("level"))), 0, Levels.ALLE.size() - 1))
	for a in args:
		if a.begins_with("level="):
			auto_an = true
			modus = "ki"
			chaos = "chaos" in args
			for b in args: if b.begins_with("rolle="): ich = int(b.substr(6))
			waehle(int(a.substr(6)))

# --- Ton ---
func ton(n: String, laut := -7.0) -> void:
	if not ton_an: return
	for p in spieler:
		if not p.playing:
			p.stream = toene[n]
			p.volume_db = laut
			p.play()
			return

func ton_um() -> void:
	ton_an = not ton_an
	musik.stream_paused = not ton_an
	if ton_an and not musik.playing: musik.play()
	sichere()

func _musik(n: int) -> void:
	if n == musik_nr: return
	musik_nr = n
	var s: AudioStreamOggVorbis = load("res://ton/musik%d.ogg" % n)
	s.loop = true
	musik.stream = s
	if ton_an: musik.play()

func sichere() -> void:
	stand.rolle = ich if modus != "gast" else stand.rolle
	stand.ton = ton_an
	if auto_an: return
	var s := JSON.stringify(stand)
	if fz: fz.sichern(s)
	else:
		var f := FileAccess.open("user://flick-und-zwirn.json", FileAccess.WRITE)
		if f: f.store_string(s)

# --- Menue und Ablauf ---
func schau_level() -> void: # Hintergrund fürs Startmenü
	_level(0, [])
	laeuft = false

func mit_ki() -> void:
	modus = "ki"
	anzeige.level_menue()

func raum_oeffnen() -> void:
	if fz == null: return
	modus = "host"
	fz.host()

func raum_betreten() -> void:
	if fz == null: return
	modus = "gast"
	fz.frage()

func raus() -> void:
	if modus in ["host", "gast"] and fz: fz.schluss()
	modus = ""
	laeuft = false
	gewonnen = false
	ich = stand.rolle
	schau_level()
	anzeige.start_menue()

func zum_menue() -> void:
	if modus == "gast":
		raus()
		return
	laeuft = false
	gewonnen = false
	anzeige.level_menue()
	_sende_stand()

func waehle(n: int) -> void:
	lauf += 1
	_level(n, [])
	_sende_stand()

func weiter() -> void:
	if modus == "gast": _sende({"t": "weiter"})
	elif sim.nr + 1 < Levels.ALLE.size(): waehle(sim.nr + 1)

func neustart() -> void:
	if modus == "gast": _sende({"t": "neu"})
	else: waehle(sim.nr)

func ki_uebernimmt() -> void:
	if fz: fz.schluss()
	modus = "ki"
	anzeige.banner.visible = false
	ki = KI.new(self, 1 - ich)
	ziel = pos[1 - ich]
	if not laeuft and not gewonnen: anzeige.level_menue()

func _level(n: int, folge: Array) -> void:
	sim = Sim.new()
	sim.setup(n, folge)
	if ansicht: ansicht.queue_free()
	ansicht = Ansicht.new(sim, ich)
	add_child(ansicht)
	for r in 2:
		pos[r] = _mitte(sim.start[r])
		sicher[r] = sim.start[r]
		blick[r] = Vector2(0, 1)
		blase[r] = 0.0
		schieb[r] = 0.0
	ziel = pos[1 - ich]
	zeit = 0
	stern = false
	gewonnen = false
	laeuft = true
	tipp_planer = null
	tipp_zeit = 0
	fallen_zeit = 0
	ki = KI.new(self, 1 - ich) if modus == "ki" else null
	auto = KI.new(self, ich) if auto_an else null
	berater = null
	if modus in ["host", "gast"]:
		berater = KI.new(self, ich)
		berater.nur_plan = true
	tempo_v = Vector2.ZERO
	stillstand = 0
	umgebung.background_color = Color(ansicht.F.tief).darkened(0.45)
	var dunkel := n / 3 == 1
	licht.light_energy = 0.26 if dunkel else 0.42
	umgebung.ambient_light_energy = 0.28 if dunkel else 0.3
	_musik(n / 3)
	anzeige.banner.visible = false
	for r in 2: blick[r] = _von_schirm(Vector2(0, 1))
	ansicht.fallen.visible = ich == 1
	kam_flug = 1.0
	_ausrichten()
	_kamera(0)
	if modus == "" : return
	anzeige._karte_weg()
	anzeige.im_spiel(n)
	if n % 3 == 0 and stand.hilfe and not auto_an: anzeige.erklaere(n / 3, func(): kam_flug = 1.0)

func _groesse() -> void:
	var g := Vector2(get_window().size)
	hoch = g.y >= g.x
	var soll := Vector2i(720, 1280) if hoch else Vector2i(1280, 720)
	if get_window().content_scale_size != soll: get_window().content_scale_size = soll
	_ausrichten()
	anzeige.ordne(hoch)

func _ausrichten() -> void:
	if ansicht: ansicht.dreh(-PI / 2 if hoch else 0.0)
	licht.rotation_degrees.y = 34 - (90 if hoch else 0)

# Bildschirmrichtung (y nach unten) in Weltrichtung umrechnen
func _von_schirm(v: Vector2) -> Vector2: return Vector2(-v.y, v.x) if hoch else v

func _kamera(dt: float) -> void:
	if sim == null: return
	var g := get_viewport().get_visible_rect().size
	var tv := tan(deg_to_rad(kamera.fov / 2))
	var th := tv * g.x / maxf(1, g.y)
	var neig := deg_to_rad(63 if hoch else 60)
	var quer: float = sim.h if hoch else sim.w
	var tief: float = sim.w if hoch else sim.h
	var nah := minf(tief / 2, 6.0) * cos(neig)
	var dist := (maxf(quer, 6.6) / 2 - 0.15) / th + nah
	if not hoch: dist = maxf(dist, (tief / 2 + 0.6) * sin(neig) / (tv * 0.8))
	var sicht := dist * tv / sin(neig)
	var unten := tief / 2 - sicht * (0.62 if hoch else 0.9)
	var oben := tief / 2 - sicht * (0.60 if hoch else 0.72)
	var ort := func(p: Vector2) -> float: return p.x - sim.w / 2.0 if hoch else sim.h / 2.0 - p.y
	var ziel_ort: float = (oben - unten) / 2
	if unten + oben > 0:
		ziel_ort = clampf(ort.call(pos[ich]) * 0.8 + ort.call(pos[1 - ich]) * 0.2, -unten, oben)
	if not laeuft and modus == "": ziel_ort = -unten * 0.4
	if anzeige.karte_welt < 0: kam_flug = maxf(0, kam_flug - dt / 2.2)
	if dt == 0: kam_ort = maxf(oben, ziel_ort)
	elif kam_flug > 0.75 and modus != "": kam_ort = lerpf(kam_ort, maxf(oben, ziel_ort), 1 - exp(-dt * 6))
	else: kam_ort = lerpf(kam_ort, ziel_ort, 1 - exp(-dt * (2.6 if kam_flug > 0 else 5.0)))
	kam_wackel = maxf(0, kam_wackel - dt * 3)
	var m := Vector3(sim.w / 2.0, 0, sim.h / 2.0) + (Vector3(kam_ort, 0, 0) if hoch else Vector3(0, 0, -kam_ort))
	m += Vector3(sin(zeit * 71), 0, cos(zeit * 83)) * kam_wackel * 0.12
	var weg := Vector3(-cos(neig), sin(neig), 0) if hoch else Vector3(0, sin(neig), cos(neig))
	kamera.look_at_from_position(m + weg * dist, m)

func _mitte(c: int) -> Vector2: return Vector2(c % sim.w + 0.5, c / sim.w + 0.5)
func zelle(r: int) -> int: return int(floor(pos[r].y)) * sim.w + int(floor(pos[r].x))

# --- Eingabe ---
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and e.pressed and ton_an and not musik.playing: musik.play()
	anzeige.eingabe(e)
	if e is InputEventKey and e.pressed and not e.echo and laeuft:
		if e.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_E]: tat()
		elif e.physical_keycode == KEY_H: tipp()

func _unhandled_key_input(e: InputEvent) -> void:
	if auto_an and gewonnen and e.pressed and e.physical_keycode == KEY_N: weiter()

func _wunsch() -> Vector2:
	var v := anzeige.stick
	var k := Vector2(int(_taste(KEY_D, KEY_RIGHT)) - int(_taste(KEY_A, KEY_LEFT)), int(_taste(KEY_S, KEY_DOWN)) - int(_taste(KEY_W, KEY_UP)))
	return _von_schirm(k.normalized() if k != Vector2.ZERO else v)

func _taste(a: Key, b: Key) -> bool: return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)

# Naechstes benutzbares Objekt in Reichweite
func _nah(r: int) -> int:
	var best := -1
	var weit := 1.3
	for i in sim.objs.size():
		if sim.objs[i].k in ["plate", "door", "crate"] or sim.use(r, i, sim.st).is_empty(): continue
		for c in sim.objs[i].cells[r]:
			var d: float = pos[r].distance_to(_mitte(c))
			if d < weit:
				weit = d
				best = i
	return best

func _tat_text() -> String:
	var i := _nah(ich)
	if i >= 0: return Worte.tat(sim, i).replace(" ", "\n")
	if sim.size_slot >= 0: return "Größe\ntauschen"
	if sim.lv.get("funk", false) and (ich == 1 or sim.seq_slot >= 0 and sim.st[sim.seq_slot] < sim.seq.size()): return "Funken"
	return ""

# Steht hier etwas, das nur der andere kann?
func _nur_er() -> String:
	for i in sim.objs.size():
		if sim.objs[i].k in ["plate", "door", "crate"] or sim.use(1 - ich, i, sim.st).is_empty() or not sim.use(ich, i, sim.st).is_empty(): continue
		for c in sim.objs[i].cells[ich]:
			if pos[ich].distance_to(_mitte(c)) < 1.2: return "Das kann\nnur %s" % Worte.NAME[1 - ich]
	return ""

func tat() -> void:
	if not laeuft or anzeige.karte_welt >= 0 or not anzeige.spiel.visible: return
	var i := _nah(ich)
	if i >= 0: benutze(ich, i)
	elif sim.size_slot >= 0: tausche(ich)
	elif sim.lv.get("funk", false): funke(ich)

func benutze(r: int, i: int) -> void:
	ansicht.figuren[r].huepf = 1.0
	if modus == "gast": _sende({"t": "use", "i": i})
	else: _setze(sim.use(r, i, sim.st))

func tausche(r: int) -> void:
	if modus == "gast": _sende({"t": "swap"})
	else:
		var t := sim.swap(sim.st, zelle(0), zelle(1))
		if t.is_empty() and r == ich: anzeige.sag("Im Spalt oder Tunnel könnt ihr nicht tauschen.", 3)
		_setze(t)

func funke(r: int) -> void:
	if r == 0:
		if sim.seq_slot < 0 or sim.st[sim.seq_slot] >= sim.seq.size(): return
		blase_art[0] = sim.seq[sim.st[sim.seq_slot]]
		blase[0] = 3.5
	else:
		fallen_zeit = 4.0
		blase_art[1] = -1
	if r == ich:
		ton("funk")
		if modus in ["host", "gast"]: _sende({"t": "funk"})

func _setze(t: Array) -> void:
	if t.is_empty() or t == sim.st: return
	var alt := sim.st
	sim.st = t
	for i in sim.objs.size():
		var o := sim.objs[i]
		if o.slot >= 0 and alt[o.slot] != t[o.slot]: ton({"thread": "faden", "crate": "schub", "soil": "wachs"}.get(o.k, "an"))
	if sim.size_slot >= 0 and alt[sim.size_slot] != t[sim.size_slot]: ton("wachs")
	if sim.seq_slot >= 0 and alt[sim.seq_slot] != t[sim.seq_slot]: ton("an" if t[sim.seq_slot] > alt[sim.seq_slot] else "aua")
	ansicht.pfeil.visible = false
	if modus == "host": _sende_stand()

# --- Tipp ---
func tipp() -> void:
	if not laeuft or tipp_planer: return
	tipp_planer = Planer.new()
	tipp_planer.begin(sim, zelle(0), zelle(1), ich)

func _tipp_fertig() -> void:
	var p := tipp_planer
	tipp_planer = null
	if p.sim != sim: return
	if not p.found or p.plan.is_empty():
		anzeige.sag("So geht es nicht mehr weiter. Startet das Level neu.", 6)
		return
	var s: Dictionary = p.plan[0]
	var wer: String = "" if s.r == ich else "%s ist dran. " % Worte.NAME[s.r]
	anzeige.sag(wer + Worte.schritt(sim, s, ich), 7)
	_pfeil(s)
	tipp_zeit = 7

func _pfeil(s: Dictionary) -> void:
	var c: int = s.c
	var geheim := false
	if s.t == "use":
		var o := sim.objs[s.i]
		geheim = o.k == "key" and ich == 1
		for q in o.cells[ich]: if absi(q - int(s.c)) in [0, 1, sim.w]: c = q
	elif s.t == "push": c = s.c + s.d.y * sim.w + s.d.x
	var m := _mitte(c)
	ansicht.pfeil.position.x = m.x
	ansicht.pfeil.position.z = m.y
	ansicht.pfeil.visible = not geheim and s.t != "swap"

# Schritt-fuer-Schritt-Hilfe im ersten Level jeder Welt
func _hilfe(dt: float) -> void:
	if berater: berater.tick(dt)
	var fuehre: bool = stand.hilfe and sim.nr % 3 == 0
	var k: KI = ki if modus == "ki" else berater
	if fuehre and k and not k.plan.is_empty():
		var s: Dictionary = k.plan[0]
		anzeige.zeig_aufgabe(s.r, Worte.schritt(sim, s, ich))
		if tipp_zeit <= 0:
			if s.r == ich: _pfeil(s)
			else: ansicht.pfeil.visible = false
		return
	if tipp_zeit <= 0: ansicht.pfeil.visible = false
	if fuehre and k: return
	anzeige.zeig_aufgabe(-1, sim.lv.tip[ich] if zeit < 12 else "")

# --- Bewegung ---
func _frei(r: int, p: Vector2, rad: float, m: int) -> bool:
	var hier := zelle(r)
	for e in [Vector2(rad, rad), Vector2(-rad, rad), Vector2(rad, -rad), Vector2(-rad, -rad)]:
		var q: Vector2 = p + e
		var c := int(floor(q.y)) * sim.w + int(floor(q.x))
		if c != hier and not sim.can(r, c, sim.st, m):
			# Ragt die Figur schon hinein (Tür ging zu), darf sie heraus, aber nicht tiefer hinein
			var alt: Vector2 = pos[r]
			var k := Vector2(c % sim.w + 0.5, c / sim.w + 0.5)
			var drin: bool = absf(alt.x - k.x) < 0.5 + rad and absf(alt.y - k.y) < 0.5 + rad
			if not drin or p.distance_squared_to(k) <= alt.distance_squared_to(k): return false
	return true

func _weich(dt: float) -> Vector2:
	var w := _wunsch() if anzeige.karte_welt < 0 and anzeige.spiel.visible else Vector2.ZERO
	tempo_v = tempo_v.move_toward(w, dt * (9.0 if w != Vector2.ZERO else 13.0))
	return tempo_v

func _laufe(r: int, v: Vector2, dt: float) -> void:
	tempo[r] = v.length()
	if v.length() < 0.05:
		schieb[r] = 0.0
		return
	blick[r] = v
	var rad := 0.27
	var d := v * TEMPO * dt
	var p: Vector2 = pos[r]
	var frei := false
	if absf(d.x) > 0.0001 and _frei(r, p + Vector2(d.x, 0), rad, maske):
		p.x += d.x
		frei = true
	if absf(d.y) > 0.0001 and _frei(r, p + Vector2(0, d.y), rad, maske):
		p.y += d.y
		frei = true
	var haupt := Vector2i(signi(int(signf(v.x))), 0) if absf(v.x) > absf(v.y) else Vector2i(0, signi(int(signf(v.y))))
	var vor := zelle(r) + haupt.y * sim.w + haupt.x
	if p.distance_to(pos[r]) < d.length() * 0.5:
		# an Kanten in die schmale Öffnung hineinrutschen
		if sim.can(r, vor, sim.st, maske):
			var mitte := _mitte(zelle(r))
			var ab := Vector2(0, mitte.y - p.y) if haupt.x != 0 else Vector2(mitte.x - p.x, 0)
			p += ab.limit_length(TEMPO * dt * 0.8)
		elif sim.crate_at(vor, sim.st) >= 0:
			schieb[r] += dt
			if schieb[r] > 0.28:
				schieb[r] = 0.0
				if modus == "gast": _sende({"t": "push", "c": vor, "x": haupt.x, "y": haupt.y})
				else: _schiebe(r, vor, haupt)
	else: schieb[r] = 0.0
	pos[r] = p

func _schiebe(r: int, c: int, d: Vector2i) -> void:
	if sim.id(sim.xy(c) + d) == zelle(1 - r): return
	_setze(sim.push(r, c, d, sim.st))

# Steht die Figur noch auf festem Grund?
func _grund(r: int) -> void:
	var c := zelle(r)
	var b: String = sim.base[r][c]
	if b == "x":
		if pos[r].distance_to(_mitte(c)) < 0.42: _zurueck(r, sim.start[r])
		return
	if sim.can(r, c, sim.st, maske):
		if sim.static_cell(r, c): sicher[r] = c
	elif b in [" ", "+", "-", "o"]: _zurueck(r, sicher[r])

func _zurueck(r: int, c: int) -> void:
	pos[r] = _mitte(c)
	ansicht.figuren[r].huepf = 1.0
	ansicht.funken(Vector3(pos[r].x, 0.3, pos[r].y), Color("fff6e6"), 16)
	if r == ich: kam_wackel = 1.0
	tempo_v = Vector2.ZERO
	ton("aua")

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_netz(dt)
	if sim == null: return
	var pause: bool = modus == "ki" and (anzeige.karte_welt >= 0 or not anzeige.spiel.visible)
	if laeuft and not pause:
		zeit += dt
		var er := 1 - ich
		maske = sim.pressed(sim.st, zelle(0), zelle(1))
		_laufe(ich, _chaos(dt) if chaos and zeit < 20 else (auto.tick(dt) if auto else _weich(dt)), dt)
		_grund(ich)
		if modus == "ki":
			_laufe(er, ki.tick(dt), dt)
			_grund(er)
			if ki.ratlos and not ki.laeuft and anzeige.meldung_zeit <= 0: anzeige.sag("Hm, so kommen wir nicht mehr weiter. Neustart?", 5)
			if ki.dran > 22 and not auto:
				ki.dran = 0
				tipp()
		else:
			var d := ziel - (pos[er] as Vector2)
			tempo[er] = 1.0 if d.length() > 0.06 else 0.0
			pos[er] = ziel if d.length() > 2.5 else pos[er] + d * (1 - exp(-dt * 14))
		if tipp_planer:
			tipp_planer.work(3000)
			if tipp_planer.done: _tipp_fertig()
		tipp_zeit -= dt
		_hilfe(dt)
		fallen_zeit -= dt
		for r in 2: blase[r] -= dt
		ansicht.fallen.visible = ich == 1 or fallen_zeit > 0
		if not stern and sim.star >= 0 and (zelle(ich) == sim.star or modus == "ki" and zelle(er) == sim.star):
			_stern()
			if modus in ["host", "gast"]: _sende({"t": "stern"})
		var tt := _tat_text()
		var nur := _nur_er() if _nah(ich) < 0 else ""
		if nur != "": tt = nur
		anzeige.knopf_tat.text = tt
		anzeige.knopf_tat.disabled = nur != "" and sim.size_slot < 0
		anzeige.knopf_tat.visible = tt != ""
		var nah := _nah(ich)
		ansicht.zeig_vorschau(nah, sim.use(ich, nah, sim.st) if nah >= 0 else [])
		if ansicht.figuren[ich].schritt: ton("schritt", -20.0)
		if modus != "gast" and sim.base[0][zelle(0)] == "Z" and sim.base[1][zelle(1)] == "Z": _sieg()
	else: tempo = [0.0, 0.0]
	_kamera(dt)
	ansicht.zeichne(pos, blick, tempo, maske, dt)
	if auto_an: _pruefstand()

func _stern() -> void:
	stern = true
	ansicht.stern.visible = false
	ansicht.funken(ansicht.stern.position, Color("ffcc33"), 30)
	ton("knopf")

func _sieg() -> void:
	if gewonnen: return
	gewonnen = true
	laeuft = false
	for f in ansicht.figuren:
		f.huepf = 1.0
		ansicht.funken(f.position + Vector3(0, 1, 0), Color("ffd25e"), 30)
	ton("sieg")
	if stern: stand.knopf[str(sim.nr)] = true
	stand.weit = maxi(int(stand.weit), mini(sim.nr + 1, Levels.ALLE.size() - 1))
	sichere()
	_sende_stand()
	anzeige.sieg(sim.nr, zeit, stern, modus != "gast")

# --- Online ---
func _sende(d: Dictionary) -> void:
	if fz: fz.send(JSON.stringify(d))

func _sende_stand() -> void:
	if modus != "host": return
	var p: Vector2 = pos[ich]
	_sende({"t": "s", "n": sim.nr if laeuft or gewonnen else -1, "l": lauf, "r": ich, "w": gewonnen, "z": zeit, "k": stern,
		"s": sim.st, "q": sim.seq, "x": snappedf(p.x, 0.01), "y": snappedf(p.y, 0.01), "bx": snappedf(blick[ich].x, 0.1), "by": snappedf(blick[ich].y, 0.1)})

func _netz(dt: float) -> void:
	if fz == null or not modus in ["host", "gast"]: return
	var roh := str(fz.hol())
	if roh != "":
		var l = JSON.parse_string(roh)
		if l is Array:
			for m in l: if m is Dictionary: _post(m)
	if not modus in ["host", "gast"]: return
	sende -= dt
	if sende <= 0:
		sende = 0.06 if laeuft else 0.5
		if modus == "host": _sende_stand()
		else:
			var p: Vector2 = pos[ich]
			_sende({"t": "p", "l": lauf, "x": snappedf(p.x, 0.01), "y": snappedf(p.y, 0.01), "bx": snappedf(blick[ich].x, 0.1), "by": snappedf(blick[ich].y, 0.1)})
	var still := float(fz.stille())
	if laeuft:
		anzeige.banner.visible = still > 4
		anzeige.banner_text.text = "Dein Freund ist gerade weg.\nIch verbinde euch neu …"

func _zahl(m: Dictionary, k: String) -> float:
	var v = m.get(k, 0)
	return clampf(float(v), -1, 40) if v is float or v is int else 0.0

func _ort(m: Dictionary) -> void:
	ziel = Vector2(clampf(_zahl(m, "x"), 0.5, sim.w - 0.5), clampf(_zahl(m, "y"), 0.5, sim.h - 0.5))
	blick[1 - ich] = Vector2(_zahl(m, "bx"), _zahl(m, "by"))

func _post(m: Dictionary) -> void:
	var er := 1 - ich
	match str(m.get("t", "")):
		"_auf":
			ton("knopf")
			if modus == "host":
				if not laeuft and not gewonnen: anzeige.level_menue()
				_sende_stand()
			elif not laeuft: anzeige.warte_menue()
		"_abbruch":
			modus = ""
			laeuft = false
			ich = stand.rolle
			schau_level()
			anzeige.start_menue()
		"s": if modus == "gast": _stand_vom_host(m)
		"p": if modus == "host" and m.get("l") is float and int(m.l) == lauf: _ort(m)
		"use":
			var i := int(_zahl(m, "i"))
			if modus == "host" and laeuft and i >= 0 and i < sim.objs.size():
				ansicht.figuren[er].huepf = 1.0
				for c in sim.objs[i].cells[er]:
					if ziel.distance_to(_mitte(c)) < 2.2:
						_setze(sim.use(er, i, sim.st))
						break
		"swap": if modus == "host" and laeuft: tausche(er)
		"push":
			var c := int(m.get("c", -1)) if m.get("c") is float else -1
			var d := Vector2i(int(_zahl(m, "x")), int(_zahl(m, "y")))
			if modus == "host" and laeuft and d in Sim.DIRS and c >= 0 and c < sim.n: _schiebe(er, c, d)
		"funk": if laeuft: funke(er)
		"stern": if laeuft and not stern: _stern()
		"weiter": if modus == "host" and gewonnen: weiter()
		"neu": if modus == "host" and (laeuft or gewonnen): neustart()

func _stand_vom_host(m: Dictionary) -> void:
	var n := int(_zahl(m, "n"))
	if n < 0 or n >= Levels.ALLE.size():
		if laeuft or gewonnen or not anzeige.menue.visible:
			laeuft = false
			gewonnen = false
			lauf = 0
			anzeige.warte_menue()
		return
	var l := int(m.get("l", 0))
	var rolle := 1 - clampi(int(_zahl(m, "r")), 0, 1)
	if not m.get("s") is Array or not m.get("q") is Array: return
	if l != lauf or n != sim.nr or rolle != ich or not (laeuft or gewonnen):
		lauf = l
		ich = rolle
		var folge: Array = m.q.map(func(v): return clampi(int(v), 0, 3))
		_level(n, folge)
	if m.s.size() == sim.st.size(): _setze(m.s.map(func(v): return clampi(int(v), 0, sim.n * 2 - 1)))
	_ort(m)
	if m.get("k") == true and not stern: _stern()
	if m.get("w") == true and not gewonnen:
		zeit = float(m.get("z", 0)) if m.get("z") is float else zeit
		_sieg()

# --- Testhilfe: ?auto=1 laesst beide Rollen von der KI spielen ---
var pz := 0.0
var chaos := false
var cv := Vector2.ZERO
func _chaos(dt: float) -> Vector2:
	if randf() < dt * 1.5: cv = Vector2.from_angle(randf() * TAU) if randf() < 0.85 else Vector2.ZERO
	if randf() < dt * 0.8: tat()
	return cv
func _pruefstand() -> void:
	pz += get_process_delta_time()
	if pz < 0.3: return
	pz = 0
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.FZ_STAND=%s" % JSON.stringify(JSON.stringify({"m": modus, "n": sim.nr, "l": laeuft, "w": gewonnen, "ich": ich, "z": zeit, "s": sim.st, "p": [pos[0].x, pos[0].y, pos[1].x, pos[1].y]})))
	elif gewonnen:
		print("GESCHAFFT %d in %.1fs" % [sim.nr, zeit])
		get_tree().quit()
	elif zeit > 90:
		print("HAENGT %d st=%s pos=%s plan=%s | %s" % [sim.nr, sim.st, pos, ki.plan.slice(0, 2), auto.plan.slice(0, 2)])
		get_tree().quit()
