class_name Land
## Der Berg: Höhe, Orte, Wiesen. x quer, z negativ = bergauf.

const MIN_X := -46.0
const MAX_X := 46.0
const MIN_Z := -100.0
const MAX_Z := 58.0

const MARKT := Vector2(-9, 47)
const HAENDLER := Vector2(9, 47)
const BAHN_TAL := Vector2(24, 44)
const BAHN_HOF := Vector2(8, -6)
const STALL := Vector2(-7, -8)
const STADEL := Vector2(-7, 7)
const SENNEREI := Vector2(5, 6)
const HAUS := Vector2(-20, 18)
const ALMHUETTE := Vector2(-22, -82)
const STALL_TOR := Vector2(-7, -3.2)

## Kreise, durch die man nicht laufen kann: x, z, Radius
const HINDERNISSE := [
	Vector3(-7, -8, 4.0), Vector3(-7, 7, 3.4), Vector3(5, 6, 2.8), Vector3(-20, 18, 3.8),
	Vector3(-9, 50.5, 2.2), Vector3(9, 50.5, 2.6), Vector3(-22, -85.5, 2.8),
]

## Mähwiesen und Weiden als Rechtecke (x, z, Breite, Tiefe)
const FELDER := [Rect2(-42, -32, 24, 40), Rect2(16, -36, 24, 28)]
const HEIMWEIDE := Rect2(14, 4, 28, 24)
const ALM := Rect2(-38, -96, 76, 40)

static func _glatt(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## Höhenprofil: Talboden, Hofterrasse, Steilhang, Alm
static func profil(z: float) -> float:
	var h := 0.0
	h += 7.0 * _glatt(40.0, 14.0, z)
	h += 3.0 * _glatt(10.0, -36.0, z)
	h += 13.0 * _glatt(-34.0, -58.0, z)
	h += 3.0 * _glatt(-62.0, -100.0, z)
	h += 16.0 * _glatt(-100.0, -130.0, z)
	return h

static func hoehe(x: float, z: float) -> float:
	var h := profil(z)
	h += 0.35 * sin(x * 0.16) * sin(z * 0.13) + 0.2 * sin(x * 0.07 + z * 0.09)
	# Ränder steigen an
	h += 9.0 * _glatt(38.0, 62.0, absf(x))
	return h

static func in_feld(p: Vector2) -> bool:
	for f in FELDER:
		if f.has_point(p):
			return true
	return false

## Der Weg schlängelt sich vom Tal bis zur Alm
static func weg_x(z: float) -> float:
	if z > 14.0:
		return 0.0
	return 9.0 * sin((z - 14.0) * 0.075) * _glatt(14.0, -10.0, z) - 2.0 * _glatt(14.0, -10.0, z)
