shader_type spatial;
// Hochhäuser: Fensterraster aus der Weltposition, tagsüber Glas, nachts zufällig beleuchtet.
global uniform vec4 sonne_farbe : source_color;
uniform float nacht = 0.0;
uniform vec3 himmel : source_color = vec3(0.6, 0.75, 0.9);
varying vec3 op;
varying vec3 on;
varying vec3 gr;
varying float saat;
float z(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	gr = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	op = VERTEX * gr;
	on = NORMAL;
	saat = fract(sin(dot(floor(MODEL_MATRIX[3].xz), vec2(1.7, 3.1))) * 437.5);
}
void fragment() {
	bool dach = abs(on.y) > 0.5;
	bool stirn = abs(on.x) > 0.5;
	vec2 p = vec2(stirn ? op.z : op.x, op.y);
	float typ = floor(saat * 3.999);
	vec2 raster = typ < 1.0 ? vec2(2.4, 3.2) : typ < 2.0 ? vec2(1.5, 3.4) : typ < 3.0 ? vec2(4.0, 3.0) : vec2(3.0, 3.6);
	vec2 q = p / raster;
	vec2 c = floor(q);
	vec2 f = abs(fract(q) - 0.5);
	float nah = clamp(1.6 - fwidth(q.y) * 2.2, 0.0, 1.0);   // in der Ferne weich ausblenden statt flimmern
	float fenster = dach ? 0.0 : step(f.x, typ < 2.0 ? 0.40 : 0.44) * step(f.y, typ == 1.0 ? 0.46 : 0.33);
	vec3 wand = saat < 0.2 ? vec3(0.55, 0.33, 0.25) : saat < 0.45 ? vec3(0.68, 0.62, 0.52) : saat < 0.7 ? vec3(0.16, 0.20, 0.25) : saat < 0.85 ? vec3(0.70, 0.48, 0.30) : vec3(0.36, 0.40, 0.42);
	float an = step(0.64, z(c + saat * 91.0 + (stirn ? 7.0 : 0.0)));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 glas = mix(vec3(0.05, 0.09, 0.13), himmel * 0.7, 0.35 + 0.6 * fres) * (0.75 + 0.5 * z(c + 3.0));
	float w = mix(0.55, fenster, nah);
	vec3 farbe = mix(wand, glas, w * (1.0 - nacht * 0.7));
	farbe *= mix(1.0, 0.45, nacht);
	ALBEDO = dach ? wand * 0.5 : farbe;
	ROUGHNESS = mix(0.85, 0.18, w);
	SPECULAR = 0.4;
	vec3 lampe = mix(vec3(1.0, 0.70, 0.36), vec3(0.55, 0.80, 1.0), step(0.78, z(c + 11.0)));
	vec3 neon = saat < 0.33 ? vec3(0.10, 1.0, 0.55) : saat < 0.66 ? vec3(0.10, 0.85, 1.0) : vec3(0.42, 0.30, 1.0);
	float streifen = dach ? 0.0 : step(0.5 * (stirn ? gr.z : gr.x) - abs(p.x), 0.35) * step(0.35, z(vec2(saat, 2.0))) + step(abs(mod(op.y + gr.y * 0.5, 18.0) - 17.0), 0.22);
	EMISSION = nacht * (lampe * an * mix(0.30, fenster, nah) * 0.85 + neon * streifen * 1.7);
}
