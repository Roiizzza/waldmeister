extends SceneTree
## Klickt durch alle Menüs und beide Modi. godot --headless -s res://test/ablauf_test.gd

var s
var t := 0
var folge := ["hilfe", "titel", "kite_wahl", "kite_hilfe", "kite_wahl", "kite:0", "kite_pause", "kite_weiter", "kite_pause", "kite_neu", "kite_pause", "grafik", "kite_pause", "kite_ende", "kite_neu", "kite_pause", "kite_ende", "kite_wahl", "titel", "wahl", "welle:3", "pause", "weiter", "pause", "wahl", "welle:4", "pause", "nochmal", "pause", "wahl", "titel", "kite_wahl", "kite:2", "kite_pause", "kite_ende", "kite_wahl", "titel", "level_wahl", "level:0", "kite_pause", "kite_neu", "kite_pause", "level_wahl", "level:19", "kite_pause", "level_wahl", "titel", "kite_wahl", "kite:1"]

func _process(_d: float) -> bool:
	if s == null:
		s = load("res://haupt.tscn").instantiate()
		s.testlauf = true
		root.add_child(s)
		return false
	t += 1
	if t % 4 == 0:
		if folge.is_empty():
			print("Ablauf fertig, Zustand ", s.zustand)
			return true
		var n: String = folge.pop_front()
		if n == "grafik":
			s.hoch = not s.hoch
			s.lade_kite(s.kite_nr)
		else:
			s._knopf(n)
	return false
