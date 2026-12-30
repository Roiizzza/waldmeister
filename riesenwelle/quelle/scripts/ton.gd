class_name Ton
extends Node

var an := true
var spieler := {}
const SCHLEIFEN := ["wind", "kante", "grind", "grollen", "musik"]

func _ready() -> void:
	for n in ["wind", "kante", "grind", "grollen", "musik", "sprung", "landung", "sturz", "trick", "tor", "piep"]:
		var p := AudioStreamPlayer.new()
		var s: AudioStreamWAV = load("res://assets/%s.wav" % n)
		if n in SCHLEIFEN:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = int(s.get_length() * s.mix_rate)
		p.stream = s
		add_child(p)
		spieler[n] = p

func spiele(n: String, db := 0.0) -> void:
	if an:
		spieler[n].volume_db = db
		spieler[n].play()

## laut = {name: [Lautstärke 0..1, Tonhöhe]}
func schleifen(laut: Dictionary) -> void:
	for n in SCHLEIFEN:
		var p: AudioStreamPlayer = spieler[n]
		if an and laut.has(n) and laut[n][0] > 0.01:
			if not p.playing:
				p.play()
			p.volume_db = linear_to_db(laut[n][0])
			p.pitch_scale = laut[n][1]
		else:
			p.stop()
