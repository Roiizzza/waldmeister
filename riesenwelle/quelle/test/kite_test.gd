extends SceneTree
## Autopilot fährt und springt in allen Revieren. godot --headless -s res://test/kite_test.gd

func _process(_d: float) -> bool:
	var fehler := 0
	for i in 3:
		var k := Kite.new(FreiMeer.new(i))
		var stuerze := {}
		var vmax := 0.0
		while k.zeit < 180.0:
			k.schritt(1.0 / 60.0, k.auto())
			vmax = maxf(vmax, k.v)
			for ev in k.ereignisse:
				if ev[0] == "sturz":
					stuerze[ev[1]] = stuerze.get(ev[1], 0) + 1
			k.ereignisse.clear()
			if not is_finite(k.x + k.y + k.z) or Vector2(k.x, k.z).length() > Kite.GRENZE + 60.0:
				fehler += 1
				break
		if k.st.spruenge < 10:
			fehler += 1
		print("%-13s Punkte %d  Sprünge %d  Höhe %.1f  Luft %.1f  Ringe %d  vmax %.0f km/h  %s" % [k.m.d.name, k.punkte, k.st.spruenge, k.st.max_hoehe, k.st.max_luft, k.st.ringe, vmax * 3.6, stuerze])
	# gegen den Wind darf man nicht vorankommen
	var g := Kite.new(FreiMeer.new(0))
	g.psi = -PI / 2.0
	for i in 600:
		g.schritt(1.0 / 60.0, Eingabe.new())
	print("Gegenwind: z=%.1f v=%.1f" % [g.z, g.v])
	if g.z < -25.0:
		fehler += 1
	print("Fehler: %d" % fehler)
	quit()
	return true
