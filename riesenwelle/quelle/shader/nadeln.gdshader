shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Zweigkarten mit Schneeauflage
uniform sampler2D bild : source_color, filter_linear_mipmap;
uniform float schnee = 0.75;
void fragment() {
	vec4 t = texture(bild, UV);
	// UV.x = entlang des Zweigs, UV.y = quer; Schnee liegt in der Mitte und zur Spitze hin
	float fleck = sin(UV.x * 23.0) * sin(UV.y * 31.0) * 0.12 + t.g * 0.5;
	float s = smoothstep(0.42, 0.62, (1.0 - abs(UV.y - 0.5) * 1.7) * 0.62 + fleck) * schnee;
	ALBEDO = mix(t.rgb * COLOR.rgb * vec3(0.62, 0.78, 0.72), vec3(0.86, 0.9, 1.0), s);
	ROUGHNESS = 0.85;
	BACKLIGHT = vec3(0.1, 0.14, 0.08);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
}
