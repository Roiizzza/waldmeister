shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
// Portal in die nächste Welt: ein Strudel in ihren Farben
global uniform float fluss_zeit;
uniform sampler2D karte : filter_linear_mipmap, repeat_enable;
uniform vec3 tief : source_color = vec3(0.05, 0.1, 0.4);
uniform vec3 hell : source_color = vec3(0.3, 0.8, 1.0);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float w = atan(p.y, p.x) / TAU;
	float t = fluss_zeit;
	float n = texture(karte, vec2(w * 2.0 + r * 0.55 + t * 0.16, r * 0.5 + t * 0.32)).b * 0.6 + texture(karte, vec2(w * 5.0 - r * 0.9 + t * 0.22, r * 0.9 + t * 0.55)).b * 0.4;
	n = clamp((n - 0.28) / 0.34, 0.0, 1.0);
	float k = clamp(n * 0.9 + smoothstep(0.55, 0.0, r) * 0.55, 0.0, 1.0);
	ALBEDO = mix(tief, hell, k) + vec3(1.0) * smoothstep(0.75, 1.0, k) * 0.8;
	ALPHA = smoothstep(1.0, 0.93, r) * mix(0.72, 0.97, k);
}
