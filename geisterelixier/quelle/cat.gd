class_name Familiar
extends Node3D
## Werkstattkater mit echtem Skelett: Rumpf, Kopf, Ohren und vier Schwanzknochen.
var sk := Skeleton3D.new(); var look := Vector3(0, 0, 4); var joy := 0.0; var t := 0.0; var yaw := 0.0; var pit := 0.0
func _ready() -> void:
	add_child(sk)
	var B := [["rumpf", -1, Vector3.ZERO], ["kopf", 0, Vector3(0, 0.78, 0.12)], ["ohrL", 1, Vector3(-0.17, 0.26, 0)], ["ohrR", 1, Vector3(0.17, 0.26, 0)], ["s1", 0, Vector3(0.24, 0.1, -0.05)], ["s2", 4, Vector3(0.24, 0.02, 0.1)], ["s3", 5, Vector3(0.1, 0.12, 0.2)], ["s4", 6, Vector3(-0.02, 0.22, 0.08)]]
	var glob := []
	for i in B.size():
		sk.add_bone(B[i][0]); sk.set_bone_parent(i, B[i][1]); sk.set_bone_rest(i, Transform3D(Basis(), B[i][2])); glob.append(B[i][2] + (glob[B[i][1]] if B[i][1] >= 0 else Vector3.ZERO))
	sk.reset_bone_poses()
	var g := Geo.new(); var f := Color(0.2, 0.17, 0.3); var l := Color(0.86, 0.78, 0.86)
	g.bone = 0; g.ball(Vector3(0, 0.36, 0), Vector3(0.32, 0.42, 0.3), f, 16); g.ball(Vector3(0, 0.42, 0.16), Vector3(0.17, 0.24, 0.17), l, 12)
	for s in [-1, 1]: g.ball(Vector3(s * 0.12, 0.16, 0.24), Vector3(0.075, 0.2, 0.09), f, 10); g.ball(Vector3(s * 0.12, 0.03, 0.31), Vector3(0.08, 0.05, 0.09), l, 8)
	g.lathe(Vector3(0, 0.66, 0.05), [[0.2, -0.03, Color(0.85, 0.6, 0.2)], [0.24, 0.0, Color(1, 0.75, 0.3)], [0.2, 0.03, Color(0.85, 0.6, 0.2)]], 14)
	g.bone = 1; var k: Vector3 = glob[1]
	g.ball(k + Vector3(0, 0.08, 0.02), Vector3(0.3, 0.25, 0.26), f, 16); g.ball(k + Vector3(0, 0.0, 0.2), Vector3(0.13, 0.09, 0.1), l, 10); g.ball(k + Vector3(0, 0.045, 0.3), Vector3(0.03, 0.022, 0.02), Color(1, 0.55, 0.6), 6)
	for s in [-1, 1]:
		g.ball(k + Vector3(s * 0.12, 0.11, 0.225), Vector3(0.075, 0.085, 0.045), Color(1, 0.86, 0.3), 10); g.ball(k + Vector3(s * 0.12, 0.11, 0.258), Vector3(0.028, 0.066, 0.02), Color(0.03, 0.02, 0.05), 8); g.ball(k + Vector3(s * 0.12 + 0.025, 0.145, 0.275), Vector3(0.015, 0.018, 0.01), Color.WHITE, 6)
	for s in [0, 1]:
		g.bone = 2 + s; var e: Vector3 = glob[2 + s]; g.lathe(e, [[0.12, -0.06, f], [0.07, 0.08, f], [0.0, 0.2, f]], 8); g.ball(e + Vector3(0, 0.03, 0.06), Vector3(0.05, 0.08, 0.03), Color(0.9, 0.5, 0.6), 6)
	# Schwanz mit weichen Gewichten
	var pts := [glob[4] - Vector3(0.14, 0, 0), glob[4], glob[5], glob[6], glob[7], glob[7] + Vector3(-0.1, 0.14, 0.0)]
	g.bone = -1; var a := g.v.size(); g.tube(Geo.catmull(pts, 5), 0.075, f, 8); g.ball(pts[5], Vector3(0.085, 0.09, 0.085), l, 8)
	for i in range(a, g.v.size()):
		var b0 := 4; var d0 := 9.0; var b1 := 4; var d1 := 9.0
		for b in range(4, 8):
			var d := g.v[i].distance_to(glob[b])
			if d < d0: b1 = b0; d1 = d0; b0 = b; d0 = d
			elif d < d1: b1 = b; d1 = d
		var w := d1 / (d0 + d1); g.bones.append_array([b0, b1, 0, 0]); g.weights.append_array([w, 1.0 - w, 0.0, 0.0])
	var m := MeshInstance3D.new(); m.mesh = g.mesh(); var mt := StandardMaterial3D.new(); mt.vertex_color_use_as_albedo = true; mt.vertex_color_is_srgb = true; mt.roughness = 0.75; mt.rim_enabled = true; mt.rim = 0.9; mt.rim_tint = 0.4; mt.emission_enabled = true; mt.emission = Color(0.1, 0.08, 0.16)
	m.material_override = mt; sk.add_child(m); m.skin = sk.create_skin_from_rest_transforms(); m.skeleton = NodePath("..")
func _process(d: float) -> void:
	t += d; joy = maxf(0, joy - d)
	var to := to_local(look) - Vector3(0, 0.8, 0); yaw = lerp_angle(yaw, clampf(atan2(to.x, to.z), -1.0, 1.0), d * 4); pit = lerpf(pit, clampf(-to.y / maxf(1, to.length()) * 0.8, -0.3, 0.45), d * 4)
	var br := sin(t * 2.0) * 0.015; var hop := absf(sin(t * 9)) * 0.28 * minf(joy, 1.0)
	sk.set_bone_pose_position(0, Vector3(0, hop, 0)); sk.set_bone_pose_scale(0, Vector3(1 - br - hop * 0.2, 1 + br + hop * 0.35, 1 - br))
	sk.set_bone_pose_rotation(1, Quaternion.from_euler(Vector3(pit, yaw, sin(t * 0.7) * 0.06)))
	var tw := pow(maxf(0, sin(t * 1.3)), 24.0); sk.set_bone_pose_rotation(2, Quaternion.from_euler(Vector3(0, 0, tw * sin(t * 40) * 0.25))); sk.set_bone_pose_rotation(3, Quaternion.from_euler(Vector3(0, 0, -0.08)))
	for i in 4: sk.set_bone_pose_rotation(4 + i, Quaternion.from_euler(Vector3(sin(t * 1.7 - i * 0.7) * 0.16, sin(t * 1.4 - i * 0.8) * 0.22, sin(t * 1.9 - i * 0.6) * 0.14)))
