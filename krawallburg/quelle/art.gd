# Alle Texturen, Materialien und Shader werden hier prozedural erzeugt (keine externen Assets).
class_name Art
extends RefCounted

static var _cache := {}

static func _noise(seed_: int, freq: float, size := 256) -> Image:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = freq
	n.fractal_octaves = 4
	return n.get_seamless_image(size, size)

static func _tex(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _tint(height: Image, dark: Color, light: Color) -> ImageTexture:
	var s := height.get_width()
	var out := Image.create(s, s, false, Image.FORMAT_RGB8)
	for y in s:
		for x in s:
			out.set_pixel(x, y, dark.lerp(light, height.get_pixel(x, y).r))
	return _tex(out)

static func _normal(height: Image, strength: float) -> ImageTexture:
	var h := height.duplicate() as Image
	h.convert(Image.FORMAT_RF)
	h.bump_map_to_normal_map(strength)
	h.convert(Image.FORMAT_RGB8)
	return _tex(h)

# PBR-Material mit Albedo-, Normal- und Roughness-Map, triplanar in Weltkoordinaten.
static func pbr(key: String, dark: Color, light: Color, freq: float, rough: float, bump: float, scale := 0.25) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var h := _noise(key.hash() % 9999, freq)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tint(h, dark, light)
	m.normal_enabled = true
	m.normal_texture = _normal(h, bump)
	var r := _noise(key.hash() % 777, freq * 2.0)
	m.roughness_texture = _tint(r, Color(rough * 0.75, rough * 0.75, rough * 0.75), Color(rough, rough, rough))
	m.roughness = 1.0
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	_cache[key] = m
	return m

static func stone() -> StandardMaterial3D:
	return pbr("stone", Color(0.45, 0.4, 0.38), Color(0.78, 0.71, 0.62), 0.03, 0.9, 6.0)

static func moss() -> StandardMaterial3D:
	return pbr("moss", Color(0.36, 0.42, 0.24), Color(0.66, 0.65, 0.4), 0.04, 0.85, 7.0, 0.4)

static func wood() -> StandardMaterial3D:
	return pbr("wood", Color(0.32, 0.18, 0.09), Color(0.64, 0.42, 0.22), 0.012, 0.7, 3.0, 0.35)

static func sand() -> StandardMaterial3D:
	return pbr("sand", Color(0.56, 0.4, 0.24), Color(0.8, 0.63, 0.4), 0.05, 0.95, 3.0, 0.2)

static func roof() -> StandardMaterial3D:
	return pbr("roof", Color(0.45, 0.1, 0.12), Color(0.78, 0.25, 0.2), 0.03, 0.55, 4.0, 0.5)

static func flat(c: Color, rough := 0.6, emission := 0.0) -> StandardMaterial3D:
	var key := "flat%s%f%f" % [c.to_html(), rough, emission]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		if emission > 0.0:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = emission
		_cache[key] = m
	return _cache[key]

static func shader(code: String) -> ShaderMaterial:
	if not _cache.has(code):
		var s := Shader.new()
		s.code = code
		_cache[code] = s
	var m := ShaderMaterial.new()
	m.shader = _cache[code]
	return m

# Figuren: Vertexfarben (facettiert), Fresnel-Randlicht und vorgetäuschtes Gegenlicht.
const CHARACTER := """
shader_type spatial;
render_mode cull_disabled;
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 0.6;
	float f = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	EMISSION = vec3(1.0, 0.6, 0.35) * f * 0.45 + c * 0.14;
}
"""

const IRIDESCENT := """
shader_type spatial;
void fragment() {
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 rainbow = 0.5 + 0.5 * cos(6.2831 * (f * 1.6 + TIME * 0.2 + vec3(0.0, 0.33, 0.67)));
	ALBEDO = mix(vec3(1.0, 0.72, 0.2), rainbow, smoothstep(0.1, 0.8, f));
	METALLIC = 0.8;
	ROUGHNESS = 0.2;
	EMISSION = ALBEDO * 0.45;
}
"""

const WATER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D reflection_tex : source_color, filter_linear;
uniform float use_reflection = 0.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 a = texture(noise_tex, wpos.xz * 0.06 + vec2(TIME * 0.025, TIME * 0.01)).rg;
	vec2 b = texture(noise_tex, wpos.xz * 0.11 - vec2(TIME * 0.02, TIME * 0.03)).rg;
	vec2 d = (a + b - 1.0);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 base = mix(vec3(0.0, 0.22, 0.36), vec3(0.02, 0.46, 0.55), a.r);
	vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + d * 0.05;
	vec3 refl = mix(vec3(0.55, 0.35, 0.28), texture(reflection_tex, uv).rgb, use_reflection);
	ALBEDO = base * (1.0 - f * 0.6);
	EMISSION = refl * (0.04 + f * 0.32) + base * 0.25 + vec3(1.0, 0.75, 0.4) * smoothstep(0.34, 0.5, d.x * d.y * 4.0 + 0.1) * 0.5;
	ROUGHNESS = 0.12;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(d.x, 0.0, d.y, 0.0)).xyz * 0.5);
}
"""

# Gelände: Gras, Erde und Fels werden nach Höhe, Steilheit und Rauschen gemischt.
const TERRAIN := """
shader_type spatial;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 wpos;
varying vec3 wn;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float n = texture(noise_tex, wpos.xz * 0.035).r;
	float d = texture(noise_tex, wpos.xz * 0.22).r;
	vec3 grass = mix(vec3(0.05, 0.14, 0.02), vec3(0.22, 0.33, 0.05), d);
	vec3 dirt = mix(vec3(0.18, 0.09, 0.04), vec3(0.42, 0.25, 0.11), d);
	vec3 rock = mix(vec3(0.14, 0.11, 0.12), vec3(0.36, 0.29, 0.27), d);
	vec3 c = mix(grass, dirt, smoothstep(0.52, 0.66, n));
	c = mix(c, dirt, 1.0 - smoothstep(-1.2, 0.2, wpos.y));
	c = mix(c, rock, smoothstep(0.12, 0.35, 1.0 - wn.y));
	ALBEDO = c * mix(0.55, 1.0, smoothstep(-3.0, 1.0, wpos.y));
	ROUGHNESS = 0.95;
}
"""

const FOLIAGE := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
void vertex() {
	float w = sin(TIME * 1.4 + MODEL_MATRIX[3].x + MODEL_MATRIX[3].z + float(INSTANCE_ID));
	VERTEX.x += w * 0.06 * (1.0 - UV.y);
}
void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = t.rgb * COLOR.rgb;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 0.9;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.3, 0.0)).xyz);
	BACKLIGHT = vec3(0.5, 0.4, 0.1);
}
"""

