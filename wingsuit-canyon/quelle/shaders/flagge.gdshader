shader_type spatial;
render_mode cull_disabled;
// Zerrissene Flagge, die im Gegenlicht durchscheint.
global uniform vec3 sonne_richtung;
global uniform vec4 sonne_farbe : source_color;
global uniform float fluss_zeit;
uniform sampler2D karte : filter_linear_mipmap, repeat_enable;
uniform float wind = 1.0;
varying vec3 wp;
void vertex() {
	float u = UV.x;
	float ph = u * 6.0 - fluss_zeit * (9.0 + wind * 3.0);
	VERTEX.x += sin(ph + UV.y * 1.2) * 0.16 * u;
	VERTEX.y += (sin(ph * 0.7 + 1.0) * 0.05 - 0.14 * u * u) * u;
	NORMAL = normalize(vec3(1.0, 0.0, -cos(ph + UV.y * 1.2) * 0.8 * u));
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float riss = texture(karte, vec2(UV.y * 0.9, 0.31)).b * 0.6 + texture(karte, vec2(UV.y * 2.3, 0.77)).b * 0.25;
	if (UV.x > 0.62 + riss * 0.55) discard;
	if (length((UV - vec2(0.42, 0.30)) * vec2(1.5, 1.0)) < 0.055) discard;
	if (length((UV - vec2(0.63, 0.68)) * vec2(1.5, 1.0)) < 0.04) discard;
	float gew = texture(karte, UV * vec2(3.0, 2.0)).b;
	vec3 f = vec3(0.70, 0.055, 0.03) * (0.75 + 0.45 * gew);
	f *= 1.0 - 0.45 * smoothstep(0.06, 0.0, min(UV.y, 1.0 - UV.y));
	ALBEDO = f;
	ROUGHNESS = 0.95;
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float durch = 0.15 + pow(clamp(dot(-v, sonne_richtung) * 0.5 + 0.5, 0.0, 1.0), 4.0);
	EMISSION = vec3(1.0, 0.12, 0.05) * sonne_farbe.rgb * durch * (0.45 + 0.25 * gew);
}
