extends Node
func _ready():
	var m = load("res://main.tscn").instantiate(); add_child(m); m.auto_q = false; RenderingServer.render_loop_enabled = false
	for n in [1, 6, 10, 15, 20, 33]:
		m.start(n); for i in 8: await get_tree().process_frame
		if m.amm.visible_instance_count != m.bots.size(): print("FEHLER: Pfeile fehlen in Level ", n)
		var k := 0; var un := 0; var fr := 0
		while not m.over and fr < 30000:
			fr += 1; await get_tree().process_frame
			if fr % 9: continue
			if k < m.bots.size() and m.free_ped() != null and m.bots[k].st == "board": m.tap(m.bots[k]); if m.bots[k].st != "board" and m.bots[k].st != "bump": k += 1
			if randf() < 0.03 and m.hist.size() and un < 25: m.undo(); un += 1; k -= 1
		var tot := 0; for b in m.bots: tot += b.lit - b.cap
		print("Level ", n, " gewonnen ", m.bots.all(func(b): return b.st == "gone"), " undo ", un, " Rest ", m.queue.size(), " Diff ", tot, " Sek ", fr / 60)
	# Sackgasse, dann Extra-Sockel, Zeitumkehr und Zauberstab
	m.start(18); var g := 0
	while not m.over and g < 20000:
		g += 1; await get_tree().process_frame
		if g % 9 or m.free_ped() == null: continue
		var f = m.bots.filter(func(b): return b.st == "board" and b.ice <= m.gone and Logic.scan(m.grid, b.p, b.d).hit < 0)
		if f.size(): f.sort_custom(func(a, b): return m.ring.count(a.el) < m.ring.count(b.el)); m.tap(f[0])
	print("Sackgasse ", m.over, " gone ", m.gone); m.extra(); print("frei ", m.free_ped() != null, " over ", m.over)
	m.mode = true; var bl = m.bots.filter(func(b): return b.st == "board" and Logic.scan(m.grid, b.p, b.d).hit >= 0)[0]; m.tap(bl); print("Stab ", bl.st)
	for i in 90: await get_tree().process_frame
	print("over ", m.over, " -> ", bl.st); m.undo(); m.undo(); print("undo ", bl.st, " over ", m.over, " frei ", m.free_ped() != null); get_tree().quit()
