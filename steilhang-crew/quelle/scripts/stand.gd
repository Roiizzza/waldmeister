class_name Stand
extends RefCounted
## Saison: 12 Arbeitstage gegen drei Trupps, Geld, Ausbau, Schäden, Speichern.

const DATEI := "user://steilhang-crew-stand.cfg"
const TAGE := 12
const PREIS := 110          # Euro je Festmeter
const JOBS := [
	{"id": "faellen", "name": "Fällen", "text": "Kerb, Fällschnitt, Keil: Bäume punktgenau legen.", "ausbau": "Profi-Säge"},
	{"id": "seilkran", "name": "Seilkran", "text": "Choker setzen und Stämme den Steilhang hochziehen.", "ausbau": "Dickeres Seil"},
	{"id": "verladen", "name": "Verladen", "text": "Mit dem Holzbagger den Laster beladen.", "ausbau": "Hydraulik"},
	{"id": "truck", "name": "Holztruck", "text": "Die volle Ladung den Bergpass hinunter.", "ausbau": "Bremsanlage"},
	{"id": "heli", "name": "Hubschrauber", "text": "Stämme an der Langleine aus dem Kessel fliegen.", "ausbau": "Turbine"},
	{"id": "sumpf", "name": "Sumpfbergung", "text": "Versunkenes Urholz ertauchen und heben.", "ausbau": "Tauchgerät"},
]
const TRUPPS := [["Kettner & Söhne", 19.0], ["Nordwand Forst", 16.0], ["Sumpfotter", 13.0]]
const WETTER := {"klar": "Klar", "regen": "Regen: alles rutscht", "wind": "Sturmböen"}

var tag := 1
var geld := 2000
var holz := 0.0
var rivalen: Array = [0.0, 0.0, 0.0]
var ausbau := {}
var schaden := {}
var wetter := "klar"
var sterne := {}
var bester := 0.0
var saat := 1
var letzter := ""          # Einsatz von gestern ist heute gesperrt

func neu() -> void:
	tag = 1
	geld = 2000
	holz = 0.0
	rivalen = [0.0, 0.0, 0.0]
	ausbau = {}
	schaden = {}
	wetter = "klar"
	letzter = ""
	saat = randi()

func platz() -> int:
	var p := 1
	for r in rivalen:
		if r > holz:
			p += 1
	return p

func ausbaupreis(id: String) -> int:
	return 2500 * (int(ausbau.get(id, 0)) + 1)

func reparaturpreis(id: String) -> int:
	return int(float(schaden.get(id, 0.0)) * 3000)

## Ergebnis eines Tages verbuchen
func buche(id: String, erg: Dictionary) -> Dictionary:
	var lohn := int(erg.holz * PREIS) + int(erg.sterne) * 250
	var kosten := 400
	geld += lohn - kosten
	holz += erg.holz
	schaden[id] = minf(1.0, float(schaden.get(id, 0.0)) + float(erg.schaden) * 0.7)
	sterne[id] = maxi(int(sterne.get(id, 0)), int(erg.sterne))
	var z := RandomNumberGenerator.new()
	z.seed = saat + tag * 37
	var heute := []
	for i in 3:
		var m: float = TRUPPS[i][1] * z.randf_range(0.45, 1.4)
		rivalen[i] += m
		heute.append(m)
	tag += 1
	letzter = id
	var w := z.randf()
	wetter = "regen" if w < 0.22 else ("wind" if w < 0.42 else "klar")
	bester = maxf(bester, holz)
	return {"lohn": lohn, "kosten": kosten, "rivalen": heute}

func saison_vorbei() -> bool:
	return tag > TAGE

func speichere() -> void:
	var c := ConfigFile.new()
	for k in ["tag", "geld", "holz", "rivalen", "ausbau", "schaden", "wetter", "sterne", "bester", "saat", "letzter"]:
		c.set_value("stand", k, get(k))
	c.save(DATEI)

func lade() -> void:
	var c := ConfigFile.new()
	if c.load(DATEI) == OK:
		for k in ["tag", "geld", "holz", "rivalen", "ausbau", "schaden", "wetter", "sterne", "bester", "saat", "letzter"]:
			set(k, c.get_value("stand", k, get(k)))
	else:
		neu()
