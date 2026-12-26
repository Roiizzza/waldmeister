shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;
// Schaum hinter Felsen (0), Kielwasser des Floßes (1), Strudel (2), Sprungwelle (3)
#include "wellen.gdshaderinc"
uniform sampler2D karte : filter_linear_mipmap, repeat_enable;
uniform int art = 0;
uniform float wild = 0.0;
uniform float staerke = 1.0;
uniform float buckel = 0.0;
varying vec2 q;
varying vec2 wxz;
void vertex() {
	q = UV * 2.0 - 1.0;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wxz = w.xz;
	VERTEX.y += welle(w.xz, wild) + 0.05 + pegel(-w.z) - pegel(-MODEL_MATRIX[3].z);
	if (art == 3) VERTEX.y += buckel * exp(-pow(q.y * 2.6, 2.0)) * (1.0 - pow(abs(q.x), 4.0));
	if (art == 2) VERTEX.y -= 0.0;
}
void fragment() {
	float t = fluss_zeit;
	float m = texture(karte, wxz * 0.33 + vec2(0.0, t * 0.55)).b * 0.6 + texture(karte, wxz * vec2(0.5, 0.21) + vec2(0.1, t * 0.9)).b * 0.4;
	float a = 0.0;
	vec3 f = vec3(0.95, 0.94, 0.9);
	if (art == 0) {
		// Fels sitzt bei q.y = 0.45, das Wasser strömt nach oben (kleines q.y)
		vec2 d = (q - vec2(0.0, 0.45)) * vec2(1.0, 1.55);
		float r = length(d);
		float ring = smoothstep(0.74, 0.44, r) * (0.72 + 0.28 * sin(t * 2.0 + q.x * 5.0));
		float lauf = clamp((0.45 - q.y) / 1.45, 0.0, 1.0);
		float arm = exp(-pow((abs(q.x) - 0.42 - lauf * 0.25) * 6.0, 2.0)) * (1.0 - lauf) * step(q.y, 0.45);
		float mitte = exp(-pow(q.x * 2.4, 2.0)) * (1.0 - lauf) * step(q.y, 0.45) * 0.7;
		a = max(ring, max(arm, mitte));
		a = smoothstep(0.42, 0.75, a * 0.62 + m * 0.95 - 0.30) * smoothstep(1.0, 0.8, abs(q.x)) * smoothstep(1.0, 0.8, abs(q.y));
	} else if (art == 1) {
		float lauf = (q.y + 1.0) * 0.5;
		float arm = exp(-pow((abs(q.x) - 0.20 - lauf * 0.6) * (8.5 - 3.5 * lauf), 2.0));
		float mitte = exp(-pow(q.x * 3.6, 2.0)) * 0.8 * (1.0 - lauf);
		a = smoothstep(0.42, 0.8, max(arm, mitte) * 0.6 + m * 0.95 - 0.27 - lauf * 0.28) * smoothstep(1.0, 0.6, lauf) * smoothstep(0.0, 0.08, lauf);
	} else if (art == 2) {
		float r = length(q);
		float w = atan(q.y, q.x);
		vec2 pol = vec2(w / 6.2832 * 3.0 + 1.6 / (r + 0.35) + t * 0.45, r * 0.7 - t * 0.12);
		float sp = texture(karte, pol).b * 0.5 + 0.5 * (0.5 + 0.5 * sin(w * 3.0 + 7.0 / (r + 0.3) + t * 4.5));
		float schaum = smoothstep(0.42, 0.66, sp) * smoothstep(1.0, 0.75, r) * smoothstep(0.12, 0.35, r);
		float loch = smoothstep(0.85, 0.15, r);
		f = mix(vec3(0.01, 0.07, 0.07), f, schaum);
		a = max(loch * 0.96, schaum) * smoothstep(1.0, 0.85, r);
	} else {
		float k = exp(-pow((q.y + 0.05) * 3.4, 2.0));
		a = clamp(k * (0.75 + m * 0.5) + smoothstep(0.55, 0.75, m) * (1.0 - abs(q.y)), 0.0, 1.0) * smoothstep(1.0, 0.8, abs(q.x)) * smoothstep(1.0, 0.7, abs(q.y));
		f = mix(vec3(0.08, 0.42, 0.38), f, smoothstep(0.35, 0.6, m * 0.6 + k * 0.35 + 0.05));
	}
	ALBEDO = f;
	ALPHA = a * staerke;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
