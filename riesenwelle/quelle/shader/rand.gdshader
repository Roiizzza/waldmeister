shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// Fresnel-Randlicht: hebt den Surfer vom Wasser ab
uniform vec3 farbe : source_color = vec3(1.0, 0.85, 0.6);
uniform float kraft = 1.0;

void fragment() {
	float r = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.6);
	ALBEDO = farbe * r * kraft;
}
