# Oberfläche und Touch-Steuerung.
class_name Hud
extends CanvasLayer

signal action(name: String)

var root: Control
var pad: Control
var panel: PanelContainer
var box: VBoxContainer
var top: Label
var big: Label
var quality_btn: Button
var sound_btn: Button
var post: ColorRect
var post_mat: ShaderMaterial
var stick_id := -1
var stick_from := Vector2.ZERO
var stick := Vector2.ZERO
var jump_pressed := false
var jump_held := false
var dive_pressed := false
var jump_id := -1
var look_id := -1
var look := Vector2.ZERO      # seit dem letzten Bild gewischt
var dots: Array = []          # [Fortschritt 0..1, Farbe, ist Spieler]
var berries := 0
var playing := false
var touch_ui := false

func _ready() -> void:
	var post_layer := CanvasLayer.new()
	post_layer.layer = 0
	add_child(post_layer)
	post = ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_mat = Art.shader(Art.POST)
	post.material = post_mat
	post_layer.add_child(post)
	layer = 1
	touch_ui = DisplayServer.is_touchscreen_available()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	pad = Control.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(_draw_pad)
	root.add_child(pad)
	top = _label(30)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 82
	root.add_child(top)
	big = _label(96)
	big.set_anchors_preset(Control.PRESET_FULL_RECT)
	big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	root.add_child(big)
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.offset_right = -16
	bar.offset_top = 16
	root.add_child(bar)
	quality_btn = button("Grafik: Hoch", func(): action.emit("quality"), 20)
	bar.add_child(quality_btn)
	sound_btn = button("Ton: An", func(): action.emit("sound"), 20)
	bar.add_child(sound_btn)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.07, 0.17, 0.86)
	sb.set_corner_radius_all(28)
	sb.set_border_width_all(4)
	sb.border_color = Color(1.0, 0.72, 0.25)
	sb.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	panel.hide()

func _label(size: int) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.05, 0.16))
	l.add_theme_constant_override("outline_size", maxi(8, size / 5))
	return l

func button(text: String, cb: Callable, size := 34, color := Color(0.85, 0.28, 0.22)) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color.darkened(0.2) if st == "pressed" else (color.lightened(0.1) if st == "hover" else color)
		sb.set_corner_radius_all(18)
		sb.set_content_margin_all(14)
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(cb)
	return b

func clear_panel() -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()

func title(text: String, size := 52, color := Color(1.0, 0.8, 0.3)) -> void:
	var l := _label(size)
	l.text = text
	l.add_theme_color_override("font_color", color)
	box.add_child(l)

func row() -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 12)
	box.add_child(h)
	return h

func _buttons() -> Array:
	var s := root.size
	return [Vector2(s.x - 105, s.y - 140), Vector2(s.x - 250, s.y - 92)]

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		touch_ui = true
		if e.pressed and playing:
			var b := _buttons()
			if e.position.distance_to(b[0]) < 95:
				jump_pressed = true
				jump_held = true
				jump_id = e.index
			elif e.position.distance_to(b[1]) < 68:
				dive_pressed = true
			elif e.position.y > 220:
				if e.position.x < root.size.x * 0.5:
					stick_id = e.index
					stick_from = e.position
					stick = Vector2.ZERO
				else:
					look_id = e.index
		elif not e.pressed:
			if e.index == stick_id:
				stick_id = -1
				stick = Vector2.ZERO
			if e.index == jump_id:
				jump_id = -1
				jump_held = false
			if e.index == look_id:
				look_id = -1
	elif e is InputEventScreenDrag:
		if e.index == stick_id:
			stick = ((e.position - stick_from) / 80.0).limit_length(1.0)
		elif e.index == look_id or e.index == jump_id:
			look += e.relative
	elif e is InputEventMouseMotion and not touch_ui and e.button_mask != 0:
		look += e.relative
	elif e is InputEventKey and not e.echo:
		if e.physical_keycode == KEY_SPACE:
			jump_held = e.pressed
			if e.pressed:
				jump_pressed = true
		elif e.pressed and e.physical_keycode in [KEY_SHIFT, KEY_E]:
			dive_pressed = true

func move_input() -> Vector2:
	var v := stick
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1
	return v.limit_length(1.0)

func take_look() -> Vector2:
	var l := look
	look = Vector2.ZERO
	return l

func reset_touch() -> void:
	stick_id = -1
	look_id = -1
	jump_id = -1
	stick = Vector2.ZERO
	look = Vector2.ZERO
	jump_pressed = false
	jump_held = false
	dive_pressed = false

func _draw_pad() -> void:
	if not playing:
		return
	var s := root.size
	var font := ThemeDB.fallback_font
	# Streckenanzeige
	var w := minf(s.x - 60.0, 620.0)
	var x0 := (s.x - w) * 0.5
	pad.draw_line(Vector2(x0, 198), Vector2(x0 + w, 198), Color(0.1, 0.05, 0.18, 0.6), 12)
	for d in dots:
		var p := Vector2(x0 + w * d[0], 198)
		if d[2]:
			pad.draw_circle(p, 13, Color.WHITE)
		pad.draw_circle(p, 10 if d[2] else 6, d[1])
	pad.draw_rect(Rect2(x0 + w - 3, 184, 6, 28), Color.WHITE)
	pad.draw_circle(Vector2(36, 36), 13, Color(1.0, 0.8, 0.15))
	pad.draw_string_outline(font, Vector2(56, 46), str(berries), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 8, Color(0.12, 0.05, 0.16))
	pad.draw_string(font, Vector2(56, 46), str(berries), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color.WHITE)
	if not touch_ui:
		return
	var c := stick_from if stick_id >= 0 else Vector2(130, s.y - 135)
	pad.draw_circle(c, 82, Color(1, 1, 1, 0.14))
	pad.draw_arc(c, 82, 0, TAU, 40, Color(1, 1, 1, 0.5), 4)
	pad.draw_circle(c + stick * 82, 38, Color(1, 0.82, 0.35, 0.85))
	var b := _buttons()
	for d in [[b[0], 80.0, "SPRUNG", Color(0.9, 0.3, 0.4, 0.75)], [b[1], 56.0, "HECHT", Color(0.15, 0.55, 0.75, 0.75)]]:
		pad.draw_circle(d[0], d[1], d[3])
		pad.draw_string(font, d[0] + Vector2(-d[1], 8), d[2], HORIZONTAL_ALIGNMENT_CENTER, d[1] * 2, 24)

func _process(_dt: float) -> void:
	pad.queue_redraw()
