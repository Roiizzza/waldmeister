class_name Stand
extends RefCounted
## Spielstand und Einstellungen

const DATEI := "user://canyon-race-stand.cfg"
var frei := 1              ## so viele Rennen sind freigeschaltet (1 bis 5)
var beste := {}            ## Rennen -> {zeit, platz}
var etappe_frei := 0       ## bis zu dieser Etappe darf geübt werden
var ton := true
var neigen := true
var empfindlich := 1
var stick_rechts := false
var stick_groesse := 0
var stick_umgekehrt := false
var grafik := 0
var auto_stufe := -1

func speichere() -> void:
	var c := ConfigFile.new()
	for k in ["frei", "beste", "etappe_frei", "ton", "neigen", "empfindlich", "stick_rechts", "stick_groesse", "stick_umgekehrt", "grafik", "auto_stufe"]: c.set_value("spiel", k, get(k))
	c.save(DATEI)
func lade() -> void:
	var c := ConfigFile.new()
	if c.load(DATEI) != OK: return
	frei = clampi(c.get_value("spiel", "frei", 1), 1, 5); etappe_frei = clampi(c.get_value("spiel", "etappe_frei", 0), 0, 3); beste = c.get_value("spiel", "beste", {})
	ton = c.get_value("spiel", "ton", true); neigen = c.get_value("spiel", "neigen", true); empfindlich = clampi(c.get_value("spiel", "empfindlich", 1), 0, 2)
	stick_rechts = c.get_value("spiel", "stick_rechts", false); stick_groesse = clampi(c.get_value("spiel", "stick_groesse", 0), 0, 2); stick_umgekehrt = c.get_value("spiel", "stick_umgekehrt", false)
	grafik = clampi(c.get_value("spiel", "grafik", 0), 0, 2); auto_stufe = clampi(c.get_value("spiel", "auto_stufe", -1), -1, 4)
