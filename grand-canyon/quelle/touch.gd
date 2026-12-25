# Handy-Steuerung: links Stick, rechts wischen, Tasten unten rechts und oben rechts.
extends Control

var spiel
var spieler
var stick_finger := -1
var blick_finger := -1
var stick_start := Vector2.ZERO
var finger := {}   # Finger -> Tastenname

func _tasten() -> Dictionary:
	var s := get_viewport_rect().size
	var t := {
		"sprung": [Vector2(s.x - 100, s.y - 100), 60.0, "Sprung"],
		"klettern": [Vector2(s.x - 240, s.y - 80), 52.0, "Klettern"],
		"sprint": [Vector2(s.x - 90, s.y - 240), 52.0, "Sprint"],
		"menue": [Vector2(s.x - 60, 55), 40.0, "Menü"],
		"angriff": [Vector2(s.x - 230, s.y - 200), 56.0, "Angriff"],
		"nutzen": [Vector2(s.x - 370, s.y - 90), 52.0, "Nutzen"],
		"essen": [Vector2(s.x - 90, s.y - 370), 40.0, "Essen"],
	}
	if spiel.admin_erlaubt:
		t["admin"] = [Vector2(s.x - 160, 55), 40.0, "Admin"]
		if spieler.fliegen:
			t["runter"] = [Vector2(s.x - 370, s.y - 220), 52.0, "Runter"]
	return t

func loslassen() -> void:
	stick_finger = -1
	blick_finger = -1
	finger.clear()
	spieler.t_ein = Vector2.ZERO
	queue_redraw()

func _input(e: InputEvent) -> void:
	if not spieler.aktiv:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_druecke(e.index, e.position)
		else:
			if e.index == stick_finger:
				stick_finger = -1
				spieler.t_ein = Vector2.ZERO
			if e.index == blick_finger:
				blick_finger = -1
			finger.erase(e.index)
	elif e is InputEventScreenDrag:
		if e.index == stick_finger:
			spieler.t_ein = ((e.position - stick_start) / 80.0).limit_length(1.0)
		elif e.index == blick_finger:
			spieler.schaue(e.relative * 1.6)
	queue_redraw()

func _druecke(i: int, pos: Vector2) -> void:
	var t := _tasten()
	for k in t:
		if pos.distance_to(t[k][0]) <= t[k][1]:
			if k == "menue":
				spiel._zeige.call_deferred(spiel.pausemenue)
			elif k == "angriff":
				spiel.spiel.angriff()
			elif k == "nutzen":
				spiel.spiel.nutze.call_deferred()
			elif k == "essen":
				spiel.spiel.iss()
			elif k == "admin":
				spiel._zeige.call_deferred(spiel.admin)
			else:
				finger[i] = k
			return
	if pos.x < get_viewport_rect().size.x * 0.45 and stick_finger == -1:
		stick_finger = i
		stick_start = pos
	elif blick_finger == -1:
		blick_finger = i

func gedrueckt(name: String) -> bool:
	return name in finger.values()

func _draw() -> void:
	if not spieler.aktiv:
		return
	var f := get_theme_default_font()
	var t := _tasten()
	for k in t:
		draw_circle(t[k][0], t[k][1], Color(0, 0, 0, 0.55 if gedrueckt(k) else 0.3))
		draw_string(f, t[k][0] + Vector2(-t[k][1], 6), t[k][2], HORIZONTAL_ALIGNMENT_CENTER, t[k][1] * 2, 18)
	var mitte := stick_start if stick_finger != -1 else Vector2(140, get_viewport_rect().size.y - 140)
	draw_circle(mitte, 80, Color(0, 0, 0, 0.2))
	draw_circle(mitte + spieler.t_ein * 80, 34, Color(1, 1, 1, 0.45))
