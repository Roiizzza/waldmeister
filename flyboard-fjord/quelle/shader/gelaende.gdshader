shader_type spatial;
uniform sampler2D korn : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap;
varying vec3 welt;
varying vec3 wn;

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}

void fragment() {
	float steil = 1.0 - clamp(wn.y, 0.0, 1.0);
	vec2 uv = steil > 0.45 ? vec2(welt.x + welt.z, welt.y * 1.6) : welt.xz;
	float k = texture(korn, uv * 0.07).r;
	float grob = texture(korn, welt.xz * 0.011).r;
	vec3 sand = vec3(0.50, 0.40, 0.28);
	vec3 gras = mix(vec3(0.055, 0.12, 0.045), vec3(0.17, 0.22, 0.07), grob);
	vec3 fels = mix(vec3(0.13, 0.12, 0.13), vec3(0.34, 0.29, 0.26), k);
	vec3 schnee = vec3(0.86, 0.88, 0.94);
	vec3 f = mix(sand, gras, smoothstep(0.5, 1.8, welt.y + (k - 0.5) * 1.4));
	f = mix(f, fels, smoothstep(0.22, 0.45, steil + (grob - 0.5) * 0.3));
	float s = smoothstep(21.0, 29.0, welt.y + (k - 0.5) * 9.0) * (1.0 - smoothstep(0.5, 0.75, steil));
	f = mix(f, schnee, s);
	float nass = 1.0 - smoothstep(0.15, 0.7, welt.y);
	// COLOR.r = vorberechnete Verschattung (unter Bäumen, in Mulden)
	ALBEDO = f * (0.7 + 0.6 * k) * COLOR.r * (1.0 - nass * 0.5);
	ROUGHNESS = mix(0.95, 0.25, nass);
	NORMAL_MAP = texture(relief, uv * 0.09).rgb;
	NORMAL_MAP_DEPTH = 1.4;
}
