class_name Schau
extends SubViewportContainer
# Spielt eine kleine Musterlösung in Schleife vor
signal satz(t: String)
var g := 0
var kap := 0
var d: Dictionary
var vp := SubViewport.new()
var brett: Brett
var i := 0
var pause := 0.6
var kamera := Camera3D.new()

func _init(spiel: int, kapitel: int, daten: Dictionary) -> void:
	g = spiel
	kap = kapitel
	d = daten
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vp)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	Spiellicht.setze(vp, Color(Brett.THEMEN[g][kap].tief), false)
	kamera.fov = 24
	vp.add_child(kamera)
	_neu()

func _neu() -> void:
	if brett: brett.queue_free()
	brett = Brett.new(g, d.lv, kap, d.e[0].a, false)
	brett.aktiv(2)
	vp.add_child(brett)
	i = 1
	pause = 0.9
	var m := Vector3(brett.W / 2.0, 0, brett.H / 2.0 - 0.1)
	var weg := Vector3(0, 0.88, 0.48) * maxf(brett.W * 1.38, brett.H * 3.2) * 0.86
	kamera.transform = Transform3D(Basis.looking_at(-weg), m + weg)

func _process(dt: float) -> void:
	if not brett.ruhig(): return
	pause -= dt
	if pause > 0: return
	if i >= d.e.size():
		_neu()
		return
	var e: Dictionary = d.e[i]
	satz.emit(e.s)
	brett.spiele(e)
	i += 1
	pause = 1.0 if i < d.e.size() else 2.0
