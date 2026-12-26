extends CharacterBody3D

var welt
var aktiv := false
var maus := 0.0025
var leben := 100.0
var ausdauer := 100.0
var durst := 100.0
var unverwundbar := false
var fliegen := false
var unsichtbar := false
var schutz := 1.0
var waffe: Node3D
var _schwung := 0.0
var tempo := 1.0
var klettert := false
var _fallstart := 0.0
var _in_luft := false
var t_ein := Vector2.ZERO
var touch
var drehpunkt: Node3D
var arm: SpringArm3D
var kamera: Camera3D
var figur: Node3D

signal gestorben

func _ready() -> void:
	var cs := CollisionShape3D.new()
	var kapsel := CapsuleShape3D.new()
	kapsel.radius = 0.4
	kapsel.height = 1.8
	cs.shape = kapsel
	cs.position.y = 0.9
	add_child(cs)
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.6
	figur = Node3D.new()
	add_child(figur)
	_teil(Vector3(0.6, 0.8, 0.35), Vector3(0, 1.0, 0), Color("3f6b4a"))
	_teil(Vector3(0.38, 0.38, 0.38), Vector3(0, 1.62, 0), Color("e0b08a"))
	_teil(Vector3(0.2, 0.6, 0.25), Vector3(-0.17, 0.3, 0), Color("4a3b2a"))
	_teil(Vector3(0.2, 0.6, 0.25), Vector3(0.17, 0.3, 0), Color("4a3b2a"))
	_teil(Vector3(0.45, 0.55, 0.25), Vector3(0, 1.05, 0.3), Color("8a5a2b"))
	waffe = Node3D.new()
	waffe.position = Vector3(0.42, 1.05, 0)
	figur.add_child(waffe)
	var stiel := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.08, 0.08, 0.9)
	stiel.mesh = sm
	stiel.position.z = -0.35
	waffe.add_child(stiel)
	drehpunkt = Node3D.new()
	drehpunkt.position.y = 1.6
	add_child(drehpunkt)
	arm = SpringArm3D.new()
	arm.spring_length = 6.0
	arm.margin = 0.3
	arm.rotation.x = -0.3
	arm.add_excluded_object(get_rid())
	drehpunkt.add_child(arm)
	kamera = Camera3D.new()
	kamera.far = 6000.0
	arm.add_child(kamera)

func _teil(groesse: Vector3, pos: Vector3, farbe: Color) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = groesse
	mi.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = farbe
	preload("res://grafik.gd").randlicht(m)
	mi.material_override = m
	mi.position = pos
	figur.add_child(mi)

func _unhandled_input(e: InputEvent) -> void:
	if aktiv and e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		schaue(e.relative)

func schaue(d: Vector2) -> void:
	drehpunkt.rotate_y(-d.x * maus)
	arm.rotation.x = clampf(arm.rotation.x - d.y * maus, -1.3, 0.8)

func schwung() -> void:
	_schwung = 0.25

func verletze(s: float) -> void:
	if not unverwundbar:
		leben -= s * schutz
		if leben <= 0.0:
			gestorben.emit()

func setze(pos: Vector3) -> void:
	position = pos
	velocity = Vector3.ZERO
	_in_luft = false

func _taste(k: Key) -> bool:
	return aktiv and Input.is_physical_key_pressed(k)

func _knopf(n: String) -> bool:
	return aktiv and touch != null and touch.gedrueckt(n)

func _physics_process(dt: float) -> void:
	if not aktiv:
		return
	var ein := Vector2(float(_taste(KEY_D)) - float(_taste(KEY_A)), float(_taste(KEY_S)) - float(_taste(KEY_W)))
	if t_ein.length() > 0.15:
		ein = t_ein
	var richtung := (Basis(Vector3.UP, drehpunkt.rotation.y) * Vector3(ein.x, 0, ein.y)).normalized()
	var sprint := (_taste(KEY_SHIFT) or _knopf("sprint")) and ein != Vector2.ZERO and (ausdauer > 1.0 or unverwundbar)
	var v := (10.0 if sprint else 5.0) * tempo
	klettert = false
	if fliegen:
		var hoch := float(_taste(KEY_SPACE) or _knopf("sprung")) - float(_taste(KEY_CTRL) or _knopf("runter"))
		velocity = richtung * v * 6.0 + Vector3.UP * hoch * 40.0
		_in_luft = false
	else:
		velocity.x = richtung.x * v
		velocity.z = richtung.z * v
		if (_taste(KEY_E) or _knopf("klettern")) and is_on_wall() and (ausdauer > 0.0 or unverwundbar):
			klettert = true
			velocity.y = 4.0 * tempo
			# leicht in die Wand drücken, damit der Kontakt bleibt
			var n := get_wall_normal()
			velocity.x = -n.x * 3.0
			velocity.z = -n.z * 3.0
		elif is_on_floor():
			velocity.y = 7.0 if _taste(KEY_SPACE) or _knopf("sprung") else 0.0
		else:
			velocity.y -= 20.0 * dt
	move_and_slide()
	if richtung.length() > 0.1:
		figur.rotation.y = lerp_angle(figur.rotation.y, atan2(-richtung.x, -richtung.z), 12.0 * dt)
	_schwung -= dt
	waffe.rotation.x = -sin(clampf(_schwung / 0.25, 0.0, 1.0) * PI) * 1.4
	_fallschaden()
	_werte(dt, sprint)
	# Sicherheitsnetz: nie unter das Gelände fallen
	var boden: float = welt.hoehe(position.x, position.z)
	if position.y < boden - 5.0 and position.y > -100.0:
		setze(Vector3(position.x, boden + 1.0, position.z))
	position.x = clampf(position.x, -welt.HALB + 2.0, welt.HALB - 2.0)
	position.z = clampf(position.z, -welt.HALB + 2.0, welt.HALB - 2.0)

func _fallschaden() -> void:
	if is_on_floor() or klettert or fliegen:
		if _in_luft and is_on_floor():
			var tiefe := _fallstart - position.y
			if tiefe > 5.0 and not unverwundbar:
				leben -= (tiefe - 5.0) * 6.0
		_in_luft = false
	elif not _in_luft:
		_in_luft = true
		_fallstart = position.y
	else:
		_fallstart = max(_fallstart, position.y)

func _werte(dt: float, sprint: bool) -> void:
	if unverwundbar:
		leben = 100.0
		ausdauer = 100.0
		durst = 100.0
		return
	if klettert:
		ausdauer -= 14.0 * dt
	elif sprint:
		ausdauer -= 12.0 * dt
	elif is_on_floor():
		ausdauer += 18.0 * dt
	durst -= (0.35 if sprint else 0.18) * dt
	if Vector2(position.x - welt.lager.x - 12.0, position.z - welt.lager.z - 4.0).length() < 5.0:
		durst += 40.0 * dt
	if durst <= 0.0:
		leben -= 2.0 * dt
	ausdauer = clampf(ausdauer, 0.0, 100.0)
	durst = clampf(durst, 0.0, 100.0)
	if leben <= 0.0:
		gestorben.emit()
