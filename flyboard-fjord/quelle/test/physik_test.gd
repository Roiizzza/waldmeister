extends SceneTree
## godot --headless -s res://test/physik_test.gd

var fehler := 0

func pruefe(name_: String, ok: bool, info: String = "") -> void:
	print(("OK   " if ok else "FEHL ") + name_ + "  " + info)
	if not ok:
		fehler += 1

func neu() -> Physik:
	var p := Physik.new()
	p.jet_pos = Vector3(0, 0, 6)
	return p

func lauf(p: Physik, s: float, lenk: Vector2, gas: float) -> void:
	for i in int(s * 90):
		p.schritt(1.0 / 90.0, lenk, gas)

func _init() -> void:
	var p := neu()
	lauf(p, 6, Vector2.ZERO, 0.0)
	pruefe("ohne Gas ins Wasser, sanft treibend", p.pos.y < 0.3 and p.pos.y > -1.8 and p.sturz <= 0.0, "y=%.2f" % p.pos.y)
	var hoehen := []
	for g in [0.5, 0.6, 0.75, 1.0]:
		p = neu()
		lauf(p, 12, Vector2.ZERO, g)
		hoehen.append(p.pos.y)
	pruefe("mehr Gas = höher", hoehen[0] < hoehen[1] and hoehen[1] < hoehen[2] and hoehen[2] <= hoehen[3], str(hoehen))
	pruefe("Schlauch begrenzt die Höhe", hoehen[3] < Physik.SCHLAUCH + 0.1)
	p = neu()
	lauf(p, 10, Vector2(0, 1), 0.6)
	var v := Vector2(p.vel.x, p.vel.z).length()
	pruefe("vorneigen beschleunigt", v > 9.0 and v < 20.0 and p.pos.z < -60.0, "%.1f m/s, s=%.0f, y=%.1f" % [v, -p.pos.z, p.pos.y])
	pruefe("Jetski wird mitgezogen", p.jet_pos.distance_to(p.pos) <= Physik.SCHLAUCH + 0.1, "%.1f m" % p.jet_pos.distance_to(p.pos))
	p = neu()
	lauf(p, 2, Vector2(1, 0.3), 0.55)
	pruefe("rechts lenken dreht rechts", p.vorwaerts().x > 0.2 and p.pos.x > 0.0)
	for hoehe_gas in [0.47, 0.6]:
		p = neu()
		var ok := [false]
		p.ereignis.connect(func(a, _w): if a == "delfin": ok[0] = true)
		lauf(p, 8, Vector2(0, 0.5), hoehe_gas)
		var start := p.pos.y
		p.starte_trick("delfin")
		lauf(p, 5, Vector2(0, 0.3), hoehe_gas)
		pruefe("delfin aus der Fahrt", ok[0] if start <= 9.0 else not ok[0], "Start %.1f m" % start)
	for t in ["salto", "schraube", "delfin"]:
		p = neu()
		var fertig := [false]
		p.ereignis.connect(func(a, _w): if a == t: fertig[0] = true)
		lauf(p, 6, Vector2.ZERO, 0.75 if t == "salto" else 0.53)
		var h0 := p.pos.y
		p.starte_trick(t)
		var tief := 99.0
		var stuerze := false
		for i in 450:
			p.schritt(1.0 / 90.0, Vector2.ZERO, 0.7)
			tief = minf(tief, p.pos.y)
			stuerze = stuerze or p.sturz > 0.0
		pruefe(t + " gelingt", fertig[0] and not stuerze and (t != "delfin" or tief < -0.1), "Start %.1f m, tiefster %.1f m" % [h0, tief])
	p = neu()
	lauf(p, 4, Vector2.ZERO, 0.49)
	p.pos.y = 2.0
	p.vel = Vector3.ZERO
	var h := p.pos.y
	p.starte_trick("salto")
	var gestuerzt := false
	for i in 300:
		p.schritt(1.0 / 90.0, Vector2.ZERO, 0.45)
		gestuerzt = gestuerzt or p.sturz > 0.0
	pruefe("Salto zu niedrig = Sturz", gestuerzt, "Start %.1f m" % h)
	p = neu()
	p.pos.y = 12.0
	p.gas = 0.0
	p.roll = 1.2
	gestuerzt = false
	for i in 200:
		p.schritt(1.0 / 90.0, Vector2(2.6, 0), 0.0)
		gestuerzt = gestuerzt or p.sturz > 0.0
	pruefe("flach aufklatschen = Sturz", gestuerzt)
	print("Fehler: %d" % fehler)
	quit(1 if fehler else 0)
