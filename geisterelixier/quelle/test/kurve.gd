extends SceneTree
## Sucht je Level eine Variante mit passender Gewinnquote. Ausgabe: VAR-Zeile für logic.gd. A und B = Levelbereich.
static func ziel(n: int) -> int: return 100 if n < 4 else 18 if Logic.master(n) else maxi(34, 104 - n * 6) if n < 12 else maxi(28, 36 - (n - 12) / 5)
func _init():
	var out := []
	for n in range(int(OS.get_environment("A")), int(OS.get_environment("B")) + 1):
		var best := [999, 0, 0, 0]
		for va in 45:
			seed(n * 100 + va); var L := Logic.build(n, va)
			if not Logic.solves(L.order, L.queue, L.max): continue
			if n == 2 and L.crystals.is_empty() or n == 3 and not L.order.any(func(b): return b.ice > 0) or n == 5 and not L.order.any(func(b): return b.mist): continue
			if n < 8 and L.order.size() < Logic.conf(n).count - 3: continue
			var a := 0; var b := 0
			for i in 40: a += Logic.bot(L, true); b += Logic.bot(L, true, 5)
			a = a * 100 / 40; b = b * 100 / 40; var d := absi(a - ziel(n)) + maxi(0, 50 - b) * 2
			if d < best[0]: best = [d, va, a, b]
			if d <= 5: break
		out.append(best[1]); print(n, " Ziel ", ziel(n), " klug ", best[2], " +Sockel ", best[3], " Var ", best[1])
	print("VAR ", out); quit()
