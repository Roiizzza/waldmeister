shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
uniform sampler2D wellen : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float klar = 0.0;
varying vec3 welt;

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n1 = texture(wellen, welt.xz * 0.07 + TIME * vec2(0.012, 0.008)).rgb;
	vec3 n2 = texture(wellen, welt.xz * 0.19 - TIME * vec2(0.015, 0.011)).rgb;
	NORMAL_MAP = (n1 + n2) * 0.5;
	NORMAL_MAP_DEPTH = 0.45;
	ALBEDO = vec3(0.045, 0.085, 0.045);
	ALPHA = mix(0.95, 0.28, klar);
	ROUGHNESS = 0.06;
	SPECULAR = 0.7;
}
