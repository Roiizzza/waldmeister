extends SceneTree
## Jeder Einsatz muss vom Autopiloten schaffbar sein:
## godot --headless --fixed-fps 30 -s res://test/einsatz_test.gd -- [namen]

var liste := ["faellen", "seilkran", "verladen", "truck", "heli", "sumpf"]
var e: Einsatz
var i := -1
var erg := {}
var fehler := 0
var wetter := ["klar", "regen", "wind"]
var w := 0

func _initialize() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		liste = OS.get_cmdline_user_args()

func _naechster() -> bool:
	w += 1
	if i < 0 or w >= wetter.size():
		w = 0
		i += 1
	if i >= liste.size():
		return false
	if e:
		e.free()
	erg = {}
	e = load("res://scripts/job_%s.gd" % liste[i]).new()
	e.wetter = wetter[w]
	e.fertig.connect(func(r): erg = r)
	root.add_child(e)
	return true

func _process(_d: float) -> bool:
	if e == null or not erg.is_empty():
		if e:
			var ok: bool = erg.sterne >= 2
			fehler += 0 if ok else 1
			print("%s %-9s %-6s Sterne %d  %.1f fm  Schaden %.2f  Rest %ds  %s" % ["OK  " if ok else "FEHL", liste[i], wetter[w], erg.sterne, erg.holz, erg.schaden, int(e.rest), erg.grund])
		if not _naechster():
			print("Fehler: %d" % fehler)
			quit(1 if fehler else 0)
			return true
	# viele Physikschritte je Bild, damit der Test schnell ist
	for k in 600:
		if not erg.is_empty():
			break
		e.lauf(1.0 / 60.0, e.auto())
		if k % 4 == 0:
			e.aktualisiere(4.0 / 60.0)
	return false
