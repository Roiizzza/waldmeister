extends Node3D
## Ablauf, Kamera, Ton, Speichern.

const DATEI := "user://almbauer-stand.cfg"

var zustand := "titel"
var zurueck_zu := "titel"
var a: Alm
var welt: Welt
var kamera: Camera3D
var hud: Hud
var ton: Ton
var hoch := true
var hat_stand := false
var testlauf := false
var zeit := 0.0
var _speicher_in := 8.0
var _fps_zeit := 0.0
var _fps_bilder := 0
var _auto: Variant = null        # Test-Bauer für die Probe im Browser

func _ready() -> void:
	DisplayServer.window_set_title("Almbauer")
	var c := ConfigFile.new()
	var ton_an := true
	a = Alm.new()
	if c.load(DATEI) == OK:
		hoch = c.get_value("s", "hoch", true)
		ton_an = c.get_value("s", "ton", true)
		var stand: Variant = c.get_value("s", "stand", null)
		if stand is Dictionary:
			a.lade(stand)
			hat_stand = true
	ton = Ton.new()
	add_child(ton)
	ton.an = ton_an
	kamera = Camera3D.new()
	kamera.far = 900.0
	kamera.fov = 52.0
	add_child(kamera)
	var ebene := CanvasLayer.new()
	add_child(ebene)
	hud = Hud.new()
	hud.spiel = self
	hud.knopf.connect(_knopf)
	ebene.add_child(hud)
	baue_welt()

func baue_welt() -> void:
	if welt:
		welt.free()
	welt = Welt.new()
	welt.kamera = kamera
	add_child(welt)
	_grafik()
	welt.baue(a, hoch)
	_kamera(100.0)

func _grafik() -> void:
	get_viewport().scaling_3d_scale = 1.0 if hoch else 0.65
	get_viewport().msaa_3d = Viewport.MSAA_2X if hoch else Viewport.MSAA_DISABLED

func speichere() -> void:
	if testlauf:
		return
	var c := ConfigFile.new()
	c.set_value("s", "hoch", hoch)
	c.set_value("s", "ton", ton.an)
	if hat_stand:
		c.set_value("s", "stand", a.stand())
	c.save(DATEI)

func neues_spiel() -> void:
	a = Alm.new(int(Time.get_unix_time_from_system()) % 100000)
	hat_stand = true
	baue_welt()
	zustand = "spiel"
	hud.meldungen.clear()
	hud.melde("Grüß dich auf der Alm!")
	hud.melde("Links steuern, rechts arbeiten")
	speichere()

func _knopf(n: String) -> void:
	ton.spiele("plopp", -8.0)
	if n.begins_with("kauf:"):
		a.kaufe(n.substr(5))
		_ereignisse()
		speichere()
		return
	match n:
		"weiter_stand":
			zustand = "spiel"
		"neu":
			if hat_stand:
				zustand = "neu_frage"
			else:
				neues_spiel()
		"neu_ja":
			neues_spiel()
		"titel":
			zustand = "titel"
			speichere()
		"hilfe":
			zurueck_zu = zustand
			zustand = "hilfe"
		"zurueck":
			zustand = zurueck_zu
		"pause":
			zustand = "pause"
			speichere()
		"spiel":
			zustand = "spiel"
		"buch":
			zustand = "buch"
		"ton":
			ton.an = not ton.an
			speichere()
		"grafik":
			hoch = not hoch
			baue_welt()
			speichere()
	hud.loslassen()

