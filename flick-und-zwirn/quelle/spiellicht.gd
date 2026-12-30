class_name Spiellicht
extends RefCounted
static func setze(eltern: Node, tief: Color, dunkel: bool, yaw := 0.0) -> Array:
	var we := WorldEnvironment.new()
	var u := Environment.new()
	u.background_mode = Environment.BG_COLOR
	u.background_color = tief
	u.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	u.ambient_light_color = Color("dfe3ff")
	u.ambient_light_energy = 0.28 if dunkel else 0.3
	we.environment = u
	eltern.add_child(we)
	var l := DirectionalLight3D.new()
	l.rotation_degrees = Vector3(-58, 34 + yaw, 0)
	l.shadow_enabled = true
	l.light_color = Color("fff1dc")
	l.light_energy = 0.26 if dunkel else 0.42
	l.shadow_opacity = 0.65
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	l.directional_shadow_max_distance = 70
	eltern.add_child(l)
	return [u, l]
