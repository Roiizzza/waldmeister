# Die Rüblinge: kleine Low-Poly-Gemüsewesen mit Wackelblättern und schwebenden Fäustlingen.
class_name Ruebling
extends RefCounted

const KINDS := ["Rübe", "Radieschen", "Möhre", "Kürbis", "Pilzling"]
const COLORS := [Color(0.93, 0.28, 0.42), Color(0.98, 0.55, 0.12), Color(0.56, 0.3, 0.78), Color(0.18, 0.66, 0.9), Color(0.55, 0.8, 0.2), Color(0.98, 0.82, 0.22), Color(0.95, 0.5, 0.72), Color(0.24, 0.75, 0.62), Color(0.9, 0.9, 0.95), Color(0.28, 0.26, 0.38)]
# [Name, nötige Goldbeeren]
const HATS := [["Blattschopf", 0], ["Blümchen", 0], ["Eimerhelm", 15], ["Kochmütze", 35], ["Propeller", 60], ["Hörnchen", 90], ["Goldkrone", 130]]
const BONES := ["root", "body", "eye_l", "eye_r", "hand_l", "hand_r", "foot_l", "foot_r", "leaf1", "leaf2", "leaf3"]
const REST := [Vector3(0, 0, 0), Vector3(0, 0.3, 0), Vector3(-0.17, 0.62, -0.4), Vector3(0.17, 0.62, -0.4),
	Vector3(-0.6, 0.62, 0), Vector3(0.6, 0.62, 0), Vector3(-0.2, 0.14, 0), Vector3(0.2, 0.14, 0),
	Vector3(0, 1.22, 0), Vector3(0, 1.22, 0), Vector3(0, 1.22, 0)]
const PARENT := [-1, 0, 1, 1, 0, 0, 0, 0, 1, 1, 1]

static var _cache := {}