func _ereignisse() -> void:
	for ev in a.ereignisse:
		match ev[0]:
			"text", "kaese", "milch":
				hud.melde(ev[1])
				if ev[0] == "kaese":
					ton.spiele("plopp", -6.0)
				elif ev[0] == "milch":
					ton.spiele("plopp", -4.0)
			"zeit":
				hud.ansage(ev[1])
				ton.spiele("fanfare", -8.0)
			"morgen":
				hud.ansage(ev[1])
				ton.spiele("muh", -10.0)
			"auftrag":
				hud.ansage(ev[1])
				ton.spiele("fanfare", -4.0)
				speichere()
			"wolf":
				hud.melde(ev[1])
				ton.spiele("wolf", -3.0)
			"finale":
				zustand = "finale"
				hud.loslassen()
				ton.spiele("fanfare")
				speichere()
			"laden":
				zustand = "laden"
				hud.loslassen()
			"muenze", "muh", "wau", "plopp", "fanfare", "ruf":
				ton.spiele(ev[0], -4.0)
				if ev[0] == "ruf":
					ton.spiele("muh", -12.0)
			"sense":
				ton.spiele("sense", -6.0)
				welt.staub(a.ort)
			"donner", "blitz":
				welt.blitz = 1.0 if ev[0] == "blitz" else 0.0
				ton.spiele("donner", -6.0 if ev[0] == "blitz" else -2.0)
	a.ereignisse.clear()

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	zeit += dt
	if zustand == "spiel":
		var e: Eingabe = hud.eingabe()
		if _auto != null:
			e = _auto.call()
		a.schritt(dt, e)
		_ereignisse()
		_speicher_in -= dt
		if _speicher_in <= 0.0:
			_speicher_in = 8.0
			speichere()
		_messe_leistung(dt)
	if zustand in ["spiel", "titel"]:
		welt.aktualisiere(dt)
	if zustand != "standbild":
		_kamera(dt)
	_toene()

func _kamera(dt: float) -> void:
	var w := 1.0 if dt >= 1.0 else 1.0 - exp(-5.0 * dt)
	var soll: Vector3
	var ziel: Vector3
	if zustand in ["titel", "neu_frage"] or (zustand == "hilfe" and zurueck_zu == "titel"):
		var t := zeit * 0.07
		var m := Vector3(4, 8, -8)
		soll = m + Vector3(sin(t) * 22.0, 13.0, 30.0 + cos(t) * 8.0)
		ziel = m + Vector3(0, 0, -10)
	else:
		var p: Vector3 = welt.ort3(a.ort)
		if a.bahn.mit:
			p = welt.gondel.position + Vector3(0, -3.0, 0)
		soll = p + Vector3(0, 9.8, 11.5)
		ziel = p + Vector3(0, 1.2, -3.0)
		# nie in den Hang hineinsehen
		soll.y = maxf(soll.y, Land.hoehe(soll.x, soll.z) + 4.0)
	var neu := soll if dt >= 1.0 else kamera.position.lerp(soll, w)
	kamera.position = neu
	kamera.look_at_from_position(neu, ziel, Vector3.UP)

func _toene() -> void:
	var laut := {}
	var regen: bool = a.wetter in ["regen", "gewitter"]
	laut.wind = 0.06 + a.wind * 0.35
	laut.regen = (0.5 if a.wetter == "gewitter" else 0.35) if regen else 0.0
	laut.voegel = 0.35 if not regen and not a.nacht() and not a.winter() else 0.0
	var nah := 99.0
	for k in a.kuehe:
		nah = minf(nah, a.ort.distance_to(k.ort))
	laut.glocken = clampf(1.0 - nah / 30.0, 0.0, 1.0) * 0.6
	laut.bahn = 0.3 if a.bahn.faehrt else 0.0
	laut.musik = 0.14 if zustand == "spiel" else 0.32
	if zustand == "pause":
		laut = {}
	ton.schleifen(laut)

## Ruckelt es, wird automatisch auf "Schnell" geschaltet
func _messe_leistung(dt: float) -> void:
	if not hoch or testlauf:
		return
	_fps_zeit += dt
	_fps_bilder += 1
	if _fps_zeit >= 5.0:
		if _fps_bilder / _fps_zeit < 26.0:
			hoch = false
			_grafik()
			welt.sonne.shadow_enabled = false
			welt.umgebung.glow_enabled = false
			hud.melde("Grafik auf Schnell gestellt")
		_fps_zeit = 0.0
		_fps_bilder = 0

func _notification(n: int) -> void:
	if n == NOTIFICATION_APPLICATION_FOCUS_OUT and zustand == "spiel" and not testlauf:
		zustand = "pause"
		hud.loslassen()
		speichere()
