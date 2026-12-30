shader_type spatial;
// Schillern: Farbe hängt vom Blickwinkel ab (Brille, Board)
uniform float versatz = 0.0;
varying vec3 ort;
void vertex() { ort = VERTEX; }
void fragment() {
	float w = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 farbe = 0.5 + 0.5 * cos(6.2831 * (w * 1.3 + ort.x * 0.8 + ort.z * 0.25 + versatz + vec3(0.0, 0.33, 0.67)));
	ALBEDO = farbe * 0.8;
	METALLIC = 0.7;
	ROUGHNESS = 0.12;
	EMISSION = farbe * 0.12;
}
