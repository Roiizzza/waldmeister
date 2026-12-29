extends SceneTree
## Gewinnquoten der Testspieler je Level: Zufall, vorausschauend, vorausschauend mit Extra-Sockel.
func _init():
	seed(5); var bad := 0; var sum := [0, 0, 0]; var c := 0
	for n in range(1, 41):
		var t := Time.get_ticks_msec(); var L := Logic.build(n); t = Time.get_ticks_msec() - t
		if not Logic.solves(L.order, L.queue, L.max): bad += 1
		var w := [0, 0, 0]
		for i in 25:
			var r := [Logic.bot(L, false), Logic.bot(L, true), Logic.bot(L, true, 5)]
			for k in 3:
				if r[k] < 0: print("DEADLOCK ", n)
				w[k] += r[k] * 4
		if n >= 9: c += 1; for k in 3: sum[k] += w[k]
		if n <= 14 or n % 5 == 0: print("%2d Fl %2d Max %2d | Zufall %3d klug %3d +Sockel %3d | %d ms" % [n, L.order.size(), L.max, w[0], w[1], w[2], t])
	print("Schnitt ab 9: ", sum.map(func(x): return x / c), " unloesbar ", bad); quit()
