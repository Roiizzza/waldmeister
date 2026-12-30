class_name FreiMeer
extends RefCounted
## Das freie Meer fürs Kitesurfen. Wind weht nach +z, die Wellen laufen mit ihm.
## Dieselben Formeln stehen in shader/meer_frei.gdshader – beide zusammen ändern!

const DATEN := [
	{"id": "passat", "name": "Passat", "text": "Sonne, gleichmäßiger Wind, lange Wellen.", "stimmung": "azur",
		"knoten": 18, "zug": 6.5, "h": 2.2, "duenung": 0.9},
	{"id": "boeen", "name": "Sturmböen", "text": "Starker Wind, Regen, hohe Kicker.", "stimmung": "sturm",
		"knoten": 28, "zug": 8.5, "h": 4.0, "duenung": 1.5},
	{"id": "abend", "name": "Abendsession", "text": "5-Meter-Wellen und warmes Licht.", "stimmung": "monster",
		"knoten": 34, "zug": 9.5, "h": 5.5, "duenung": 1.8},
]
# x, z, Radius
const INSELN := [Vector3(120, 90, 16), Vector3(-170, 40, 24), Vector3(40, -190, 20), Vector3(-90, -150, 11), Vector3(230, -80, 14)]
# Richtung x, z, Wellenlänge, Anteil
const ZUEGE := [[0.12, 0.993, 64.0, 1.0], [-0.35, 0.937, 43.0, 0.65], [0.55, 0.835, 31.0, 0.45]]
const DUENUNG := [[0.93, 0.37, 23.0, 0.45], [-0.45, 0.89, 13.0, 0.28], [0.2, 0.98, 7.5, 0.17], [-0.8, 0.6, 4.3, 0.1]]

var d: Dictionary
var t := 0.0

func _init(nr: int) -> void:
	d = DATEN[nr]

func ruhe(x: float, z: float) -> float:
	var f := 1.0
	for i in INSELN:
		f *= smoothstep(i.z + 4.0, i.z + 45.0, Vector2(x - i.x, z - i.y).length())
	return f

func hoehe(x: float, z: float) -> float:
	var y := 0.0
	for w in DUENUNG:
		var k: float = TAU / w[2]
		y += w[3] * sin(k * (w[0] * x + w[1] * z) - sqrt(9.81 * k) * t) * d.duenung
	for i in 3:
		var w: Array = ZUEGE[i]
		var k: float = TAU / w[2]
		var ph: float = k * (w[0] * x + w[1] * z) - sqrt(9.81 * k) * t + 1.3 * sin(x * 0.017 + i * 2.1)
		var gruppe := 0.5 + 0.5 * sin(x * 0.023 + i * 1.7 + sin(z * 0.011))
		y += pow(maxf(0.5 + 0.5 * sin(ph), 0.0), 6.0) * d.h * w[3] * (0.35 + 0.65 * gruppe)
	return y * ruhe(x, z)

func gefaelle(x: float, z: float) -> Vector2:
	return Vector2(hoehe(x + 0.5, z) - hoehe(x - 0.5, z), hoehe(x, z + 0.5) - hoehe(x, z - 0.5))

## Böen ziehen als Felder über das Wasser
func boe(x: float, z: float) -> float:
	var felder := 0.24 * sin(x * 0.031 + t * 0.35) * sin((z - t * 7.0) * 0.027)
	var flattern := 0.09 * sin(t * 1.9 + sin(t * 0.7) * 2.0) + 0.05 * sin(t * 5.3 + z * 0.1)
	return 1.0 + felder + flattern
