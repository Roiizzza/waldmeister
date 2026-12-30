shader_type spatial;
render_mode cull_back;
// Boden: Gras, Fels, Weg und Schnee. COLOR.r = Weg/Erde, COLOR.g = Fels
uniform sampler2D rauschen : repeat_enable, filter_linear_mipmap;
uniform vec3 gras : source_color = vec3(0.28, 0.52, 0.14);
uniform float schnee = 0.0;
uniform float nass = 0.0;
varying vec3 ort;
varying vec3 nrm;
void vertex() {
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nrm = NORMAL;
}
void fragment() {
	float grob = texture(rauschen, ort.xz * 0.013).r;
	float fein = texture(rauschen, ort.xz * 0.11).r;
	float korn = texture(rauschen, ort.xz * 0.53).r;
	vec3 wiese = gras * (0.72 + grob * 0.55) * (0.85 + korn * 0.3);
	wiese = mix(wiese, wiese * vec3(1.25, 1.12, 0.65), smoothstep(0.52, 0.75, fein));
	vec3 erde = vec3(0.21, 0.13, 0.065) * (0.75 + korn * 0.6);
	vec3 fels = vec3(0.23, 0.215, 0.2) * (0.55 + fein * 0.7 + korn * 0.35);
	float weg = smoothstep(0.35, 0.65, COLOR.r + (fein - 0.5) * 0.5);
	float steil = smoothstep(0.86, 0.66, nrm.y + (fein - 0.5) * 0.2);
	float stein = clamp(max(COLOR.g, steil), 0.0, 1.0);
	vec3 farbe = mix(mix(wiese, fels, stein), erde, weg);
	float weiss = smoothstep(0.0, 0.25, schnee * 1.35 - (1.0 - nrm.y) * 1.6 - (fein - 0.5) * 0.5);
	weiss *= (1.0 - weg * 0.45) * smoothstep(0.0, 0.08, schnee);
	farbe = mix(farbe * (1.0 - nass * 0.3), vec3(0.82, 0.86, 0.93) * (0.93 + korn * 0.12), weiss);
	ALBEDO = farbe;
	ROUGHNESS = mix(0.95, 0.45, nass * (1.0 - weiss));
}
