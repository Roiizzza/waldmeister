class_name Worte
extends RefCounted
# Alle Erklärtexte, die sich aus dem Spielzustand ergeben
const NAME := ["Zwirn", "Flick"]
const TAT := {"spool": "Faden spannen", "thread": "Festheften", "cord": "Aufschneiden", "lever": "Hebel ziehen", "damm": "Bach stoppen", "key": "Drücken"}
const DING := {"spool": "Garnrolle", "thread": "Öse", "cord": "Kordel", "lever": "Hebel", "soil": "Beet", "damm": "Schleuse", "plate": "Platte", "door": "Tür", "crate": "Kiste"}

static func tat(sim: Sim, i: int) -> String:
	var o := sim.objs[i]
	if o.k == "soil": return "Pflanzen" if sim.st[o.slot] == 0 else "Ausgraben"
	return TAT[o.k]

# Satz für den nächsten Schritt aus Sicht von Rolle ich
static func schritt(sim: Sim, s: Dictionary, ich: int) -> String:
	var ichs: bool = s.r == ich
	if s.t == "swap": return "Tausche die Größe mit dem roten Knopf." if ichs else "%s tauscht gleich die Größe." % NAME[s.r]
	if s.t == "push": return "Schieb die Kiste. Lauf einfach dagegen." if ichs else "%s schiebt die Kiste." % NAME[s.r]
	if s.t == "go":
		if sim.base[s.r][s.c] == "Z": return "Geh auf die leuchtenden Zielfelder." if ichs else "%s geht ins Ziel." % NAME[s.r]
		var a: int = sim.at[s.r][s.c]
		if a >= 0 and sim.objs[a].k == "plate": return "Stell dich auf die Platte. Solange du draufstehst, bleibt die Tür offen." if ichs else "%s stellt sich auf die Platte und hält die Tür offen." % NAME[s.r]
		return "Geh weiter zum gelben Pfeil." if ichs else "%s kommt nach." % NAME[s.r]
	var o := sim.objs[s.i]
	match o.k:
		"spool": return "Geh zur Garnrolle und spann den Faden über den Abgrund." if ichs else "Zwirn spannt den Faden über den Abgrund."
		"thread": return "Hefte den Faden an der Öse fest. Dann bleibt er für immer." if ichs else "Flick heftet den Faden fest, damit er bleibt."
		"cord": return "Schneide die Kordel auf, sie versperrt den Weg." if ichs else "Flick schneidet die Kordel auf."
		"lever":
			if sim.nr / 3 == 1: return "Zieh den Hebel. Licht und Schatten tauschen dann die Plätze." if ichs else "%s zieht den Hebel und schwenkt das Licht." % NAME[s.r]
			return "Zieh den Hebel, er öffnet die Tür." if ichs else "%s zieht den Hebel und öffnet die Tür." % NAME[s.r]
		"soil":
			var weg: bool = sim.st[o.slot] == 1
			if weg: return "Grab den Setzling wieder aus. Er steht Flick im Weg." if ichs else "Zwirn gräbt den Setzling aus."
			return "Pflanz einen Setzling ins Beet. In Flicks Zeit ist er eine Brücke." if ichs else "Zwirn pflanzt gestern. Heute ist es eine Brücke."
		"damm": return "Schließ die Schleuse. In Flicks Zeit ist der Bach dann trocken." if ichs else "Zwirn legt deinen Bach trocken."
		"key": return "Drück das Zeichen, das Zwirn in der Sprechblase zeigt." if ichs else "Funk Flick das gelb markierte Zeichen mit dem roten Knopf."
	return ""

# Untertitel im Schaubild
static func schau(sim: Sim, s: Dictionary) -> String:
	var n: String = NAME[s.r]
	if s.t == "swap": return "Tauschen: Der Kleine wird groß, der Große klein."
	if sim.lv.get("funk", false): return "Flick funkt: Zwirn sieht die Fallen kurz und läuft außen herum."
	if s.t == "go":
		if sim.base[s.r][s.c] == "Z": return ""
		if sim.size_slot >= 0: return "Wer groß ist, steigt über den Spalt." if sim.big(s.r, sim.st) else "Wer klein ist, passt durch den Tunnel."
		return ""
	if s.t == "use":
		match sim.objs[s.i].k:
			"spool": return "Zwirn spannt den Faden."
			"cord": return "Flick schneidet die Kordel auf."
			"lever": return "%s zieht den Hebel: Dunkle Felder werden hell." % n
			"soil": return "Zwirn pflanzt gestern, Flick hat heute eine Brücke."
	return ""
