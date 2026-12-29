extends Node
# render_loop_enabled=false spart CPU beim Warten; braucht --fixed-fps und nur CPU-Partikel.
func _ready():
	var m = load("res://main.tscn").instantiate(); add_child(m); m.auto_q = false
	RenderingServer.render_loop_enabled = false
	for i in 90: await get_tree().process_frame
	for i in int(OS.get_environment("TAPS")):
		if m.over: break
		var f = m.bots.filter(func(b): return b.st == "board" and b.ice <= m.gone and Logic.scan(m.grid, b.p, b.d).hit < 0); if f.size(): m.tap(f[0])
		for k in 24: await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in 5: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT")); print("draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)); get_tree().quit()
