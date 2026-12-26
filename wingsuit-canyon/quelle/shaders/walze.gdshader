shader_type spatial;
render_mode cull_disabled;
// Lawine oder Lavawelle: rollende Wand hinter dem Piloten
global uniform float fluss_zeit;
global uniform vec4 sonne_farbe : source_color;
uniform sampler2D karte : filter_linear_mipmap, repeat_enable;
uniform float lava = 0.0;
varying vec2 q;
float n(vec2 p) {
	float t = fluss_zeit;
	return texture(karte, vec2(p.x * 1.6, p.y * 0.9 - t * 0.42)).b * 0.6 + texture(karte, vec2(p.x * 3.9 + 0.3, p.y * 2.1 - t * 0.75)).b * 0.4;
}
void vertex() {
	q = UV;
	float h = (n(UV) - 0.44) * 2.6;
	VERTEX += NORMAL * h * 9.0 * smoothstep(0.0, 0.12, UV.y);
	VERTEX.y += sin(UV.x * 23.0 + fluss_zeit * 3.0) * 0.8;
}
void fragment() {
	float a = clamp((n(q) - 0.28) / 0.34, 0.0, 1.0);
	float b = clamp((n(q * 2.7 + 0.4) - 0.28) / 0.34, 0.0, 1.0);
	float k = a * 0.65 + b * 0.35;
	vec3 schnee = mix(vec3(0.30, 0.46, 0.68), vec3(0.97, 0.99, 1.0), smoothstep(0.10, 0.75, k));
	float heiss = smoothstep(0.55, 0.20, k) + smoothstep(0.30, 0.0, q.y) * 0.7;
	vec3 kruste = mix(vec3(0.06, 0.03, 0.028), vec3(0.20, 0.07, 0.04), b);
	ALBEDO = mix(schnee, kruste, lava);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	EMISSION = mix(schnee * 0.22 * sonne_farbe.rgb, mix(vec3(1.0, 0.14, 0.01), vec3(2.6, 1.2, 0.2), smoothstep(0.5, 1.2, heiss)) * clamp(heiss, 0.0, 1.0) * 1.3, lava);
}
