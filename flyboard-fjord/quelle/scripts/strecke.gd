class_name Strecke
## Verlauf des Fjords, Wellen und Tore. Dieselben Wellen rechnet auch der Wasser-Shader.

const HALB := 27.0          # halbe Breite der Wasserrinne in m
const ZIEL := 1200.0        # Länge des Rennens in m
const LAENGE := 2400.0      # gebaute Welt
const WELLEN := [           # Richtung x, Richtung z, Wellenzahl, Kreisfrequenz, Höhe
	[0.8, 0.6, 0.22, 1.5, 0.20],
	[-0.5, 0.86, 0.41, 2.0, 0.10],
	[0.96, -0.28, 0.87, 2.9, 0.045],
]
# Tore: Strecke s, Versatz von der Mitte, Höhe über Wasser
const TORE := [
	[70.0, 0.0, 4.0], [165.0, 8.0, 6.5], [260.0, -9.0, 3.0], [355.0, 0.0, 10.0],
	[450.0, 11.0, 5.0], [545.0, -6.0, 1.6], [640.0, 4.0, 8.0], [735.0, -12.0, 5.5],
	[830.0, 9.0, 12.0], [925.0, 0.0, 2.0], [1020.0, -8.0, 7.0], [1115.0, 5.0, 5.0],
]

static func mitte(s: float) -> float:
	return 24.0 * sin(s / 97.0) + 11.0 * sin(s / 43.0 + 1.0) - 11.0 * sin(1.0)

static func welle(x: float, z: float, t: float) -> float:
	var h := 0.0
	for w in WELLEN:
		h += w[4] * sin((x * w[0] + z * w[1]) * w[2] + t * w[3])
	return h

static func tor_ort(i: int) -> Vector3:
	var s: float = TORE[i][0]
	return Vector3(mitte(s) + TORE[i][1], TORE[i][2], -s)

## Felsen im Wasser (x, z, Radius), abseits der Ideallinie
static func felsen() -> Array:
	var liste := []
	var zufall := RandomNumberGenerator.new()
	zufall.seed = 77
	var s := 120.0
	while s < LAENGE - 100.0:
		var seite := -1.0 if zufall.randf() < 0.5 else 1.0
		var x := mitte(s) + seite * zufall.randf_range(14.0, 22.0)
		var frei := true
		for t in TORE:
			if absf(t[0] - s) < 25.0 and absf(mitte(t[0]) + t[1] - x) < 10.0:
				frei = false
		if frei:
			liste.append(Vector3(x, -s, zufall.randf_range(1.6, 3.2)))
		s += zufall.randf_range(55.0, 95.0)
	return liste
