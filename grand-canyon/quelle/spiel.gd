# Spielinhalt: Gegner, Sammeln, Kisten, Herstellen und die Alte Mine.
extends Node3D

const Gegner := preload("res://gegner.gd")
const MINE := Vector3(0, -300, 0)
const REZEPTE := {
	"Steinaxt": [{"Holz": 3, "Stein": 2}, "Mehr Schaden, doppelt Holz"],
	"Spitzhacke": [{"Holz": 3, "Stein": 4}, "Nötig für Erz und Kristall"],
	"Speer": [{"Holz": 5, "Stein": 3, "Leder": 2}, "Lange Reichweite"],
	"Lederkleidung": [{"Leder": 6}, "30 % weniger Schaden"],
	"Eisenschwert": [{"Holz": 3, "Erz": 8, "Leder": 2}, "Höchster Schaden"],
}

var main
var welt
var spieler
var inventar := {}
var besitz: Array = []
var punkte: Array = []   # sammelbare Dinge: {knoten, art, pos, bereit}
var spawns: Array = []   # {art, pos, gegner, timer}
var mine_offen := false
var boss_tot := false
var in_mine := false
var rucksack: Dictionary = {}
var _schlag := 0.0

func starte() -> void:
	_verteile_punkte()
	_verteile_gegner()
	_baue_mine()

func _verteile_punkte() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	# art, Modell, Anzahl, von, bis, Höhe
	for e in [["Holz", "baumstumpf", 25, 25.0, 450.0, 1.0], ["Stein", "steinhaufen", 25, 25.0, 450.0, 1.3],
			["Erz", "erzader", 24, 350.0, 1300.0, 1.8], ["Kristall", "kristall", 14, 900.0, 1900.0, 2.2],
			["Kiste", "truhe", 12, 300.0, 1900.0, 1.1]]:
		var n := 0
		var versuche := 0
		while n < e[2] and versuche < 4000:
			versuche += 1
			var p := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(e[3], e[4])
			if not _flach(p.x, p.y):
				continue
			var k: Node3D = welt._modell(e[1], p.x, p.y, e[5], rng.randf() * TAU)
			punkte.append({"knoten": k, "art": e[0], "pos": k.position, "bereit": 0.0})
			n += 1
	# Vorräte direkt beim Lager zum Anfangen
	for e in [["Holz", "baumstumpf", -14, 9], ["Holz", "baumstumpf", -17, -6], ["Stein", "steinhaufen", 9, -16], ["Stein", "steinhaufen", 19, 12]]:
		var k: Node3D = welt._modell(e[1], e[2], e[3], 1.1)
		punkte.append({"knoten": k, "art": e[0], "pos": k.position, "bereit": 0.0})

func _flach(x: float, z: float) -> bool:
	return welt.hoehe(x, z) > 2.0 and abs(welt.hoehe(x + 2, z) - welt.hoehe(x - 2, z)) < 2.0 and abs(welt.hoehe(x, z + 2) - welt.hoehe(x, z - 2)) < 2.0

func _verteile_gegner() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 123
	# Zone: von, bis, Anzahl, Arten
	for z in [[60.0, 400.0, 14, ["skorpion", "skorpion", "kojote"]], [400.0, 1000.0, 30, ["schlange", "wolf", "kojote"]],
			[1000.0, 1800.0, 30, ["puma", "wolf"]], [1800.0, 2400.0, 14, ["echse", "puma"]]]:
		var n := 0
		var versuche := 0
		while n < z[2] and versuche < 4000:
			versuche += 1
			var p := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(z[0], z[1])
			if abs(p.x) > welt.HALB - 10 or abs(p.y) > welt.HALB - 10 or not _flach(p.x, p.y):
				continue
			spawns.append({"art": z[3][rng.randi() % z[3].size()], "pos": Vector3(p.x, welt.hoehe(p.x, p.y) + 0.3, p.y), "gegner": null, "timer": 0.0})
			n += 1

func _setze_gegner(art: String, pos: Vector3) -> Node:
	var g = Gegner.new()
	g.art = art
	g.heim = pos
	g.spieler = spieler
	g.tot.connect(_beute)
	add_child(g)
	return g

func _beute(g) -> void:
	var t: Array = []
	for k in g.daten[6]:
		gib(k, g.daten[6][k])
		t.append("+%d %s" % [g.daten[6][k], k])
	if g.art == "riesenskorpion":
		boss_tot = true
		main._melde("Der Riesenskorpion ist besiegt!")
	else:
		main._melde(", ".join(t))

# ---------- Alte Mine ----------
func _block(pos: Vector3, groesse: Vector3, farbe: String) -> void:
	var k := StaticBody3D.new()
	k.position = MINE + pos
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = groesse
	mi.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(farbe)
	mi.material_override = m
	k.add_child(mi)
	var cs := CollisionShape3D.new()
	var f := BoxShape3D.new()
	f.size = groesse
	cs.shape = f
	k.add_child(cs)
	add_child(k)

