class_name Laden
extends RefCounted
## Fortschritt: Geld, Upgrades, Aufträge, Anzüge und Spielstand.

const DATEI := "user://wingsuit-canyon-stand.cfg"
## max = höchste Stufe, preis = erste Stufe, faktor = Preisanstieg je Stufe
const WAREN := {
	kraft = {name = "Kraft", max = 60, preis = 50, faktor = 1.215},
	tempo = {name = "Anzug", max = 15, preis = 70, faktor = 1.55},
	wendig = {name = "Wendigkeit", max = 8, preis = 60, faktor = 1.70},
	schutz = {name = "Schutz", max = 3, preis = 220, faktor = 3.6},
	magnet = {name = "Magnet", max = 8, preis = 60, faktor = 1.80},
	schub = {name = "Nachbrenner", max = 8, preis = 80, faktor = 1.75},
	wert = {name = "Münzwert", max = 60, preis = 110, faktor = 1.27},
	start = {name = "Katapult", max = 10, preis = 140, faktor = 1.75},
}
## Anzüge werden durch die beste Strecke freigeschaltet
const ANZUEGE := [
	{farbe = Color(0.02, 0.56, 0.70), akzent = Color(1.0, 0.33, 0.04), design = 0, ab = 0}, {farbe = Color(0.80, 0.06, 0.05), akzent = Color(1.0, 0.55, 0.05), design = 1, ab = 1200}, {farbe = Color(0.38, 0.72, 0.06), akzent = Color(0.95, 0.95, 0.88), design = 2, ab = 2400},
	{farbe = Color(1.0, 0.70, 0.03), akzent = Color(0.95, 0.20, 0.05), design = 3, ab = 3600}, {farbe = Color(0.45, 0.12, 0.72), akzent = Color(1.0, 0.45, 0.85), design = 4, ab = 5000}, {farbe = Color(0.075, 0.08, 0.10), akzent = Color(0.10, 0.95, 1.0), design = 5, ab = 7500},
]
## Shop: geld = Preis in Münzen, sterne = so viele Parkour-Sterne müssen gesammelt sein (sie werden nicht ausgegeben)
const SHOP := {
	helm = [{name = "Klassik", geld = 0}, {name = "Fliegerass", geld = 400}, {name = "Irokese", geld = 900}, {name = "Hai", geld = 1800}, {name = "Wikinger", sterne = 8}, {name = "Astronaut", sterne = 18}],
	anzug = [{name = "Klassik", ab = 0}, {name = "Flammen", ab = 1200}, {name = "Pfeil", ab = 2400}, {name = "Wespe", ab = 3600}, {name = "Strahlen", ab = 5000}, {name = "Carbon", ab = 7500}],
	rauch = [{name = "Rot", geld = 0}, {name = "Eisblau", geld = 300}, {name = "Giftgrün", geld = 600}, {name = "Feuer", geld = 1500}, {name = "Sternenstaub", sterne = 5}, {name = "Regenbogen", sterne = 14}],
	schirm = [{name = "Klassik", geld = 0}, {name = "Himmel", geld = 350}, {name = "Wespe", geld = 800}, {name = "Pirat", geld = 1600}, {name = "Regenbogen", sterne = 10}, {name = "Gold", sterne = 24}],
}
var besitz := {helm = [0], rauch = [0], schirm = [0]}   ## gekaufte Teile
var traegt := {helm = 0, rauch = 0, schirm = 0}         ## angelegte Teile, der Anzug steht in anzug
var jagd_rekord := 0       ## beste Strecke in der Verfolgungsjagd
var geld := 0
var stufen := {}
var rekord := 0            ## beste Strecke in Metern
var fluege := 0
var etappe := 0            ## höchste schon bezahlte Etappe
var anzug := 0
var auftraege := []        ## je {art, ziel, lohn}
var erledigt := 0
var ton := true
var neigen := true
var empfindlich := 1
var grafik := 0            ## 0 automatisch, 1 flüssig, 2 schön
var sterne := {}           ## Parkour: Level -> [geschafft, kein Ring verpasst, unter Zielzeit]
var zeiten := {}           ## Parkour: Level -> Bestzeit in Sekunden
var auto_stufe := -1       ## zuletzt gefundene Stufe der Automatik
var stick_rechts := false
var stick_groesse := 0     ## 0 klein, 1 mittel, 2 groß
var stick_umgekehrt := false   ## true: Stick nach oben = Sturzflug

