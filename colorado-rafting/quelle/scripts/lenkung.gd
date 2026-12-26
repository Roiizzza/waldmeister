class_name Lenkung
extends RefCounted
## Neigungslenkung: Beschleunigungssensor in der App, Lagesensor des Browsers auf der Webseite.

const VOLL := [30.0, 22.0, 15.0]     ## Grad bis zum vollen Einschlag: ruhig, normal, direkt
const NAMEN := ["ruhig", "normal", "direkt"]
var an := true
var stufe := 1
var sensor := false                  ## true, sobald echte Messwerte kommen
var _fenster: JavaScriptObject
var _roh := 0.0
var _null := 0.0

func _init() -> void:
	if OS.has_feature("web"): _fenster = JavaScriptBridge.get_interface("window")

## Bildschirmneigung in Grad, > 0 heißt rechte Kante nach unten
func lies(dt: float) -> void:
	var w := 0.0; var da := false
	if _fenster != null:
		var j = _fenster.canyonNeigung
		if j != null: w = float(j); da = true
	else:
		var g := Input.get_accelerometer()
		if g.length() > 2.0: w = rad_to_deg(asin(clampf(g.x / g.length(), -1.0, 1.0))); da = true
	if not da: return
	if not sensor: sensor = true; _roh = w; eiche()
	_roh = lerpf(_roh, w, 1.0 - exp(-dt * 16.0))

## Aktuelle Haltung als Mittelstellung übernehmen (höchstens 12 Grad schief)
func eiche() -> void: _null = clampf(_roh, -12.0, 12.0)
func aktiv() -> bool: return an and sensor
func wert() -> float:
	var g := _roh - _null; var a: float = maxf(0.0, absf(g) - 1.2) / (VOLL[stufe] - 1.2)
	return signf(g) * pow(minf(a, 1.0), 1.15)
