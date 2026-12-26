shader_type spatial;
render_mode unshaded;
// Lavastrom: dunkle Schollen auf glühendem Grund, die langsam talwärts treiben.
#include "wellen.gdshaderinc"
uniform sampler2D karte : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying float ufer;
varying float steil;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ufer = COLOR.g;
	steil = 1.0 - abs(NORMAL.y);
	VERTEX.y += welle(wp.xz, 0.2) * 0.5;
}
void fragment() {
	vec2 p = wp.xz;
	float t = fluss_zeit;
	if (steil > 0.5) p = vec2((wp.x - wp.z) * 2.2, wp.y * 0.55 - t * 26.0);   // Fontäne schießt nach oben
	float a = texture(karte, p * vec2(0.055, 0.04) + vec2(0.0, t * 0.035)).b;
	float b = texture(karte, p * vec2(0.13, 0.10) + vec2(0.02 * t, t * 0.06)).b;
	float k = a * 0.62 + b * 0.38 + (steil > 0.5 ? -0.10 : ufer * 0.10);
	float heiss = smoothstep(0.62, 0.40, k);
	vec3 f = mix(vec3(0.05, 0.012, 0.008), vec3(1.0, 0.16, 0.01), smoothstep(0.0, 0.5, heiss));
	f = mix(f, vec3(2.6, 1.15, 0.18), smoothstep(0.45, 1.0, heiss) * (0.8 + 0.2 * sin(t * 1.3 + p.y * 0.1)));
	ALBEDO = f;
}
