extends Node
## Misst Zeichenaufrufe, Skriptzeit und Bildzeit je Grafikeinstellung.
var m
func zeit(n: String) -> void:
	for i in 6: await get_tree().process_frame
	var t := Time.get_ticks_usec()
	for i in 16: await get_tree().process_frame
	print("%-24s %6.1f ms" % [n, (Time.get_ticks_usec() - t) / 16000.0])
func _ready():
	m = load("res://main.tscn").instantiate(); add_child(m); m.auto_q = false; m.start(14)
	for i in 90: await get_tree().process_frame
	print("Zeichenaufrufe ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " Dreiecke ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	m.quality(true); await zeit("Hoch")
	m.sun.shadow_enabled = false; await zeit("ohne Schatten")
	m.env.glow_enabled = false; await zeit("+ ohne Leuchten")
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED; await zeit("+ ohne MSAA")
	for l in m.get_children(): if l is OmniLight3D: l.visible = false
	await zeit("+ ohne Punktlichter")
	m.env.fog_enabled = false; await zeit("+ ohne Nebel")
	m.env.adjustment_enabled = false; await zeit("+ ohne Farbkorrektur")
	get_tree().quit()
