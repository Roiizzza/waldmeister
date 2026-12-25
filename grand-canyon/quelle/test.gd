# Rauchtest: godot --headless -s test.gd
extends SceneTree
var m
var t := 0
var start: Vector3

func _initialize() -> void:
	m = load("res://main.tscn").instantiate()
	root.add_child(m)

func _key(k: Key, an: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = an
	Input.parse_input_event(e)

func _process(_d) -> bool:
	t += 1
	if t == 5:
		m._neu()
	if t == 60:
		start = m.spieler.position
		print("boden ", m.spieler.is_on_floor(), " ", start)
		_key(KEY_W, true)
	if t == 400:
		_key(KEY_W, false)
		print("gelaufen ", start.distance_to(m.spieler.position))
		m._teleport(1300.0)
	if t == 520:
		print("zone3 y=", m.spieler.position.y, " boden=", m.welt.hoehe(m.spieler.position.x, m.spieler.position.z), " leben=", m.spieler.leben)
		m._speichern()
		m._laden()
		return true
	return false
