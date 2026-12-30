class_name Level
## 20 Herausforderungen im Kite-Modus, von leicht bis brutal.
## ziele: [Art, Wert] · zeit in Sekunden · revier 0 Passat, 1 Sturmböen, 2 Abendsession

const LISTE := [
	{"name": "Erste Fahrt", "revier": 0, "zeit": 90, "ziele": [["perlen", 3]]},
	{"name": "Abheben", "revier": 0, "zeit": 60, "ziele": [["spruenge", 3]]},
	{"name": "Durch den Ring", "revier": 0, "zeit": 60, "ziele": [["ringe", 1]]},
	{"name": "Höher hinaus", "revier": 0, "zeit": 60, "ziele": [["hoehe", 10]]},
	{"name": "Griff ans Brett", "revier": 0, "zeit": 70, "ziele": [["grabs", 3]]},
	{"name": "Ringserie", "revier": 0, "zeit": 75, "ziele": [["ringe", 3]]},
	{"name": "Hangtime", "revier": 0, "zeit": 70, "ziele": [["luft", 4.0]]},
	{"name": "Rundherum", "revier": 0, "zeit": 75, "ziele": [["drehungen", 2]]},
	{"name": "Sturmtaufe", "revier": 1, "zeit": 70, "ziele": [["spruenge", 6], ["hoehe", 10]]},
	{"name": "Kiteloop", "revier": 1, "zeit": 70, "ziele": [["loops", 2]]},
	{"name": "Saubere Serie", "revier": 1, "zeit": 80, "ziele": [["serie", 5]]},
	{"name": "Perlentaucher", "revier": 1, "zeit": 90, "ziele": [["perlen", 15]]},
	{"name": "Punktejagd", "revier": 1, "zeit": 75, "ziele": [["punkte", 20000]]},
	{"name": "Wolkenkratzer", "revier": 1, "zeit": 60, "ziele": [["hoehe", 16]]},
	{"name": "Trickkiste", "revier": 1, "zeit": 80, "ziele": [["loops", 3], ["grabs", 3], ["drehungen", 2]]},
	{"name": "Ringmeister", "revier": 2, "zeit": 100, "ziele": [["ringe", 5]]},
	{"name": "Ohne Fehler", "revier": 2, "zeit": 90, "ziele": [["serie", 9]]},
	{"name": "Mondsprung", "revier": 2, "zeit": 70, "ziele": [["hoehe", 19], ["luft", 4.8]]},
	{"name": "Großmeister", "revier": 2, "zeit": 90, "ziele": [["punkte", 55000], ["loops", 5]]},
	{"name": "Riesenwelle", "revier": 2, "zeit": 150, "ziele": [["ringe", 4], ["hoehe", 18], ["serie", 8], ["punkte", 60000]]},
]

static func wert(k: Kite, art: String) -> float:
	match art:
		"punkte": return k.punkte
		"hoehe": return k.st.max_hoehe
		"luft": return k.st.max_luft
	return k.st[art]

static func geschafft(k: Kite, nr: int) -> bool:
	for z in LISTE[nr].ziele:
		if wert(k, z[0]) < float(z[1]):
			return false
	return true

## Kurzer Text, z. B. "Sprünge 2/6"
static func zeile(k: Kite, z: Array) -> String:
	var ist := wert(k, z[0]) if k else 0.0
	match z[0]:
		"hoehe": return "Ein Sprung %d m hoch%s" % [z[1], "" if k == null else "  (%.1f)" % ist]
		"luft": return "%.1f s in der Luft%s" % [z[1], "" if k == null else "  (%.1f)" % ist]
	var namen := {"perlen": "Muscheln", "spruenge": "Sprünge", "ringe": "Ringe", "grabs": "Sprünge mit Grab",
		"drehungen": "360er", "loops": "Kiteloops", "serie": "Sprünge ohne Sturz", "punkte": "Punkte"}
	if k == null:
		return "%d %s" % [z[1], namen[z[0]]]
	return "%s  %d/%d" % [namen[z[0]], mini(int(ist), z[1]), z[1]]

## 1 Stern geschafft, 2 und 3 für Tempo
static func sterne(nr: int, rest: float) -> int:
	var anteil: float = rest / float(LISTE[nr].zeit)
	return 3 if anteil > 0.4 else (2 if anteil > 0.2 else 1)
