// Flagge: weht im Wind und leuchtet im Gegenlicht (nachgebildetes Subsurface Scattering)
shader_type spatial;
render_mode cull_disabled;
uniform vec3 farbe : source_color = vec3(0.75, 0.1, 0.06);
uniform vec3 sonnenrichtung = vec3(0.0, 0.7, 0.7);
void vertex() {
	float f = UV.x;
	VERTEX.z += sin(UV.x * 9.0 - TIME * 5.0 + UV.y * 2.0) * 0.22 * f;
	VERTEX.y += sin(UV.x * 6.0 - TIME * 4.0) * 0.08 * f;
}
void fragment() {
	ALBEDO = farbe;
	ROUGHNESS = 0.9;
	vec3 sonne = normalize((VIEW_MATRIX * vec4(sonnenrichtung, 0.0)).xyz);
	float gegen = pow(clamp(dot(-VIEW, sonne), 0.0, 1.0), 3.0);
	EMISSION = farbe * (0.08 + gegen * 0.9);
}
