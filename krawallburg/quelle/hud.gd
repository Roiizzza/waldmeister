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
var dive_pressed := false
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
	top.offset_top = 96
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
	quality_btn = button("Grafik: Hoch", func(): action.emit("quality"), 24)
	bar.add_child(quality_btn)
	sound_btn = button("Ton: An", func(): action.emit("sound"), 24)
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
	return [Vector2(s.x - 105, s.y - 135), Vector2(s.x - 245, s.y - 90)]

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		touch_ui = true
		if e.pressed and playing:
			var b := _buttons()
			if e.position.distance_to(b[0]) < 90:
				jump_pressed = true
			elif e.position.distance_to(b[1]) < 66:
				dive_pressed = true
			elif e.position.x < root.size.x * 0.65 and e.position.y > 180:
				stick_id = e.index
				stick_from = e.position
				stick = Vector2.ZERO
		elif not e.pressed and e.index == stick_id:
			stick_id = -1
			stick = Vector2.ZERO
	elif e is InputEventScreenDrag and e.index == stick_id:
		stick = ((e.position - stick_from) / 80.0).limit_length(1.0)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_SPACE:
			jump_pressed = true
		elif e.physical_keycode in [KEY_SHIFT, KEY_E]:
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

func reset_touch() -> void:
	stick_id = -1
	stick = Vector2.ZERO
	jump_pressed = false
	dive_pressed = false

func _draw_pad() -> void:
	if not playing or not touch_ui:
		return
	var s := root.size
	var c := stick_from if stick_id >= 0 else Vector2(130, s.y - 130)
	pad.draw_circle(c, 80, Color(1, 1, 1, 0.14))
	pad.draw_arc(c, 80, 0, TAU, 40, Color(1, 1, 1, 0.5), 4)
	pad.draw_circle(c + stick * 80, 36, Color(1, 0.82, 0.35, 0.85))
	var b := _buttons()
	var font := ThemeDB.fallback_font
	for d in [[b[0], 76.0, "SPRUNG", Color(0.9, 0.3, 0.25, 0.75)], [b[1], 54.0, "HECHT", Color(0.15, 0.55, 0.7, 0.75)]]:
		pad.draw_circle(d[0], d[1], d[3])
		pad.draw_string(font, d[0] + Vector2(-d[1], 8), d[2], HORIZONTAL_ALIGNMENT_CENTER, d[1] * 2, 24)

func _process(_dt: float) -> void:
	pad.queue_redraw()