static func mesh(kind: int, color: int, hat: int) -> ArrayMesh:
	var key := "%d_%d_%d" % [kind, color, hat]
	if _cache.has(key):
		return _cache[key]
	var m := LowPoly.new()
	var col: Color = COLORS[color]
	var belly := col.lightened(0.55)
	var top := 1.24
	match kind:
		0: # Rübe
			m.lathe(Vector3.ZERO, [[0.16, 0.05], [0.34, 0.24], [0.62, 0.46], [0.9, 0.52], [1.12, 0.38], [1.22, 0.12], [1.23, 0.001]], 8, col, 1, Vector3.ONE, belly)
		1: # Radieschen
			m.lathe(Vector3.ZERO, [[0.1, 0.02], [0.24, 0.12], [0.36, 0.4], [0.66, 0.52], [0.98, 0.43], [1.18, 0.22], [1.24, 0.001]], 8, col, 1)
			m.lathe(Vector3.ZERO, [[0.235, 0.125], [0.35, 0.405], [0.46, 0.462]], 8, belly, 1, Vector3(1.015, 1, 1.015))
		2: # Möhre
			top = 1.4
			m.lathe(Vector3.ZERO, [[0.14, 0.08], [0.4, 0.26], [0.7, 0.36], [1.05, 0.42], [1.3, 0.34], [1.4, 0.001]], 7, col, 1)
		3: # Kürbis
			top = 1.12
			m.lathe(Vector3.ZERO, [[0.2, 0.2], [0.32, 0.5], [0.62, 0.62], [0.94, 0.5], [1.08, 0.2], [1.05, 0.001]], 12, col, 1, Vector3.ONE, null, 0.1)
		4: # Pilzling
			top = 1.45
			m.lathe(Vector3.ZERO, [[0.16, 0.22], [0.35, 0.34], [0.8, 0.3], [0.98, 0.27]], 8, belly, 1)
			m.lathe(Vector3.ZERO, [[0.92, 0.001], [0.94, 0.68], [1.14, 0.55], [1.36, 0.32], [1.45, 0.001]], 9, col, 1)
			for i in 5:
				var a := TAU * i / 5 + 0.4
				m.ball(Vector3(cos(a) * 0.46, 1.19, sin(a) * 0.46), 0.09, belly, 1, Vector3(1, 0.7, 1), 5)
	var face_z := -0.4
	for s in [-1.0, 1.0]:
		var eye := 2 if s < 0 else 3
		var center := Vector3(0.17 * s, 0.64 if kind == 4 else 0.72, face_z - (0.05 if kind != 4 else -0.06))
		m.ball(center, 0.15, Color.WHITE, eye, Vector3(1, 1.15, 0.65))
		m.ball(center + Vector3(-0.015 * s, -0.01, -0.095), 0.07, Color(0.08, 0.05, 0.12), eye, Vector3(1, 1.2, 0.55), 6)
		m.ball(center + Vector3(0.012, 0.035, -0.135), 0.024, Color.WHITE, eye, Vector3.ONE, 5)
		var hand := 4 if s < 0 else 5
		m.ball(Vector3(0.6 * s, 0.62, 0), 0.15, belly, hand, Vector3(0.9, 1.0, 1.1), 6)
		m.ball(Vector3(0.54 * s, 0.68, -0.1), 0.07, belly, hand, Vector3.ONE, 5)
		var foot := 6 if s < 0 else 7
		m.ball(Vector3(0.2 * s, 0.11, -0.05), 0.16, col.darkened(0.45), foot, Vector3(0.95, 0.7, 1.4), 6)
	m.ball(Vector3(0, 0.45 if kind == 4 else 0.5, face_z - (0.04 if kind != 4 else -0.08)), 0.075, Color(0.25, 0.06, 0.12), 1, Vector3(1.5, 0.7, 0.45), 6)
	var green := Color(0.3, 0.7, 0.16)
	var h := Vector3(0, top - 0.04, 0)
	match hat:
		0:
			for i in 3:
				var dir: Vector3 = [Vector3(-0.32, 0.38, 0.02), Vector3(0.02, 0.55, 0.05), Vector3(0.34, 0.36, -0.02)][i]
				m.leaf(h, h + dir, 0.13, green.lightened(i * 0.08), 8 + i)
		1:
			m.leaf(h, h + Vector3(0.02, 0.34, 0), 0.035, green, 9)
			for i in 6:
				var a := TAU * i / 6
				m.ball(h + Vector3(cos(a) * 0.15, 0.38, sin(a) * 0.15), 0.1, Color(1.0, 0.95, 0.98), 9, Vector3(1, 0.45, 1), 5)
			m.ball(h + Vector3(0, 0.41, 0), 0.09, Color(1.0, 0.75, 0.1), 9, Vector3.ONE, 6)
		2:
			m.lathe(h, [[-0.08, 0.36], [0.3, 0.26], [0.31, 0.001]], 8, Color(0.6, 0.66, 0.74), 1)
			m.lathe(h, [[-0.09, 0.4], [-0.02, 0.38]], 8, Color(0.4, 0.45, 0.55), 1)
		3:
			m.lathe(h, [[-0.05, 0.24], [0.2, 0.24]], 8, Color(0.95, 0.95, 0.97), 1)
			for p in [Vector3(-0.14, 0.3, 0), Vector3(0.14, 0.3, 0), Vector3(0, 0.38, 0.05), Vector3(0, 0.3, -0.13)]:
				m.ball(h + p, 0.19, Color.WHITE, 1, Vector3.ONE, 6)
		4:
			m.lathe(h, [[-0.06, 0.32], [0.12, 0.25], [0.19, 0.001]], 8, Color(0.9, 0.2, 0.25), 1, Vector3.ONE, Color(0.2, 0.45, 0.95))
			m.lathe(h, [[0.17, 0.02], [0.34, 0.02]], 5, Color(0.2, 0.2, 0.25), 9)
			m.ball(h + Vector3(-0.22, 0.35, 0), 0.2, Color(1.0, 0.82, 0.15), 9, Vector3(1.0, 0.15, 0.4), 6)
			m.ball(h + Vector3(0.22, 0.35, 0), 0.2, Color(0.25, 0.8, 0.4), 9, Vector3(1.0, 0.15, 0.4), 6)
		5:
			for s in [-1.0, 1.0]:
				m.lathe(h + Vector3(0.22 * s, -0.08, 0), [[0.0, 0.12], [0.18, 0.08], [0.36, 0.001]], 6, Color(0.95, 0.9, 0.78), 8 if s < 0 else 10)
		6:
			m.lathe(h, [[-0.04, 0.27], [0.14, 0.3]], 8, Color(1.0, 0.76, 0.12), 1)
			for i in 6:
				var a := TAU * i / 6
				m.lathe(h + Vector3(cos(a) * 0.26, 0.12, sin(a) * 0.26), [[0.0, 0.08], [0.2, 0.001]], 4, Color(1.0, 0.85, 0.25), 1)
	_cache[key] = m.mesh()
	return _cache[key]
