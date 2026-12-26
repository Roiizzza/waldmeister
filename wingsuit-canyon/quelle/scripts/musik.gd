class_name Musik
extends Node
## Hintergrundmusik: ein Stück fürs Menü, eins für den Flug.
## Beim Start wechselt sie auf den nächsten Schlag des Menüstücks, der Einschlag des Flugstücks sitzt dadurch im Takt.
## Schleife: Kurz vor dem Ausklang startet dasselbe Stück neu, der alte Klang schwingt darüber aus.
## Im Browser spielt die Webseite die Musik (web/huelle.html), das lädt schneller und braucht wenig Speicher.

const STUECKE := {
	menue = {schleife = 168.0, schlag = 0.75, aus = 1.8},   ## aus = Sekunden zum Ausblenden, wenn das andere Stück kommt
	flug = {schleife = 144.0, schlag = 0.5, aus = 2.2},
}
const LAUT := -7.0       ## dB
const LEISE := -17.0     ## in der Pause und auf dem Ergebnisbild
var _netz := OS.has_feature("web")
var _spieler := {}       # Name -> [Spieler A, Spieler B]
var _vorn := {menue = 0, flug = 0}
var _jetzt := ""; var _ziel := ""; var _leise := false; var _warte := -1.0; var _gemeldet := ""

func _ready() -> void:
	if _netz: return
	for n in STUECKE:
		var s := []
		for i in 2: var a := AudioStreamPlayer.new(); a.stream = load("res://assets/musik_%s.ogg" % n); a.volume_db = -60.0; add_child(a); s.append(a)
		_spieler[n] = s

func spiele(name_: String, leise: bool, an: bool) -> void:
	_leise = leise
	if _netz:
		var m := "%s|%s|%s" % [name_, leise, an]
		if m != _gemeldet: _gemeldet = m; JavaScriptBridge.eval("window.wingMusik&&wingMusik('%s',%s,%s)" % [name_, str(leise).to_lower(), str(an).to_lower()])
		return
	if name_ == _ziel: return
	_ziel = name_; _warte = 0.0
	if _jetzt != "":   # bis zum nächsten Schlag warten
		var a: AudioStreamPlayer = _spieler[_jetzt][_vorn[_jetzt]]; var t: float = STUECKE[_jetzt].schlag
		_warte = t - fposmod(a.get_playback_position() + AudioServer.get_time_since_last_mix(), t)

func _process(dt: float) -> void:
	if _netz: return
	if _warte >= 0.0:
		_warte -= dt
		if _warte < 0.0: _jetzt = _ziel; _starte(_jetzt)
	for n in STUECKE:
		for i in 2:
			var a: AudioStreamPlayer = _spieler[n][i]
			if not a.playing: continue
			var vorn: bool = n == _jetzt and i == _vorn[n]
			if vorn:
				a.volume_db = lerpf(a.volume_db, LEISE if _leise else LAUT, 1.0 - exp(-dt * 5.0))
				if a.get_playback_position() >= STUECKE[n].schleife: _starte(n)
			elif n != _jetzt:   # anderes Stück übernimmt: ausblenden
				a.volume_db -= dt * 45.0 / STUECKE[n].aus
				if a.volume_db < -55.0: a.stop()

func _starte(n: String) -> void:
	_vorn[n] = 1 - _vorn[n]; var a: AudioStreamPlayer = _spieler[n][_vorn[n]]; a.volume_db = LEISE if _leise else LAUT; a.play()
