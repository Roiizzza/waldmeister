class_name Welle
extends RefCounted
## Die große Welle. Bezugssystem wandert mit ihr: x läuft den Kamm entlang,
## d ist der Abstand vor dem Kamm (0 = Kamm, positiv = Vorderseite).
## Dieselben Formeln stehen in shader/meer.gdshader – beide zusammen ändern!

const DATEN := [
	{"id": "azur", "stufe": 0, "name": "Azurbucht", "text": "Sonne, klare 5-Meter-Wellen. Zum Reinkommen.", "schwer": 2,
		"h": 5.0, "tempo": 7.5, "schub": 9.0, "duenung": 0.35, "punkte": [9000, 20000, 40000]},
	{"id": "sturm", "stufe": 1, "name": "Sturmfront", "text": "Grauer Himmel, Regen, Blitze, 7 Meter und schnelle Sektionen.", "schwer": 4,
		"h": 7.0, "tempo": 9.5, "schub": 10.0, "duenung": 0.8, "punkte": [8000, 18000, 34000]},
	{"id": "monster", "stufe": 2, "name": "Monsterwelle", "text": "12 Meter Wasser im Abendlicht. Nur für Verrückte.", "schwer": 5,
		"h": 12.0, "tempo": 12.0, "schub": 12.0, "duenung": 0.9, "punkte": [9000, 20000, 36000]},
	{"id": "lagune", "stufe": -2, "name": "Lagune", "text": "Kleine, weiche Wellen in türkisem Wasser.", "schwer": 1,
		"h": 3.4, "tempo": 6.5, "schub": 8.2, "duenung": 0.25, "punkte": [7000, 15000, 28000]},
	{"id": "mond", "stufe": 1, "name": "Mondwelle", "text": "8 Meter bei Nacht. Nur der Mond hilft.", "schwer": 4,
		"h": 8.5, "tempo": 10.5, "schub": 11.0, "duenung": 0.6, "punkte": [8500, 19000, 35000]},
]

var d: Dictionary
var nr := 0
var hoehe := 5.0
var xp := -10.0      # hier bricht die Lippe gerade
var t := 0.0
var sprint := 0.0    # >0: die Sektion läuft schnell
var sprint_in := 16.0

func _init(i: int) -> void:
	nr = i
	d = DATEN[i]
	hoehe = d.h

func schritt(dt: float) -> bool:
	t += dt
	var v: float = d.tempo * (1.0 + 0.25 * pow(sin(t * 0.31), 3.0))
	var neu := false
	sprint_in -= dt
	if sprint_in <= 0.0:
		sprint_in = 17.0 - nr * 2.0
		sprint = 3.2
		neu = true
	if sprint > 0.0:
		sprint -= dt
		# erst Vorwarnung, dann Tempo
		if sprint < 2.2:
			v *= 1.55
	xp += v * dt
	return neu

func brechen(rx: float) -> float:
	return smoothstep(-7.0, 3.0, -rx)

func weiss(rx: float) -> float:
	return smoothstep(5.0, 18.0, -rx)

func hoehe_bei(x: float) -> float:
	return hoehe * (1.0 + 0.09 * sin(x * 0.047) + 0.05 * sin(x * 0.113 + 1.3)) * (1.0 - 0.55 * weiss(x - xp)) * (1.0 - 0.45 * schulter(x - xp))

## Weit vor der brechenden Stelle läuft die Welle flach aus
func schulter(rx: float) -> float:
	return smoothstep(18.0, 50.0, rx)

## Breite der Vorderseite: nahe der brechenden Stelle wird sie steil
func breite(x: float) -> float:
	return hoehe_bei(x) * (1.45 - 0.55 * brechen(x - xp))

## Höhe der großen Welle (ohne Dünung)
func y(x: float, ab: float) -> float:
	var h := hoehe_bei(x)
	var w := weiss(x - xp)
	var p := 0.0
	if ab >= 0.0:
		p = h * exp(-pow(ab / breite(x), 1.7))
	else:
		p = h * exp(-pow(-ab / (h * 2.6), 2.0))
	# Weißwasserwalze vor dem gebrochenen Teil
	p += w * hoehe * 0.2 * exp(-pow((ab - hoehe * 0.9) / (hoehe * 0.45), 2.0))
	return p

## Kleine Dünung, die unter allem durchläuft (Tiefwasserwellen: omega² = g·k)
const DUENUNG := [[0.93, 0.37, 23.0, 0.45], [-0.45, 0.89, 13.0, 0.28], [0.2, -0.98, 7.5, 0.17], [-0.8, -0.6, 4.3, 0.10]]

func duenung(x: float, ab: float) -> float:
	var sum := 0.0
	for w in DUENUNG:
		var k: float = TAU / w[2]
		var z: float = ab + t * d.tempo
		sum += w[3] * sin(k * (w[0] * x + w[1] * z) - sqrt(9.81 * k) * t)
	return sum * d.duenung * (1.0 - 0.75 * exp(-pow(ab / (hoehe * 2.0), 2.0)))

func flaeche(x: float, ab: float) -> float:
	return y(x, ab) + duenung(x, ab)

## Gefälle (dy/dx, dy/dd)
func neigung(x: float, ab: float) -> Vector2:
	return Vector2((y(x + 0.4, ab) - y(x - 0.4, ab)) / 0.8, (y(x, ab + 0.4) - y(x, ab - 0.4)) / 0.8)

## Sind wir in der Tube?
func in_tube(x: float, ab: float) -> bool:
	var rx := x - xp
	var h := hoehe_bei(x)
	return rx > -4.5 and rx < 2.5 and ab > h * 0.3 and ab < h * 1.02 and brechen(rx) > 0.35

## Unterkante der Lippe über dem Punkt (x, ab), oder sehr hoch wenn dort keine ist
func decke(x: float, ab: float) -> float:
	var h := hoehe_bei(x)
	var rx := x - xp
	var b := brechen(rx) * (1.0 - smoothstep(10.0, 19.0, -rx))
	if b < 0.05:
		return 1e6
	var s := ab / (h * 1.35 * b)
	if s < 0.0 or s > 1.0:
		return 1e6
	return flaeche(x, 0.0) + h * (0.75 * s - 1.2 * s * s) * b
