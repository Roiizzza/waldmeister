extends SceneTree
## Bedient das Spiel wie ein Finger: Menüs, Steuerung, Händler, Speichern.

var spiel
var fehler := 0
var bild := 0

func ok(b: bool, was: String) -> void:
	print(("ok   " if b else "FEHL ") + was)
	if not b:
		fehler += 1

func finger(p: Vector2, unten: bool, nr := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.position = p
	e.pressed = unten
	e.index = nr
	spiel.hud._input(e)

func tippe(n: String) -> bool:
	spiel.hud.queue_redraw()
	await process_frame
	await process_frame
	if not spiel.hud.knoepfe.has(n):
		return false
	var p: Vector2 = spiel.hud.knoepfe[n].get_center()
	finger(p, true)
	finger(p, false)
	return true

func warte(n: int) -> void:
	for i in n:
		await process_frame

func _initialize() -> void:
	DirAccess.remove_absolute("user://almbauer-stand.cfg")
	lauf.call_deferred()

func starte() -> void:
	spiel = load("res://haupt.tscn").instantiate()
	root.add_child(spiel)
	await warte(3)

func lauf() -> void:
	root.size = Vector2i(1280, 720)
	RenderingServer.render_loop_enabled = true
	await starte()
	ok(spiel.zustand == "titel" and not spiel.hat_stand, "Start ohne Spielstand zeigt Titel")
	ok(await tippe("hilfe"), "So geht's antippbar")
	ok(await tippe("zurueck") and spiel.zustand == "titel", "zurück zum Titel")
	ok(await tippe("neu") and spiel.zustand == "spiel", "Spielen startet")
	var hud = spiel.hud
	var start: Vector2 = spiel.a.ort
	finger(Vector2(200, 500), true, 1)
	var d := InputEventScreenDrag.new()
	d.index = 1
	d.position = Vector2(200, 400)
	hud._input(d)
	await warte(60)
	ok(spiel.a.ort.y < start.y - 2.0, "Stick nach oben läuft bergauf")
	finger(Vector2(200, 400), false, 1)
	var still: Vector2 = spiel.a.ort
	await warte(20)
	ok(spiel.a.ort.distance_to(still) < 0.5, "Loslassen hält an")
	var reif: Array = spiel.a.felder.filter(func(c): return c.gras > 0.6)
	ok(reif.size() >= 6, "Zum Start stehen reife Wiesen (%d)" % reif.size())
	spiel.a.ort = Vector2(reif[0].x, reif[0].z)
	await warte(3)
	ok(spiel.a.angebot()[0] == "maehen", "In der Wiese wird MÄHEN angeboten")
	finger(hud.tasten_ort(0)[0], true, 2)
	await warte(240)
	finger(hud.tasten_ort(0)[0], false, 2)
	ok(spiel.a.st.gemaeht > 0, "Halten der großen Taste mäht (%d)" % spiel.a.st.gemaeht)
	finger(hud.tasten_ort(1)[0], true, 3)
	await warte(3)
	finger(hud.tasten_ort(1)[0], false, 3)
	ok(spiel.a.rufe > 0.0, "RUF-Taste ruft")
	ok(await tippe("pause") and spiel.zustand == "pause", "Pause")
	var t: float = spiel.a.zeit
	await warte(20)
	ok(spiel.a.zeit == t, "In der Pause steht die Zeit")
	ok(await tippe("buch") and spiel.zustand == "buch", "Hofbuch")
	ok(await tippe("spiel") and spiel.zustand == "spiel", "zurück ins Spiel")
	spiel.a.ort = Land.HAENDLER
	await warte(3)
	ok(spiel.a.angebot()[0] == "laden", "Händler bietet Laden an")
	spiel.a.geld = 500
	finger(hud.tasten_ort(0)[0], true, 2)
	await warte(3)
	finger(hud.tasten_ort(0)[0], false, 2)
	ok(spiel.zustand == "laden", "Laden öffnet")
	ok(await tippe("kauf:hund") and spiel.a.habe.has("hund") and spiel.a.geld == 280, "Hund gekauft, 220 abgezogen")
	ok(not await tippe("kauf:hund"), "Hund nicht doppelt kaufbar")
	ok(await tippe("spiel"), "Laden schließen")
	var geld: int = spiel.a.geld
	ok(await tippe("pause") and await tippe("titel") and spiel.zustand == "titel", "ins Hauptmenü")
	spiel.free()
	await starte()
	ok(spiel.hat_stand and spiel.a.geld == geld and spiel.a.habe.has("hund"), "Spielstand nach Neustart da")
	ok(await tippe("neu") and spiel.zustand == "neu_frage", "Neues Spiel fragt nach")
	ok(await tippe("titel") and spiel.a.geld == geld, "Nein behält den Hof")
	ok(await tippe("ton") and not spiel.ton.an, "Ton aus")
	ok(await tippe("grafik") and not spiel.hoch, "Grafik Schnell baut die Welt neu")
	ok(await tippe("weiter_stand") and spiel.zustand == "spiel", "Weiterspielen")
	spiel.a.auftrag = spiel.a.AUFTRAEGE.size() - 1
	spiel.a.st.einnahmen = 6500
	await warte(5)
	ok(spiel.zustand == "finale", "Letzter Auftrag führt zum Finale")
	ok(await tippe("spiel") and spiel.zustand == "spiel" and spiel.a.fertig, "Weiterbauern nach dem Finale")
	for w in ["gewitter", "nebel", "regen", "schnee"]:
		spiel.a.wetter = w
		await warte(10)
	for j in 4:
		spiel.a.tag = j * 4
		await warte(10)
	print("Fehler: %d" % fehler)
	DirAccess.remove_absolute("user://almbauer-stand.cfg")
	quit(1 if fehler else 0)
