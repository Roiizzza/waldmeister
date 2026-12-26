shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Röhre zwischen zwei Welten: UV.x läuft einmal herum, UV.y in die Tiefe
global uniform float fluss_zeit;
uniform sampler2D karte : filter_linear_mipmap, repeat_enable;
uniform vec3 a : source_color = vec3(1.0, 0.45, 0.05);
uniform vec3 b : source_color = vec3(0.2, 0.6, 1.0);
uniform float weiter = 0.0;
void fragment() {
	float t = fluss_zeit;
	float n = texture(karte, vec2(UV.x * 2.0 + UV.y * 0.9, UV.y * 1.6 - t * 1.5)).b * 0.55 + texture(karte, vec2(UV.x * 5.0 - UV.y * 1.4, UV.y * 3.1 - t * 2.6)).b * 0.45;
	n = clamp((n - 0.28) / 0.34, 0.0, 1.0);
	float s = pow(n, 2.2);
	vec3 f = mix(a, b, clamp(weiter * 1.6 - 0.3 + UV.y * 0.7, 0.0, 1.0));
	vec3 c = mix(f * 0.10, f * 1.15, s) + vec3(1.0) * smoothstep(0.72, 1.0, n) * 0.55;
	ALBEDO = mix(c, mix(f, vec3(1.0), 0.75), smoothstep(0.55, 1.0, UV.y));
}