func getragen(art: String) -> int: return anzug if art == "anzug" else traegt[art]
func gehoert(art: String, i: int) -> bool:
	var w: Dictionary = SHOP[art][i]
	if w.has("ab"): return rekord >= w.ab
	if w.has("sterne"): return alle_sterne() >= w.sterne
	return besitz[art].has(i)
## Kauft oder legt an; liefert "an", "gekauft" oder "" (geht nicht)
func nimm(art: String, i: int) -> String:
	var wie := "an"
	if not gehoert(art, i):
		var w: Dictionary = SHOP[art][i]
		if not w.has("geld") or geld < w.geld: return ""
		geld -= w.geld; besitz[art].append(i); wie = "gekauft"
	if art == "anzug": anzug = i
	else: traegt[art] = i
	speichere(); return wie

func _init() -> void:
	for k in WAREN: stufen[k] = 0

func preis(k: String) -> int:
	var w: Dictionary = WAREN[k]
	return int(round(w.preis * pow(w.faktor, stufen[k]) / 5.0)) * 5
func voll(k: String) -> bool: return stufen[k] >= WAREN[k].max
func kaufbar(k: String) -> bool: return not voll(k) and geld >= preis(k)
func anzahl_kaufbar() -> int:
	var n := 0
	for k in WAREN: n += int(kaufbar(k))
	return n
func kaufe(k: String) -> bool:
	if not kaufbar(k): return false
	geld -= preis(k); stufen[k] += 1; speichere(); return true

## Wirkung einer Stufe im Spiel
func wirkung(k: String, plus := 0) -> float:
	var l: float = stufen[k] + plus
	match k:
		"kraft": return 18.0 + 3.0 * l        # Sekunden
		"tempo": return 38.0 + 1.5 * l        # m/s
		"wendig": return 18.0 + 1.3 * l       # m/s zur Seite
		"schutz": return 2.0 + l              # Treffer
		"magnet": return 2.6 + 1.7 * l        # Meter
		"schub": return 1.4 + 0.30 * l        # Sekunden
		"wert": return 1.0 + 0.20 * l         # Faktor
		"start": return 200.0 * l             # Meter
	return 0.0
func text(k: String, plus := 0) -> String:
	var w := wirkung(k, plus)
	match k:
		"kraft": return "%d s" % roundi(w)
		"tempo": return "%d km/h" % roundi(w * 3.6)
		"wendig": return "%d %%" % roundi(w / 18.0 * 100.0)
		"schutz": return "%d Treffer" % roundi(w)
		"magnet": return "%d m" % roundi(w)
		"schub": return ("%.1f s" % w).replace(".", ",")
		"wert": return ("×%.1f" % w).replace(".", ",")
		"start": return "%d m" % roundi(w)
	return ""

# ---------------------------------------------------------------- Aufträge, zählen jeweils in einem einzigen Flug
const ARTEN := {ringe = "%d Ringe durchfliegen", muenzen = "%d Münzen einsammeln", bruecken = "%d Brücken unterfliegen", rollen = "%d Rollen oder Saltos", nah = "%d s Nahflug am Stück", strecke = "%d m weit fliegen", tore = "%d Felslöcher durchfliegen"}
func _neuer_auftrag() -> Dictionary:
	var frei := ARTEN.keys().filter(func(a): return not auftraege.any(func(x): return x.art == a))
	var a: String = frei[randi() % frei.size()]; var t := erledigt / 3
	var ziel: int = {ringe = 4 + 2 * t, muenzen = 25 + 20 * t, bruecken = 3 + 2 * t, rollen = 3 + t, nah = 3 + t, tore = 2 + t, strecke = int(maxf(1000.0, rekord * 1.05) / 100.0) * 100}[a]
	return {art = a, ziel = ziel, lohn = int(60.0 * pow(1.0 + t, 1.6) / 5.0) * 5}
func fuelle_auftraege() -> void:
	while auftraege.size() < 3: auftraege.append(_neuer_auftrag())
