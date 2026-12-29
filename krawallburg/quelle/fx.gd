# Partikel und selbst erzeugte Töne.
class_name Fx
extends Node3D

var sounds := {}
var players: Array = []
var muted := false

func _init() -> void:
	sounds["jump"] = _tone([[300.0, 640.0, 0.14]], 0.0, 0.25)
	sounds["land"] = _tone([[130.0, 60.0, 0.09]], 0.4, 0.25)
	sounds["hit"] = _tone([[220.0, 50.0, 0.25]], 0.5, 0.5)
	sounds["thud"] = _tone([[110.0, 70.0, 0.14]], 0.3, 0.4)
	sounds["break"] = _tone([[600.0, 100.0, 0.22]], 0.95, 0.4)
	sounds["splash"] = _tone([[500.0, 150.0, 0.5]], 0.97, 0.35)
	sounds["beep"] = _tone([[520.0, 520.0, 0.16]], 0.0, 0.3)
	sounds["go"] = _tone([[1040.0, 1040.0, 0.4]], 0.0, 0.3)
	sounds["win"] = _tone([[523.0, 523.0, 0.12], [659.0, 659.0, 0.12], [784.0, 784.0, 0.12], [1047.0, 1047.0, 0.4]], 0.0, 0.3)
	sounds["lose"] = _tone([[392.0, 370.0, 0.22], [311.0, 294.0, 0.22], [233.0, 150.0, 0.5]], 0.0, 0.3)

func _ready() -> void:
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)

func _tone(parts: Array, noise: float, vol: float) -> AudioStreamWAV:
	var rate := 22050
	var data := PackedByteArray()
	var rng := RandomNumberGenerator.new()
	var last := 0.0
	for part in parts:
		var n := int(part[2] * rate)
		var ph := 0.0
		for i in n:
			var k := float(i) / n
			ph += TAU * lerpf(part[0], part[1], k) / rate
			last = lerpf(last, rng.randf_range(-1, 1), 0.45)
			var v := (sin(ph) * (1.0 - noise) + last * noise * 1.5) * vol * minf(1.0, i / 120.0) * (1.0 - k)
			var s := int(clampf(v, -1, 1) * 32000)
			data.append(s & 0xff)
			data.append((s >> 8) & 0xff)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

func play(name_: String) -> void:
	if muted or not is_inside_tree():
		return
	for p in players:
		if not p.playing:
			p.stream = sounds[name_]
			p.play()
			return

func burst(pos: Vector3, color: Color, amount: int, speed: float, size: float, life := 0.8, glow := 0.0) -> void:
	var p := CPUParticles3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(size, size, size * 0.4)
	p.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = true
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	p.material_override = mat
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.2
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)

func confetti(pos: Vector3) -> void:
	for c in [Color(1, 0.3, 0.35), Color(1, 0.8, 0.2), Color(0.2, 0.8, 0.9), Color(0.5, 0.9, 0.35)]:
		burst(pos, c, 26, 11.0, 0.18, 2.0, 0.4)
