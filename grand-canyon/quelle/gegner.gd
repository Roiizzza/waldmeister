# Selbst gebaute Tiere aus einfachen Formen: umherstreifen, verfolgen, zurückkehren.
extends CharacterBody3D

# Leben, Schaden, Tempo, Sichtweite, Größe, Farbe, Beute, Form
const ARTEN := {
	"skorpion": [30.0, 6.0, 3.2, 14.0, 1.0, "7a3b1e", {"Fleisch": 1}, "skorpion"],
	"kojote": [45.0, 8.0, 5.6, 22.0, 1.0, "b08a5a", {"Fleisch": 1, "Leder": 1}, "vierbeiner"],
	"schlange": [35.0, 12.0, 3.6, 12.0, 1.0, "8c7a3a", {"Fleisch": 1, "Leder": 1}, "schlange"],
	"wolf": [70.0, 12.0, 6.2, 26.0, 1.2, "6e6a66", {"Fleisch": 2, "Leder": 2}, "vierbeiner"],
	"puma": [110.0, 18.0, 7.2, 30.0, 1.35, "c2883f", {"Fleisch": 2, "Leder": 3}, "vierbeiner"],
	"echse": [240.0, 28.0, 5.0, 30.0, 2.2, "4f7a3c", {"Fleisch": 5, "Leder": 4, "Erz": 3}, "vierbeiner"],
	"riesenskorpion": [220.0, 16.0, 3.8, 18.0, 2.8, "3a1a12", {"Erz": 8, "Fleisch": 4, "Kristall": 2}, "skorpion"],
}

var art := "kojote"
var spieler
var heim := Vector3.ZERO
var leben := 30.0
var daten: Array
var _ziel := Vector3.ZERO
var _warte := 0.0
var _biss := 0.0
var _zurueck := false
var _zeit := 0.0
var _rot := 0.0
var koerper: Node3D
var beine: Array = []
var mat: StandardMaterial3D

signal tot(wer)

func _ready() -> void:
	daten = ARTEN[art]
	leben = daten[0]
	var g: float = daten[4]
	mat = StandardMaterial3D.new()
	mat.albedo_color = Color(daten[5])
	preload("res://grafik.gd").randlicht(mat)
	koerper = Node3D.new()
	koerper.scale = Vector3.ONE * g
	add_child(koerper)
	match daten[7]:
		"skorpion": _skorpion()
		"schlange": _schlange()
		_: _vierbeiner()
	var cs := CollisionShape3D.new()
	var kugel := SphereShape3D.new()
	kugel.radius = 0.45 * g
	cs.shape = kugel
	cs.position.y = 0.45 * g
	add_child(cs)
	collision_layer = 2
	collision_mask = 1
	position = heim
	_ziel = heim