func _baue_mine() -> void:
	# Eingang in der Welt
	var p := Vector2(-260, -360)
	for i in 200:
		if _flach(p.x, p.y):
			break
		p += Vector2(-7, -5)
	var k: Node3D = welt._modell("hoehle", p.x, p.y, 7.0, 0.0, false)
	punkte.append({"knoten": k, "art": "Eingang", "pos": k.position, "bereit": 0.0})
	# Drei Räume hintereinander, Richtung -Z
	_block(Vector3(0, -1, -30), Vector3(22, 2, 84), "4a3428")
	for x in [-10.0, 10.0]:
		_block(Vector3(x, 4, -30), Vector3(2, 10, 84), "6b4a35")
	_block(Vector3(0, 4, 11), Vector3(22, 10, 2), "6b4a35")
	_block(Vector3(0, 4, -72), Vector3(22, 10, 2), "6b4a35")
	for z in [-14.0, -44.0]:
		for x in [-6.5, 6.5]:
			_block(Vector3(x, 4, z), Vector3(7, 10, 2), "5a3d2c")
		_block(Vector3(0, 8, z), Vector3(6, 1, 1), "8a5a2b")
	_block(Vector3(0, 10, -30), Vector3(22, 1, 84), "2e2018")
	for z in [2.0, -16.0, -30.0, -46.0, -62.0]:
		var licht := OmniLight3D.new()
		licht.position = MINE + Vector3(0, 6, z)
		licht.light_color = Color("ff9a3c")
		licht.omni_range = 21.0
		licht.light_energy = 3.2
		add_child(licht)
		_mine_modell("feuerschale", Vector3(-8, 0, z), 1.2)
	_mine_modell("lore", Vector3(6, 0, -4), 1.5)
	_mine_modell("spitzhacke", Vector3(7.5, 0, -8), 1.2)
	for e in [["Erz", "erzader", Vector3(-6, 0, -24)], ["Erz", "erzader", Vector3(7, 0, -36)], ["Erz", "erzader", Vector3(-7, 0, -38)],
			["Schatz", "truhe", Vector3(0, 0, -68)], ["Ausgang", "wegweiser", Vector3(4, 0, 7)]]:
		var m := _mine_modell(e[1], e[2], 1.6 if e[0] != "Schatz" else 1.3)
		punkte.append({"knoten": m, "art": e[0], "pos": m.position, "bereit": 0.0})

func _mine_modell(datei: String, pos: Vector3, hoch: float) -> Node3D:
	var k: Node3D = welt._modell(datei, 0, 0, hoch, 0.0, false)
	k.position = MINE + pos
	return k

func _betrete_mine() -> void:
	in_mine = true
	for g in get_tree().get_nodes_in_group("mine"):
		g.queue_free()
	var liste := [["skorpion", Vector3(-4, 0.3, -24)], ["skorpion", Vector3(5, 0.3, -32)], ["schlange", Vector3(0, 0.3, -38)]]
	if not boss_tot:
		liste.append(["riesenskorpion", Vector3(0, 0.3, -62)])
	for e in liste:
		_setze_gegner(e[0], MINE + e[1]).add_to_group("mine")
	spieler.setze(MINE + Vector3(0, 0.3, 5))
	spieler.drehpunkt.rotation.y = 0.0
	main._melde("Alte Mine: Ganz hinten wartet die Schatztruhe.")

func verlasse_mine() -> void:
	in_mine = false
	for g in get_tree().get_nodes_in_group("mine"):
		g.queue_free()

func zum_eingang() -> void:
	verlasse_mine()
	for p in punkte:
		if p.art == "Eingang":
			var x: float = p.pos.x
			var z: float = p.pos.z + 7.0
			spieler.setze(Vector3(x, welt.hoehe(x, z) + 1.0, z))

# ---------- Inventar, Nutzen, Kampf ----------
func gib(art: String, n: int) -> void:
	inventar[art] = inventar.get(art, 0) + n

func kann(name: String) -> bool:
	for k in REZEPTE[name][0]:
		if inventar.get(k, 0) < REZEPTE[name][0][k]:
			return false
	return not besitz.has(name)

func stelle_her(name: String) -> void:
	if not kann(name):
		return
	for k in REZEPTE[name][0]:
		inventar[k] -= REZEPTE[name][0][k]
	besitz.append(name)
	main._melde(name + " hergestellt")

func an_werkbank() -> bool:
	return Vector2(spieler.position.x + 7.0, spieler.position.z + 3.0).length() < 5.0 and not in_mine

func naechster() -> Variant:
	var best = null
	var bd := 3.6
	for p in punkte:
		if p.bereit > 0.0:
			continue
		var d: float = spieler.position.distance_to(p.pos)
		if d < (6.0 if p.art == "Eingang" else bd):
			best = p
			bd = d
	return best

func hinweistext() -> String:
	if not rucksack.is_empty() and spieler.position.distance_to(rucksack.pos) < 3.5:
		return "Nutzen: Rucksack aufheben"
	if an_werkbank():
		return "Nutzen: Werkbank"
	var p = naechster()
	if p == null:
		return ""
	return "Nutzen: " + {"Eingang": "Alte Mine betreten", "Ausgang": "Mine verlassen", "Kiste": "Truhe öffnen", "Schatz": "Schatz öffnen"}.get(p.art, p.art + " abbauen")

