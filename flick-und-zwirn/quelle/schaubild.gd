class_name Schaubild
extends SubViewportContainer
# Kleine Bühne: Zwei KIs spielen ein Mini-Level in Schleife vor, mit Untertitel
signal satz(t: String, r: int)
var welt := 0
var sim: Sim
var pos := [Vector2.ZERO, Vector2.ZERO]
var blick := [Vector2(1, 0), Vector2(1, 0)]
var tempo := [0.0, 0.0]
var kis: Array[KI] = []
var bilder: Array[Ansicht] = []
var vp := SubViewport.new()
var buehne := Node3D.new()
var ende := 0.0
var letzter := ""
var fallen_zeit := 0.0
var geschoben := 0.0

func _init(w: int) -> void:
	welt = w
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vp)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.add_child(buehne)
	_neu()

func _neu() -> void:
	for k in buehne.get_children(): k.queue_free()
	bilder.clear()
	kis.clear()
	letzter = ""
	ende = 0
	sim = Sim.new()
	sim.setup(welt * 3, [], Levels.DEMO[welt])
	var zeiten: bool = sim.lv.get("era", false)
	for r in (2 if zeiten else 1):
		var a := Ansicht.new(sim, r if zeiten else 1)
		a.allein = zeiten
		a.position.z = r * (sim.h + 0.1)
		a.rand_deko(false)
		buehne.add_child(a)
		bilder.append(a)
	for r in 2:
		pos[r] = _mitte(sim.start[r])
		tempo[r] = 0.0
		kis.append(KI.new(self, r))
		kis[r].warte = 1.0
	var dunkel := welt == 1
	Spiellicht.setze(buehne, Color(bilder[0].F.tief), dunkel)
	var k := Camera3D.new()
	k.fov = 24
	buehne.add_child(k)
	var hoehe: float = sim.h * bilder.size()
	var m := Vector3(sim.w / 2.0, 0, hoehe / 2.0 + 0.1)
	k.position = m + Vector3(0, 0.87, 0.5) * maxf(13.6, hoehe * 2.9)
	k.basis = Basis.looking_at(m - k.position)

func _mitte(c: int) -> Vector2: return Vector2(c % sim.w + 0.5, c / sim.w + 0.5)
func zelle(r: int) -> int: return int(pos[r].y) * sim.w + int(pos[r].x)
func benutze(r: int, i: int) -> void:
	bilder[r % bilder.size()].figuren[r].huepf = 1.0
	sim.st = sim.use(r, i, sim.st)
func tausche(_r: int) -> void: sim.st = sim.swap(sim.st, zelle(0), zelle(1))
func funke(r: int) -> void: if r == 1: fallen_zeit = 3.0

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	var m := sim.pressed(sim.st, zelle(0), zelle(1))
	if ende > 0:
		ende -= dt
		tempo = [0.0, 0.0]
		if ende <= 0:
			_neu()
			return
	else:
		for r in 2:
			var v := kis[r].tick(dt)
			tempo[r] = v.length()
			if tempo[r] > 0.05: blick[r] = v
			pos[r] += v * 2.6 * dt
		var s: Dictionary = {}
		for r in [0, 1]: if s.is_empty() and not kis[r].plan.is_empty(): s = kis[r].plan[0]
		if not s.is_empty():
			var t := Worte.schau(sim, s)
			if t != "" and t != letzter:
				letzter = t
				satz.emit(t, s.r)
		if sim.base[0][zelle(0)] == "Z" and sim.base[1][zelle(1)] == "Z":
			ende = 1.8
			satz.emit("Geschafft, wenn beide im Ziel stehen.", -1)
			for b in bilder: for f in b.figuren: f.huepf = 1.0
	fallen_zeit -= dt
	for b in bilder:
		b.fallen.visible = fallen_zeit > 0
		b.zeichne(pos, blick, tempo, m, dt)
