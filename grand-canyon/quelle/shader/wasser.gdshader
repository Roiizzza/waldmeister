// Wasser: Wellen (Normal Map), Fresnel, Spiegelung
shader_type spatial;
render_mode blend_mix, cull_disabled;
uniform sampler2D wellen : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D spiegel : source_color, filter_linear;
uniform bool mit_spiegel = false;
varying vec3 welt_pos;
void vertex() { welt_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 a = texture(wellen, welt_pos.xz / 17.0 + TIME * vec2(0.012, 0.007)).xyz * 2.0 - 1.0;
	vec3 b = texture(wellen, welt_pos.xz / 7.0 - TIME * vec2(0.018, 0.022)).xyz * 2.0 - 1.0;
	vec3 n = normalize(vec3((a.x + b.x) * 0.05, 1.0, (a.y + b.y) * 0.05));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fresnel = 0.04 + 0.96 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 tief = vec3(0.02, 0.11, 0.12);
	if (mit_spiegel) {
		vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + n.xz * 0.06;
		ALBEDO = tief;
		EMISSION = texture(spiegel, clamp(uv, 0.001, 0.999)).rgb * clamp(fresnel + 0.25, 0.0, 0.9);
		SPECULAR = 0.15;
		ROUGHNESS = 0.25;
	} else {
		ALBEDO = mix(tief, vec3(0.45, 0.33, 0.25), fresnel);
		ROUGHNESS = 0.08;
	}
	ALPHA = clamp(0.45 + fresnel, 0.0, 0.96);
}
