class_name Ton
extends Node

var an := true
var spieler := {}

func _ready() -> void:
	for n in ["duesen", "motor", "musik", "platsch", "sturz", "tor", "trick", "piep", "los"]:
		var p := AudioStreamPlayer.new()
		var s: AudioStreamWAV = load("res://assets/%s.wav" % n)
		if n in ["duesen", "motor", "musik"]:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = int(s.get_length() * s.mix_rate)
		p.stream = s
		add_child(p)
		spieler[n] = p

func spiele(n: String, db := 0.0) -> void:
	if an:
		spieler[n].volume_db = db
		spieler[n].play()

func schleifen(gas: float, naehe: float, laeuft: bool) -> void:
	for n in ["duesen", "motor", "musik"]:
		var p: AudioStreamPlayer = spieler[n]
		if not an:
			p.stop()
		elif not p.playing:
			p.play()
	spieler.musik.volume_db = -11.0
	spieler.duesen.volume_db = linear_to_db(0.03 + gas * gas * 0.55 * (1.0 if laeuft else 0.25))
	spieler.duesen.pitch_scale = 0.75 + gas * 0.6
	spieler.motor.volume_db = linear_to_db(0.02 + naehe * gas * (0.55 if laeuft else 0.15))
	spieler.motor.pitch_scale = 0.7 + gas * 0.9
