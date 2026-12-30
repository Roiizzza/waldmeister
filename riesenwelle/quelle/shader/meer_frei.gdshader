shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://shader/gemeinsam.gdshaderinc"
#include "res://shader/effekte.gdshaderinc"
uniform sampler2D kraeusel : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tief : source_color = vec3(0.0, 0.09, 0.19);
uniform vec3 flach : source_color = vec3(0.0, 0.55, 0.55);
uniform vec3 schaumfarbe : source_color = vec3(0.93, 0.97, 1.0);
varying vec3 welt;
varying vec3 nor;

uniform float wellenhoehe = 2.2;
uniform float seegang = 0.9;
uniform vec3 inseln[5];
varying float kamm_;

float ruhe(vec2 p) {
	float f = 1.0;
	for (int i = 0; i < 5; i++) f *= smoothstep(inseln[i].z + 4.0, inseln[i].z + 45.0, length(p - inseln[i].xy));
	return f;
}
// gibt (Höhe, Kammschaum) zurück – Spiegel von scripts/freimeer.gd
vec2 frei(vec2 p) {
	vec4 w[4] = vec4[4](vec4(0.93, 0.37, 23.0, 0.45), vec4(-0.45, 0.89, 13.0, 0.28), vec4(0.2, 0.98, 7.5, 0.17), vec4(-0.8, 0.6, 4.3, 0.1));
	vec4 z[3] = vec4[3](vec4(0.12, 0.993, 64.0, 1.0), vec4(-0.35, 0.937, 43.0, 0.65), vec4(0.55, 0.835, 31.0, 0.45));
	float y = 0.0;
	float schaum = 0.0;
	for (int i = 0; i < 4; i++) {
		float k = 6.2831853 / w[i].z;
		y += w[i].w * sin(k * (w[i].x * p.x + w[i].y * p.y) - sqrt(9.81 * k) * uhr) * seegang;
	}
	for (int i = 0; i < 3; i++) {
		float k = 6.2831853 / z[i].z;
		float ph = k * (z[i].x * p.x + z[i].y * p.y) - sqrt(9.81 * k) * uhr + 1.3 * sin(p.x * 0.017 + float(i) * 2.1);
		float gruppe = 0.5 + 0.5 * sin(p.x * 0.023 + float(i) * 1.7 + sin(p.y * 0.011));
		float c = pow(max(0.5 + 0.5 * sin(ph), 0.0), 6.0);
		y += c * wellenhoehe * z[i].w * (0.35 + 0.65 * gruppe);
		schaum += smoothstep(0.8, 0.99, c) * smoothstep(0.45, 0.9, gruppe) * z[i].w;
	}
	float r = ruhe(p);
	return vec2(y * r, schaum * r);
}

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 h = frei(p.xz);
	const float EPS = 0.45;
	nor = normalize(vec3(frei(p.xz - vec2(EPS, 0.0)).x - frei(p.xz + vec2(EPS, 0.0)).x, 2.0 * EPS, frei(p.xz - vec2(0.0, EPS)).x - frei(p.xz + vec2(0.0, EPS)).x));
	VERTEX.y = h.x;
	kamm_ = h.y;
	welt = vec3(p.x, h.x, p.z);
}

