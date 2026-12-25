# Rauchtest: godot --headless --fixed-fps 60 -s test.gd
extends SceneTree
var m
var t := 0
var fehler := 0

func _initialize() -> void:
	m = load("res://main.tscn").instantiate()
	root.add_child(m)

func pruefe(name: String, ok: bool) -> void:
	print(("ok   " if ok else "FEHLT ") + name)
	if not ok:
		fehler += 1

func _process(_d) -> bool:
	t += 1
	var s = m.spiel
	if t == 5:
		m._neu()
	if t == 60:
		pruefe("Start am Boden", m.spieler.is_on_floor())
		pruefe("Gegner geplant", s.spawns.size() > 60)
		for k in ["Holz", "Stein", "Leder", "Erz"]:
			s.gib(k, 30)
		for n in s.REZEPTE:
			s.stelle_her(n)
		pruefe("alles hergestellt", s.besitz.size() == 5)
		s.spawne_vor_spieler("wolf")
		m.spieler.unverwundbar = true
	if t > 60 and t < 400 and t % 40 == 0:
		s.angriff()
	if t == 400:
		pruefe("Wolf besiegt und Beute", s.inventar.get("Fleisch", 0) >= 2)
		s._betrete_mine()
	if t == 520:
		pruefe("steht in der Mine", m.spieler.is_on_floor() and m.spieler.position.y < -250)
		for g in s.get_children():
			if g is CharacterBody3D and g.art == "riesenskorpion":
				g.treffer(999.0)
		pruefe("Boss tot", s.boss_tot)
		m.spieler.setze(s.MINE + Vector3(0, 0.3, -66))
	if t == 560:
		var vorher: int = s.inventar.get("Kristall", 0)
		s.nutze()
		pruefe("Schatz geöffnet", s.inventar.get("Kristall", 0) == vorher + 3)
		s.zum_eingang()
	if t == 620:
		pruefe("wieder oben", m.spieler.position.y > -10)
		m.spieler.unverwundbar = false
		m.spieler.verletze(999.0)
		pruefe("Rucksack liegt, Inventar leer", not s.rucksack.is_empty() and s.inventar.is_empty())
		m._speichern()
		m._laden()
		pruefe("Besitz gespeichert", s.besitz.size() == 5 and s.boss_tot)
	if t == 660:
		print("Fehler: ", fehler)
		return true
	return false
