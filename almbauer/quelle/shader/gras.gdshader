shader_type spatial;
render_mode cull_disabled;
// Halme wiegen im Wind, unten dunkel, oben hell. COLOR = Farbe der Instanz
uniform float wind = 0.3;
uniform float schnee = 0.0;
varying float hoch;
void vertex() {
	hoch = UV.y;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = sin(TIME * (1.6 + wind * 2.0) + w.x * 0.7 + w.z * 0.45) + 0.4 * sin(TIME * 4.1 + w.x * 1.9);
	VERTEX.x += s * hoch * hoch * (0.05 + wind * 0.16);
	VERTEX.y *= 1.0 - schnee * 0.55;
}
void fragment() {
	vec3 c = COLOR.rgb * mix(0.45, 1.25, hoch);
	ALBEDO = mix(c, vec3(0.85, 0.89, 0.95), schnee * smoothstep(0.35, 1.0, hoch));
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.85));
	ROUGHNESS = 0.9;
	BACKLIGHT = vec3(0.15, 0.2, 0.05);
}