func auftragstext(a: Dictionary) -> String: return ARTEN[a.art] % a.ziel
## Prüft die Aufträge gegen die Werte des Flugs und liefert die erfüllten
func rechne_ab(werte: Dictionary) -> Array:
	var fertig := []
	for i in range(auftraege.size() - 1, -1, -1):
		if werte[auftraege[i].art] >= auftraege[i].ziel: fertig.append(auftraege[i]); auftraege.remove_at(i); erledigt += 1
	fuelle_auftraege(); return fertig

# ---------------------------------------------------------------- Parkour
func level_frei() -> int:   ## höchstes spielbares Level (ab 0)
	var n := 0
	while n < 9 and sterne.has(n) and sterne[n][0]: n += 1
	return n
func sterne_in(n: int) -> int: return sterne.get(n, [false, false, false]).count(true)
func alle_sterne() -> int:
	var n := 0
	for k in 10: n += sterne_in(k)
	return n
## Trägt ein Ergebnis ein und liefert das Preisgeld für neue Sterne
func parkour_ergebnis(n: int, neu: Array, zeit: float) -> int:
	var alt: Array = sterne.get(n, [false, false, false]); var geld_neu := 0
	for i in 3:
		if neu[i] and not alt[i]: geld_neu += (150 if i == 0 else 100) * (n + 1); alt[i] = true
	sterne[n] = alt; zeiten[n] = minf(zeiten.get(n, 9999.0), zeit); geld += geld_neu; speichere(); return geld_neu

func speichere() -> void:
	var c := ConfigFile.new()
	for k in ["geld", "stufen", "fluege", "etappe", "anzug", "auftraege", "erledigt", "sterne", "zeiten", "besitz", "traegt", "jagd_rekord"]: c.set_value("fortschritt", k, get(k))
	c.set_value("fortschritt", "bestweite", rekord); c.set_value("spiel", "ton", ton); c.set_value("spiel", "neigen", neigen); c.set_value("spiel", "stufe", empfindlich)
	for k in ["stick_rechts", "stick_groesse", "stick_umgekehrt", "grafik", "auto_stufe"]: c.set_value("spiel", k, get(k))
	c.save(DATEI)
func lade() -> void:
	var c := ConfigFile.new()
	if c.load(DATEI) == OK:
		geld = c.get_value("fortschritt", "geld", 0); rekord = c.get_value("fortschritt", "bestweite", 0); fluege = c.get_value("fortschritt", "fluege", 0)
		etappe = c.get_value("fortschritt", "etappe", 0); anzug = clampi(c.get_value("fortschritt", "anzug", 0), 0, ANZUEGE.size() - 1); erledigt = c.get_value("fortschritt", "erledigt", 0)
		sterne = c.get_value("fortschritt", "sterne", {}); zeiten = c.get_value("fortschritt", "zeiten", {})
		jagd_rekord = c.get_value("fortschritt", "jagd_rekord", 0); var be: Dictionary = c.get_value("fortschritt", "besitz", {}); var tr: Dictionary = c.get_value("fortschritt", "traegt", {})
		for a in besitz:
			for i in be.get(a, []): if i is int and i > 0 and i < SHOP[a].size() and not besitz[a].has(i): besitz[a].append(i)
			var t: int = clampi(tr.get(a, 0), 0, SHOP[a].size() - 1); traegt[a] = t if gehoert(a, t) else 0
		var s: Dictionary = c.get_value("fortschritt", "stufen", {})
		for k in WAREN: stufen[k] = clampi(s.get(k, 0), 0, WAREN[k].max)
		for a in c.get_value("fortschritt", "auftraege", []):
			if a is Dictionary and ARTEN.has(a.get("art", "")): auftraege.append(a)
		grafik = clampi(c.get_value("spiel", "grafik", 0), 0, 2); auto_stufe = clampi(c.get_value("spiel", "auto_stufe", -1), -1, 4)
		stick_rechts = c.get_value("spiel", "stick_rechts", false); stick_groesse = clampi(c.get_value("spiel", "stick_groesse", 0), 0, 2); stick_umgekehrt = c.get_value("spiel", "stick_umgekehrt", false)
		ton = c.get_value("spiel", "ton", true); neigen = c.get_value("spiel", "neigen", true); empfindlich = clampi(c.get_value("spiel", "stufe", 1), 0, 2)
	fuelle_auftraege()
