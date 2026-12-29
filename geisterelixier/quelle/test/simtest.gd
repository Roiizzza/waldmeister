extends SceneTree
func _init():
	var bad := 0
	for n in 121:
		if n == 0: continue
		var t := Time.get_ticks_msec(); var L := Logic.build(n); t = Time.get_ticks_msec() - t
		if not Logic.solves(L.order, L.queue, L.max): bad += 1
		if n in [1,2,3,5,7,9,11,14,18,25,40,80]:
			var a := 0; var b := 0
			for i in 40:
				var x := Logic.bot(L, false); var y := Logic.bot(L, true)
				if x < 0 or y < 0: print("DEADLOCK ", n, x, y)
				a += x; b += y
			print(n, " Flaschen ", L.order.size(), " ice ", L.order.filter(func(q): return q.ice > 0).size(), " mist ", L.order.filter(func(q): return q.mist).size(), " kr ", L.crystals.size(), " zufall ", a * 100 / 40, "% klug ", b * 100 / 40, "% ", t, "ms")
	print("unloesbar ", bad); quit()
