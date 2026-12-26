class_name Lenkung
extends RefCounted
## Neigungslenkung in zwei Achsen: Beschleunigungssensor in der App, Lagesensor des Browsers auf der Webseite.

const VOLL := [30.0, 22.0, 15.0]     ## Grad bis zum vollen Einschlag: ruhig, normal, direkt
const NAMEN := ["ruhig", "normal", "direkt"]
var an := true
var stufe := 1
var sensor := false                  ## true, sobald echte Messwerte kommen
var _fenster: JavaScriptObject
var _roh := 0.0
var _null := 0.0
var _roh_nick := 45.0
var _null_nick := 45.0

func _init() -> void:
	if OS.has_feature("web"): _fenster = JavaScriptBridge.get_interface("window")

## Bildschirmneigung in Grad, > 0 heißt rechte Kante nach unten
func lies(dt: float) -> void:
	var w := 0.0; var n := 45.0; var da := false
	if _fenster != null:
		var j = _fenster.canyonNeigung
		var k = _fenster.canyonNick
		if j != null and k != null: w = float(j); n = float(k); da = true
	else:
		var g := Input.get_accelerometer()
		if g.length() > 2.0: w = rad_to_deg(asin(clampf(g.x / g.length(), -1.0, 1.0))); n = rad_to_deg(atan2(-g.y, -g.z)); da = true
	if not da: return
	if not sensor: sensor = true; _roh = w; _roh_nick = n; eiche()
	_roh = lerpf(_roh, w, 1.0 - exp(-dt * 16.0))
	_roh_nick += wrapf(n - _roh_nick, -180.0, 180.0) * (1.0 - exp(-dt * 16.0))

## Aktuelle Haltung als Mittelstellung übernehmen (höchstens 12 Grad schief)
func eiche() -> void: _null = clampf(_roh, -12.0, 12.0); _null_nick = _roh_nick
func aktiv() -> bool: return an and sensor
func wert() -> float: return _kurve(_roh - _null)
## Obere Kante vom Körper weg = -1 (Sturzflug), zum Körper hin = 1 (steigen)
func nick() -> float: return _kurve(wrapf(_roh_nick - _null_nick, -180.0, 180.0) * 1.15)
func _kurve(g: float) -> float:
	var a: float = maxf(0.0, absf(g) - 1.2) / (VOLL[stufe] - 1.2)
	return signf(g) * pow(minf(a, 1.0), 1.15)