# Vignette, Tempo-Unschärfe und vorgetäuschte Sonnenstrahlen.
const POST := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float speed = 0.0;
uniform vec2 sun = vec2(0.85, -0.1);
uniform float aspect = 1.0;
void fragment() {
	vec2 dir = SCREEN_UV - vec2(0.5);
	float edge = smoothstep(0.18, 0.7, length(dir));
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float amt = speed * edge * 0.06;
	if (amt > 0.001) {
		for (int i = 1; i < 6; i++) c += texture(screen, SCREEN_UV - dir * amt * float(i) / 5.0).rgb;
		c /= 6.0;
	}
	vec2 s = (SCREEN_UV - sun) * vec2(aspect, 1.0);
	float ang = atan(s.y, s.x);
	float rays = pow(0.5 + 0.5 * sin(ang * 17.0 + sin(ang * 7.0 + TIME * 0.3) * 2.0), 3.0);
	c += vec3(1.0, 0.7, 0.35) * rays * smoothstep(1.3, 0.1, length(s)) * 0.13;
	c *= 1.0 - edge * 0.26;
	COLOR = vec4(c, 1.0);
}
"""

static func noise_texture() -> ImageTexture:
	if not _cache.has("noise"):
		var a := _noise(11, 0.025)
		var b := _noise(23, 0.025)
		var out := Image.create(256, 256, false, Image.FORMAT_RGB8)
		for y in 256:
			for x in 256:
				out.set_pixel(x, y, Color(a.get_pixel(x, y).r, b.get_pixel(x, y).r, 0.5))
		_cache["noise"] = _tex(out)
	return _cache["noise"]

static func leaf_texture(key: String, blades: bool) -> ImageTexture:
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.25, 0.38, 0.08, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash()
	if blades:
		for i in 26:
			var bx := rng.randf_range(12, 116)
			var lean := rng.randf_range(-22, 22)
			var h := rng.randf_range(50, 122)
			var col := Color(0.3, 0.45, 0.08).lerp(Color(0.7, 0.66, 0.2), rng.randf())
			for s in int(h):
				var t := s / h
				var w := int(lerp(4.0, 1.0, t))
				for dx in range(-w, w + 1):
					img.set_pixel(clampi(int(bx + lean * t * t) + dx, 0, 127), 127 - s, col)
	else:
		for i in 190:
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * 54.0
			var cx := 64.0 + cos(a) * r
			var cy := 64.0 + sin(a) * r
			var col := Color(0.16, 0.3, 0.06).lerp(Color(0.62, 0.55, 0.12), rng.randf() * clampf((110.0 - cy) / 100.0, 0.0, 1.0))
			for y in range(-6, 7):
				for x in range(-9, 10):
					if x * x / 81.0 + y * y / 36.0 <= 1.0:
						img.set_pixel(clampi(int(cx) + x, 0, 127), clampi(int(cy) + y, 0, 127), col)
	_cache[key] = _tex(img)
	return _cache[key]

# Mesh-Merging: alle unbewegten Teile gleichen Materials zu Stücken zusammenfassen (weniger Draw Calls).
static func merge_static(parent: Node3D, chunk := 45.0) -> void:
	var groups := {}
	for n in parent.get_children():
		if not n is MeshInstance3D or n.has_meta("dyn") or n.get_child_count() > 0 or n.mesh.get_surface_count() != 1:
			continue
		var key := [n.material_override, n.mesh is PrimitiveMesh, int(floor(n.position.z / chunk)), n.cast_shadow]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(n)
	for key in groups:
		var list: Array = groups[key]
		if list.size() < 2:
			continue
		var center := Vector3(0, 0, (key[2] + 0.5) * chunk)
		var st := SurfaceTool.new()
		for n in list:
			var t: Transform3D = n.transform
			t.origin -= center
			st.append_from(n.mesh, 0, t)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = key[0]
		mi.cast_shadow = key[3]
		mi.position = center
		mi.visibility_range_end = 165.0 if list[0].visibility_range_end > 0.0 else 0.0
		parent.add_child(mi)
		for n in list:
			parent.remove_child(n)
			n.free()
