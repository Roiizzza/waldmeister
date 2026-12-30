extends SceneTree
# Prueft jedes Level auf Loesbarkeit: godot --headless -s test/loesen.gd
func _init():
	for i in Levels.ALLE.size():
		var s := Sim.new()
		s.setup(i)
		var p := Planer.new()
		p.begin(s, s.start[0], s.start[1])
		var t := Time.get_ticks_msec()
		p.work(60000000)
		var star := []
		for r in 2:
			var q := Planer.new()
			q.goal_cell = s.star
			q.goal_role = r
			q.begin(s, s.start[0], s.start[1])
			q.work(60000000)
			star.append(q.found)
		var out := ""
		for x in p.plan: out += "%s:%s%s " % ["Z" if x.r == 0 else "F", x.t, (" " + s.objs[x.i].ch) if x.has("i") else str(s.xy(x.c))]
		print("%2d %-22s %s Schritte=%d Knoten=%d %dms Knopf=%s\n   %s" % [i, Levels.ALLE[i].name, "OK" if p.found else "UNLOESBAR", p.plan.size(), p.head, Time.get_ticks_msec() - t, star, out])
	quit()