# Vorne ist -Z
func _teil(groesse: Vector3, pos: Vector3, dreh := Vector3.ZERO, m: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = groesse
	mi.mesh = b
	mi.material_override = m if m else mat
	mi.position = pos
	mi.rotation = dreh
	mi.visibility_range_end = 250.0
	koerper.add_child(mi)
	return mi

func _vierbeiner() -> void:
	_teil(Vector3(0.45, 0.42, 1.0), Vector3(0, 0.62, 0))
	_teil(Vector3(0.36, 0.34, 0.38), Vector3(0, 0.88, -0.62))
	_teil(Vector3(0.2, 0.16, 0.24), Vector3(0, 0.82, -0.9))
	for x in [-0.12, 0.12]:
		_teil(Vector3(0.08, 0.18, 0.06), Vector3(x, 1.12, -0.58))
	_teil(Vector3(0.12, 0.12, 0.6), Vector3(0, 0.75, 0.72), Vector3(-0.5, 0, 0))
	for x in [-0.17, 0.17]:
		for z in [-0.36, 0.36]:
			beine.append(_teil(Vector3(0.13, 0.46, 0.14), Vector3(x, 0.23, z)))

func _skorpion() -> void:
	_teil(Vector3(0.6, 0.22, 0.75), Vector3(0, 0.3, 0))
	for x in [-0.38, 0.38]:
		_teil(Vector3(0.12, 0.1, 0.45), Vector3(x, 0.28, -0.52))
		_teil(Vector3(0.26, 0.16, 0.26), Vector3(x, 0.28, -0.84))
		for z in [-0.2, 0.05, 0.3]:
			beine.append(_teil(Vector3(0.45, 0.08, 0.08), Vector3(x * 1.3, 0.18, z), Vector3(0, 0, -0.45 * signf(x))))
	for p in [Vector3(0, 0.45, 0.45), Vector3(0, 0.68, 0.6), Vector3(0, 0.92, 0.55), Vector3(0, 1.05, 0.34)]:
		_teil(Vector3(0.18, 0.2, 0.18), p)
	var gift := StandardMaterial3D.new()
	gift.albedo_color = Color("e0a020")
	_teil(Vector3(0.1, 0.1, 0.2), Vector3(0, 1.02, 0.15), Vector3(0.5, 0, 0), gift)

func _schlange() -> void:
	for i in 9:
		var s := 0.22 - i * 0.015
		beine.append(_teil(Vector3(s, s, 0.24), Vector3(0, 0.14, -0.6 + i * 0.22)))
	_teil(Vector3(0.28, 0.16, 0.3), Vector3(0, 0.3, -0.8))

func treffer(schaden: float) -> void:
	leben -= schaden
	_rot = 0.15
	mat.emission_enabled = true
	mat.emission = Color.RED
	_zurueck = false
	if leben <= 0.0:
		tot.emit(self)
		queue_free()

func _physics_process(dt: float) -> void:
	if spieler == null or not spieler.aktiv:
		return
	var d: float = global_position.distance_to(spieler.global_position)
	if d > 220.0:
		return
	_zeit += dt
	_biss -= dt
	_rot -= dt
	if _rot <= 0.0:
		mat.emission_enabled = false
	var g: float = daten[4]
	var tempo := 0.0
	var ziel := _ziel
	if _zurueck and global_position.distance_to(heim) < 4.0:
		_zurueck = false
	if global_position.distance_to(heim) > 60.0:
		_zurueck = true
	var jagt: bool = d < daten[3] and not _zurueck and not spieler.unsichtbar
	if jagt:
		ziel = spieler.global_position
		tempo = daten[2]
		if d < 0.8 + 0.7 * g:
			tempo = 0.0
			if _biss <= 0.0:
				_biss = 1.3
				spieler.verletze(daten[1])
	else:
		if _zurueck:
			ziel = heim
			tempo = daten[2] * 0.7
		else:
			_warte -= dt
			if _warte <= 0.0:
				_warte = randf_range(3.0, 7.0)
				_ziel = heim + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))
			tempo = daten[2] * 0.3 if Vector2(ziel.x - position.x, ziel.z - position.z).length() > 1.0 else 0.0
	var r := Vector3(ziel.x - global_position.x, 0, ziel.z - global_position.z).normalized()
	velocity.x = r.x * tempo
	velocity.z = r.z * tempo
	velocity.y = 0.0 if is_on_floor() else velocity.y - 20.0 * dt
	if is_on_wall() and tempo > 0.0:
		velocity.y = 4.0
	move_and_slide()
	if r.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-r.x, -r.z), 8.0 * dt)
	for i in beine.size():
		var welle := sin(_zeit * (4.0 + tempo * 2.0) + i * (0.8 if daten[7] == "schlange" else PI))
		if daten[7] == "schlange":
			beine[i].position.x = welle * 0.12
		elif tempo > 0.0:
			beine[i].position.y = (0.23 if daten[7] == "vierbeiner" else 0.18) + maxf(welle, 0.0) * 0.08
