shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// Die geworfene Lippe: ein Wasservorhang, der vom Kamm in einer Wurfparabel fällt
#include "res://shader/gemeinsam.gdshaderinc"
#include "res://shader/effekte.gdshaderinc"
uniform vec3 flach : source_color = vec3(0.0, 0.62, 0.6);
uniform vec3 tief : source_color = vec3(0.0, 0.16, 0.27);
uniform vec3 schaumfarbe : source_color = vec3(0.93, 0.97, 1.0);
varying vec3 welt;
varying vec3 nor;
varying float wurf;
varying float staerke;

vec3 ort(float x, float s) {
	float rx = x - xp;
	float h = hoehe_bei(x);
	float b = brechen(rx) * (1.0 - smoothstep(10.0, 19.0, -rx));
	float zappel = (textureLod(rauschen, vec2(x * 0.11 + uhr * 0.6, s * 0.5 - uhr * 1.1), 0.0).r - 0.5) * s * h * 0.11;
	float z = h * 1.35 * b * s + zappel - 0.15;
	float y = welle(x, 0.0) + duenung_bei(x, 0.0) + h * (0.75 * s - 1.2 * s * s) * b + zappel * 0.6 - 0.05;
	return vec3(x, y, z);
}

void vertex() {
	float x = xp + VERTEX.x;
	float s = VERTEX.z;
	vec3 p = ort(x, s);
	nor = normalize(cross(ort(x + 0.3, s) - ort(x - 0.3, s), ort(x, min(1.0, s + 0.06)) - ort(x, max(0.0, s - 0.06))));
	wurf = s;
	staerke = brechen(VERTEX.x) * (1.0 - smoothstep(10.0, 19.0, -VERTEX.x));
	welt = p;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}

void fragment() {
	vec2 q = vec2(welt.x * 0.28, wurf * 0.5 - uhr * 0.9);
	float t1 = texture(rauschen, q).r;
	float t2 = texture(rauschen, q * vec2(3.0, 2.2) + vec2(0.3, -uhr * 0.6)).r;
	// ausgefranste Kante
	if (staerke < 0.04 || (wurf > 0.72 && t2 < (wurf - 0.72) * 2.6)) discard;
	vec3 v = normalize(CAMERA_POSITION_WORLD - welt);
	vec3 n = normalize(nor + vec3(t2 - 0.5, 0.0, t1 - 0.5) * 0.45);
	if (dot(n, v) < 0.0) n = -n;
	float fresnel = 0.02 + 0.98 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	vec3 r = reflect(-v, n);
	r.y = abs(r.y);
	vec3 s = normalize(sonne);
	float durch = 0.45 + 0.55 * pow(max(dot(-v, s), 0.0), 2.0);
	// von innen (Tube) leuchtet das Wasser
	vec3 f = mix(tief, flach, clamp(durch + wurf * 0.35 - (1.0 - t1) * 0.3, 0.0, 1.0));
	f = mix(f, himmel(r, TIME), clamp(fresnel, 0.0, 0.38));
	f += sonnenfarbe * pow(max(dot(r, s), 0.0), 120.0) * 0.6;
	// Licht fällt durch die Lippe: Kaustik an der Decke der Tube
	f += flach * kaustik(vec2(welt.x, wurf * 7.0 - uhr * 1.5), uhr) * (0.35 + 0.65 * durch) * 0.7 * fein;
	float rx = welt.x - xp;
	float menge = clamp(smoothstep(0.7, 1.05, wurf) * 0.8 + smoothstep(4.0, 14.0, -rx) + 0.03, 0.0, 1.0);
	float schaum = smoothstep(1.02 - menge, 1.3 - menge, t1 * 0.5 + t2 * 0.5 + menge * 0.2);
	schaum = max(schaum, smoothstep(0.7, 0.86, t2) * 0.35);
	f = mix(f, schaumfarbe * (0.6 + 0.28 * t2), schaum);
	f = dunst(f, welt, CAMERA_POSITION_WORLD, TIME);
	ALBEDO = f;
}