func nutze() -> void:
	if not rucksack.is_empty() and spieler.position.distance_to(rucksack.pos) < 3.5:
		for k in rucksack.inhalt:
			gib(k, rucksack.inhalt[k])
		rucksack.knoten.queue_free()
		rucksack = {}
		main._melde("Rucksack zurückgeholt")
		return
	if an_werkbank():
		main.oeffne_werkbank()
		return
	var p = naechster()
	if p == null:
		return
	match p.art:
		"Eingang": _betrete_mine()
		"Ausgang": zum_eingang()
		"Schatz":
			if not boss_tot:
				main._melde("Besiege zuerst den Riesenskorpion.")
				return
			gib("Erz", 10); gib("Leder", 6); gib("Kristall", 3)
			_verbrauche(p, 600.0)
			main._melde("+10 Erz, +6 Leder, +3 Kristall")
		"Kiste":
			gib("Holz", 4); gib("Stein", 3); gib("Fleisch", 2); gib("Leder", 2)
			_verbrauche(p, 300.0)
			main._melde("+4 Holz, +3 Stein, +2 Fleisch, +2 Leder")
		_:
			if p.art in ["Erz", "Kristall"] and not besitz.has("Spitzhacke"):
				main._melde("Dafür brauchst du eine Spitzhacke (Werkbank).")
				return
			var n := 4 if p.art == "Holz" and besitz.has("Steinaxt") else 2
			gib(p.art, n)
			_verbrauche(p, 90.0)
			main._melde("+%d %s" % [n, p.art])

func _verbrauche(p: Dictionary, sekunden: float) -> void:
	p.bereit = sekunden
	p.knoten.visible = false
	p.knoten.process_mode = Node.PROCESS_MODE_DISABLED

func iss() -> void:
	if inventar.get("Fleisch", 0) > 0 and spieler.leben < 100.0:
		inventar["Fleisch"] -= 1
		spieler.leben = min(100.0, spieler.leben + 25.0)
		main._melde("Fleisch gegessen: +25 Leben")

func angriff() -> void:
	if _schlag > 0.0:
		return
	_schlag = 0.5
	var schaden := 10.0
	var weite := 2.6
	if besitz.has("Steinaxt"):
		schaden = 18.0
	if besitz.has("Speer"):
		schaden = 24.0
		weite = 4.0
	if besitz.has("Eisenschwert"):
		schaden = 40.0
		weite = maxf(weite, 3.2)
	spieler.schwung()
	var best = null
	var bd := INF
	for g in get_children():
		if g is CharacterBody3D and not g.is_queued_for_deletion():
			var d: float = g.global_position.distance_to(spieler.global_position) - 0.45 * g.daten[4]
			if d < weite and d < bd:
				best = g
				bd = d
	if best:
		var r: Vector3 = best.global_position - spieler.global_position
		spieler.figur.rotation.y = atan2(-r.x, -r.z)
		best.treffer(schaden)

func tod() -> void:
	if not rucksack.is_empty():
		rucksack.knoten.queue_free()
		rucksack = {}
	# Rucksack bleibt am Todesort (aus der Mine: am Eingang)
	if in_mine:
		zum_eingang()
	var voll := false
	for k in inventar:
		voll = voll or inventar[k] > 0
	if voll:
		var k: Node3D = welt._modell("rucksack", spieler.position.x, spieler.position.z, 0.8, 0.0, false)
		rucksack = {"knoten": k, "pos": k.position, "inhalt": inventar.duplicate()}
		inventar.clear()

func neu() -> void:
	verlasse_mine()
	inventar.clear()
	besitz.clear()
	boss_tot = false
	if not rucksack.is_empty():
		rucksack.knoten.queue_free()
		rucksack = {}
	for p in punkte:
		p.bereit = 0.001
	for s in spawns:
		if is_instance_valid(s.gegner):
			s.gegner.queue_free()
		s.gegner = null
		s.timer = 0.0

# Admin
func spawne_vor_spieler(art: String) -> void:
	var v: Vector3 = Basis(Vector3.UP, spieler.drehpunkt.rotation.y) * Vector3(0, 0.5, -8)
	_setze_gegner(art, spieler.position + v)

func _physics_process(dt: float) -> void:
	if spieler == null or not spieler.aktiv:
		return
	_schlag -= dt
	for p in punkte:
		if p.bereit > 0.0:
			p.bereit -= dt
			if p.bereit <= 0.0:
				p.knoten.visible = true
				p.knoten.process_mode = Node.PROCESS_MODE_INHERIT
	# Gegner nur in der Nähe erzeugen, neue nie direkt neben dem Spieler
	for s in spawns:
		s.timer -= dt
		var d: float = spieler.position.distance_to(s.pos)
		if is_instance_valid(s.gegner):
			if d > 260.0:
				s.gegner.queue_free()
				s.gegner = null
		elif s.gegner != null:
			s.gegner = null
			s.timer = 120.0
		elif s.timer <= 0.0 and d < 200.0 and d > 35.0:
			s.gegner = _setze_gegner(s.art, s.pos)
