// Gelände und Brocken: Normal Map, Rauheit, Verdeckung (gebacken), Kaustik
shader_type spatial;
uniform sampler2D fels_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D fels_h : repeat_enable, filter_linear_mipmap;
uniform sampler2D sand_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D kaustik : repeat_enable, filter_linear_mipmap;
uniform float wasser = 1.0;
uniform bool gebacken = true;
varying vec3 welt_pos;
varying vec3 welt_n;
void vertex() {
	welt_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	welt_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
vec3 srgb(vec3 c) { return pow(c, vec3(2.2)); }
vec3 schicht(float y) {
	float i = mod(floor(y / 11.0), 7.0);
	if (i < 1.0) return vec3(0.50, 0.24, 0.17);
	if (i < 2.0) return vec3(0.68, 0.31, 0.18);
	if (i < 3.0) return vec3(0.78, 0.44, 0.26);
	if (i < 4.0) return vec3(0.62, 0.27, 0.17);
	if (i < 5.0) return vec3(0.85, 0.62, 0.40);
	if (i < 6.0) return vec3(0.73, 0.37, 0.22);
	return vec3(0.57, 0.29, 0.21);
}
void fragment() {
	vec3 n = normalize(welt_n);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec2 ux = welt_pos.zy / 14.0;
	vec2 uz = welt_pos.xy / 14.0;
	vec2 uy = welt_pos.xz / 5.0;
	float hoehe = texture(fels_h, ux).r * w.x + texture(fels_h, uz).r * w.z + texture(fels_h, welt_pos.xz / 23.0).r * w.y;
	float gross = texture(fels_h, welt_pos.xz / 190.0).r;
	float flach = smoothstep(0.78, 0.93, n.y);
	vec3 fels = schicht(welt_pos.y + gross * 14.0 + hoehe * 3.0) * (0.6 + 0.75 * hoehe);
	vec3 sand = vec3(0.78, 0.60, 0.43) * (0.85 + 0.3 * gross);
	vec3 farbe = mix(fels, sand, flach);
	// Triplanare Normalen
	vec3 tx = texture(fels_n, ux).xyz * 2.0 - 1.0;
	vec3 tz = texture(fels_n, uz).xyz * 2.0 - 1.0;
	vec3 ty = texture(sand_n, uy).xyz * 2.0 - 1.0;
	vec3 stoer = vec3(0.0, tx.y, tx.x) * w.x + vec3(tz.x, tz.y, 0.0) * w.z + vec3(ty.x, 0.0, -ty.y) * w.y * 0.25;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + stoer), 0.0)).xyz);
	float verdeckung = gebacken ? COLOR.r : mix(0.55, 1.0, smoothstep(-0.6, 0.7, n.y));
	float nass = 1.0 - smoothstep(wasser + 0.2, wasser + 2.5, welt_pos.y);
	farbe *= mix(1.0, 0.65, nass);
	farbe = mix(vec3(dot(farbe, vec3(0.3, 0.55, 0.15))), farbe, 0.65);
	ALBEDO = srgb(clamp(farbe, 0.0, 1.0)) * mix(0.45, 1.0, verdeckung);
	AO = verdeckung;
	ROUGHNESS = mix(0.95 - 0.25 * hoehe * (1.0 - flach), 0.3, nass);
	SPECULAR = mix(0.08, 0.4, nass);
	if (welt_pos.y < wasser + 0.3) {
		vec2 k = welt_pos.xz / 9.0;
		float a = texture(kaustik, k + TIME * vec2(0.03, 0.017)).r;
		float b = texture(kaustik, k * 1.3 - TIME * vec2(0.021, 0.028)).r;
		EMISSION = vec3(1.0, 0.85, 0.6) * min(a, b) * 0.9;
	}
}