void fragment() {
	vec2 q = vec2(welt.x, welt.z + uhr * tempo);
	// auf der Vorderseite strömt das Wasser den Hang hinauf
	vec2 strom = vec2(welt.x * 1.0, (welt.z + welt.y * 1.4 + uhr * 3.2));
	vec3 k1 = texture(kraeusel, q * 0.045 + vec2(uhr * 0.02, 0.0)).xyz * 2.0 - 1.0;
	vec3 k2 = texture(kraeusel, strom * 0.17).xyz * 2.0 - 1.0;
	vec3 k3 = texture(kraeusel, q * 0.011 - vec2(0.0, uhr * 0.008)).xyz * 2.0 - 1.0;
	float dist = length(welt - CAMERA_POSITION_WORLD);
	float nah = 1.0 - smoothstep(40.0, 260.0, dist) * 0.75;
	vec3 n = normalize(nor + vec3(k1.x + k2.x * 0.55 + k3.x * 0.8, 0.0, k1.y + k2.y * 0.55 + k3.y * 0.8) * 0.33 * nah);
	vec3 v = normalize(CAMERA_POSITION_WORLD - welt);
	if (dot(n, v) < 0.0) n = normalize(n - v * dot(n, v) * 1.05);
	float fresnel = 0.02 + 0.98 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	vec3 r = reflect(-v, n);
	r.y = abs(r.y);
	vec3 spiegel = himmel(r, TIME);
	vec3 s = normalize(sonne);

	// Wasserkörper: Kämme leuchten türkis durch
	float duenn = smoothstep(0.1, 1.1, welt.y / max(wellenhoehe, 0.1));
	float gegenlicht = 0.55 + 0.45 * pow(max(dot(-v, vec3(s.x, 0.0, s.z)), 0.0), 2.0);
	vec3 koerper = mix(tief, flach, duenn * gegenlicht);
	koerper += flach * clamp(welt.y / wellenhoehe, 0.0, 0.3) * 0.25;
	koerper *= 0.75 + 0.35 * clamp(dot(n, s) + 0.3, 0.0, 1.0);
	vec3 f = mix(koerper, spiegel, clamp(fresnel, 0.0, 0.85));
	// Böenfelder (prozedurales Rauschen) als Rauheitskarte
	float rau = smoothstep(0.38, 0.68, texture(rauschen, q * 0.012 + vec2(0.0, uhr * 0.004)).r);
	float schaerfe = mix(620.0, 60.0, rau);
	float glanz = pow(max(dot(r, s), 0.0), schaerfe) * mix(7.0, 1.3, rau) + pow(max(dot(r, s), 0.0), 40.0) * 0.18;
	f *= 1.0 - 0.13 * rau;
	// Kaustik im durchscheinenden Wasser der Wellenwand
	f += flach * kaustik(vec2(welt.x, welt.y * 2.2 + welt.z), uhr) * duenn * 0.55 * nah * fein;
	// Spiegelbild des Surfers, vom Kräuseln verzerrt
	vec3 rs = reflect(-v, normalize(mix(nor, n, 0.35)));
	float spiegelbild = verdeckt(welt, rs, 0.04) * fein;
	f = mix(f, vec3(0.03, 0.05, 0.08), spiegelbild * 0.4);
	// weicher Schatten von der tiefen Sonne
	float schatten = verdeckt(welt, s, 0.07);
	// Umgebungsverdeckung: unter dem Brett, im Wellental und unter der Lippe
	float nahbrett = exp(-dot(welt - brett_ort, welt - brett_ort) * 1.3) * kontakt;
	float tal = (1.0 - smoothstep(-0.3, wellenhoehe * 0.35, welt.y)) * 0.6;
	float dach = 0.0;
	f *= 1.0 - clamp(schatten * 0.45 + nahbrett * 0.45 + tal * 0.16 + dach * 0.24, 0.0, 0.7);
	f += sonnenfarbe * glanz * nah * (1.0 - schatten) * (1.0 - dach * 0.6);

	// Schaum
	float t1 = texture(rauschen, q * 0.085 + vec2(uhr * 0.015)).r;
	float t2 = texture(rauschen, strom * vec2(0.3, 0.055)).r;
	float t3 = texture(rauschen, q * 0.31).r;
	float menge = clamp(kamm_ * 0.95, 0.0, 1.0);
	for (int i = 0; i < 5; i++) {
		float rand_ = length(welt.xz - inseln[i].xy) - inseln[i].z;
		menge = max(menge, (1.0 - smoothstep(0.0, 9.0, rand_)) * (0.6 + 0.3 * sin(rand_ * 1.6 - uhr * 2.4)));
	}
	float schaum = smoothstep(1.0 - menge, 1.25 - menge, t1 * 0.55 + t3 * 0.45 + menge * 0.18) * step(0.02, menge);
	schaum = clamp(schaum + smoothstep(0.74, 0.86, t1) * smoothstep(0.55, 0.8, t2) * seegang * 0.35, 0.0, 1.0);
	vec3 kf = texture(kraeusel, q * 0.21 + vec2(uhr * 0.03, 0.0)).xyz * 2.0 - 1.0;
	vec3 nf = normalize(nor + vec3(kf.x, 0.0, kf.y) * 1.3);
	vec3 sf = schaumfarbe * (0.56 + 0.4 * clamp(dot(nf, s), 0.0, 1.0) + 0.22 * t3) * (1.0 - schatten * 0.4);
	f = mix(f, sf, schaum);

	f = dunst(f, welt, CAMERA_POSITION_WORLD, TIME);
	ALBEDO = f;
}
