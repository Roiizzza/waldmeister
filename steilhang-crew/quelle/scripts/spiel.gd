extends Node3D
## Ablauf: Titel, Basis (Tageswahl, Ausbau), Einsatz, Tagesbericht, Saisonende.

const EINSAETZE := {
	"faellen": preload("res://scripts/job_faellen.gd"), "seilkran": preload("res://scripts/job_seilkran.gd"),
	"verladen": preload("res://scripts/job_verladen.gd"), "truck": preload("res://scripts/job_truck.gd"),
	"heli": preload("res://scripts/job_heli.gd"), "sumpf": preload("res://scripts/job_sumpf.gd")}

var zustand := "titel"
var stand := Stand.new()
var einsatz: Einsatz
var job := ""
var bericht := {}
var hud: Hud
var ton: Ton
var hoch := true
var testlauf := false

func _ready() -> void:
	DisplayServer.window_set_title("Steilhang Crew")
	var c := ConfigFile.new()
	var ton_an := true
	if c.load("user://steilhang-crew-optionen.cfg") == OK:
		hoch = c.get_value("o", "hoch", true)
		ton_an = c.get_value("o", "ton", true)
	stand.lade()
	ton = Ton.new()
	add_child(ton)
	ton.an = ton_an
	var ebene := CanvasLayer.new()
	add_child(ebene)
	hud = Hud.new()
	hud.spiel = self
	hud.knopf.connect(_knopf)
	ebene.add_child(hud)
	_kulisse("seilkran")

## Hinter den Menüs läuft ein Schauplatz
func _kulisse(id: String) -> void:
	_lade_einsatz(id)

func _lade_einsatz(id: String) -> void:
	if einsatz:
		einsatz.queue_free()
	Bau.hoch = hoch
	einsatz = EINSAETZE[id].new()
	einsatz.spiel = self
	einsatz.wetter = stand.wetter
	einsatz.stufe = int(stand.ausbau.get(id, 0))
	einsatz.fertig.connect(_fertig)
	add_child(einsatz)
	einsatz.schaden = float(stand.schaden.get(id, 0.0)) * 0.6 if zustand == "einsatz" else 0.0
	einsatz.set_meta("start_schaden", einsatz.schaden)
	einsatz.kamera.current = true
	get_viewport().scaling_3d_scale = 1.0 if hoch else 0.65
	get_viewport().msaa_3d = Viewport.MSAA_2X if hoch else Viewport.MSAA_DISABLED

func starte(id: String) -> void:
	job = id
	zustand = "einsatz"
	hud.loslassen()
	_lade_einsatz(id)
	for j in Stand.JOBS:
		if j.id == id:
			einsatz.melde(j.name.to_upper(), 2.0)
	ton.spiele("pfiff")

func _fertig(erg: Dictionary) -> void:
	if zustand != "einsatz":
		return
	erg.schaden = maxf(0.0, erg.schaden - float(einsatz.get_meta("start_schaden")))
	var b := stand.buche(job, erg)
	b.merge(erg)
	bericht = b
	zustand = "bericht"
	hud.loslassen()
	ton.spiele("trick")
	_speichere()

func _speichere() -> void:
	if testlauf:
		return
	stand.speichere()
	var c := ConfigFile.new()
	c.set_value("o", "hoch", hoch)
	c.set_value("o", "ton", ton.an)
	c.save("user://steilhang-crew-optionen.cfg")

func _knopf(n: String) -> void:
	ton.spiele("piep", -8.0)
	if n.begins_with("job:"):
		starte(n.substr(4))
	elif n.begins_with("ausbau:"):
		var id := n.substr(7)
		var preis := stand.ausbaupreis(id)
		if stand.geld >= preis:
			stand.geld -= preis
			stand.ausbau[id] = int(stand.ausbau.get(id, 0)) + 1
	elif n.begins_with("repair:"):
		var id := n.substr(7)
		var preis := stand.reparaturpreis(id)
		if stand.geld >= preis:
			stand.geld -= preis
			stand.schaden[id] = 0.0
	else:
		match n:
			"basis":
				zustand = "saisonende" if stand.saison_vorbei() else "basis"
			"titel":
				zustand = "titel"
			"hilfe":
				zustand = "hilfe"
			"neu":
				stand.neu()
				zustand = "basis"
			"ton":
				ton.an = not ton.an
			"grafik":
				hoch = not hoch
				_kulisse("seilkran")
			"pause":
				zustand = "pause"
				hud.loslassen()
			"weiter":
				zustand = "einsatz"
			"nochmal":
				starte(job)
				return
	_speichere()

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	var laut := {}
	if zustand == "einsatz":
		var e := hud.eingabe()
		if testlauf:
			e = einsatz.auto()
		# feste Teilschritte; "gerade gedrückt" nur im ersten
		var n := ceili(dt / (1.0 / 60.0))
		for i in n:
			einsatz.lauf(dt / n, e)
			e.a_neu = false
			e.b_neu = false
			e.c_neu = false
			if einsatz.vorbei:
				break
		match job:
			"faellen":
				if einsatz.phase in ["kerb", "schnitt"]:
					laut.saege = [0.5 if e.a else 0.12, 1.15 if e.a else 0.7]
			"seilkran", "verladen", "sumpf":
				laut.motor = [0.14 + 0.25 * minf(1.0, e.stick.length() + float(e.a)), 0.8 + 0.3 * e.stick.length()]
			"truck":
				laut.motor = [0.45, 0.6 + einsatz.v / 18.0]
			"heli":
				laut.rotor = [0.55, 1.0]
	if zustand != "pause":
		einsatz.aktualisiere(dt)
		if zustand != "einsatz":
			laut.musik = [0.3, 1.0]
	ton.schleifen(laut)

func _notification(n: int) -> void:
	if n == NOTIFICATION_APPLICATION_FOCUS_OUT and zustand == "einsatz" and not testlauf:
		zustand = "pause"
		hud.loslassen()
