shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://shader/gemeinsam.gdshaderinc"
#include "res://shader/effekte.gdshaderinc"
// Surfer als Kugeln (xyz = Ort, w = Radius): für Schatten und Spiegelbild im Wasser
uniform vec4 figur[5];
uniform vec3 brett_ort;
uniform float kontakt = 1.0;
uniform sampler2D kraeusel : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tief : source_color = vec3(0.0, 0.09, 0.19);
uniform vec3 flach : source_color = vec3(0.0, 0.55, 0.55);
uniform vec3 schaumfarbe : source_color = vec3(0.93, 0.97, 1.0);
varying vec3 welt;
varying vec3 nor;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float y = flaeche(p.x, p.z);
	// Schaumwalze brodelt
	float w = weiss(p.x - xp) * exp(-quad((p.z - hoehe * 0.6) / (hoehe * 0.9)));
	float brodel = textureLod(rauschen, vec2(p.x * 0.06 - uhr * 0.5, p.z * 0.09 + uhr * 0.35), 0.0).r;
	y += w * (brodel - 0.35) * hoehe * 0.34;
	const float EPS = 0.45;
	nor = normalize(vec3(flaeche(p.x - EPS, p.z) - flaeche(p.x + EPS, p.z), 2.0 * EPS, flaeche(p.x, p.z - EPS) - flaeche(p.x, p.z + EPS)));
	VERTEX.y = y;
	welt = vec3(p.x, y, p.z);
}

// Wie stark trifft ein Strahl von p in Richtung d auf den Surfer?
float verdeckt(vec3 p, vec3 d, float weich) {
	float v = 0.0;
	for (int i = 0; i < 5; i++) {
		vec3 c = figur[i].xyz - p;
		float t = max(dot(c, d), 0.0);
		float ab_ = length(c - d * t);
		float rand_ = figur[i].w + t * weich;
		v = max(v, (1.0 - smoothstep(figur[i].w * 0.5, rand_ + 0.12, ab_)) * step(0.05, t) / (1.0 + t * 0.06));
	}
	return v;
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

	// Wasserkörper: dünnes Wasser oben an der Welle leuchtet türkis durch
	float h = hoehe_bei(welt.x);
	float duenn = smoothstep(0.12, 1.05, welt.y / max(h, 0.1)) * (welt.z > -h * 0.6 ? 1.0 : 0.25);
	float gegenlicht = 0.55 + 0.45 * pow(max(dot(-v, vec3(s.x, 0.0, s.z)), 0.0), 2.0);
	vec3 koerper = mix(tief, flach, duenn * gegenlicht);
	koerper += flach * clamp(welt.y / hoehe, 0.0, 0.3) * 0.25;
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
	float tal = exp(-quad((welt.z - h * 1.5) / (h * 0.55))) * (1.0 - schulter(welt.x - xp));
	float wurf_b = brechen(welt.x - xp) * (1.0 - smoothstep(10.0, 19.0, xp - welt.x));
	float dach = wurf_b * smoothstep(-0.2 * h, 0.2 * h, welt.z) * (1.0 - smoothstep(0.7, 1.15, welt.z / max(h * 1.35 * wurf_b, 0.1)));
	f *= 1.0 - clamp(schatten * 0.45 + nahbrett * 0.45 + tal * 0.16 + dach * 0.24, 0.0, 0.7);
	f += sonnenfarbe * glanz * nah * (1.0 - schatten) * (1.0 - dach * 0.6);

	// Schaum
	float rx = welt.x - xp;
	float t1 = texture(rauschen, q * 0.085 + vec2(uhr * 0.015)).r;
	float t2 = texture(rauschen, strom * vec2(0.3, 0.055)).r;
	float t3 = texture(rauschen, q * 0.31).r;
	float walze = weiss(rx) * exp(-quad((welt.z - hoehe * 0.5) / (hoehe * 1.25)));
	walze = max(walze, weiss(rx - 8.0) * smoothstep(0.0, 1.0, welt.z + hoehe) * (1.0 - smoothstep(hoehe * 1.5, hoehe * 4.0, welt.z)) * 0.7);
	float einschlag = brechen(rx + 1.5) * exp(-quad((welt.z - h * 1.35) / (h * 0.22))) * (1.0 - smoothstep(-26.0, -14.0, -rx - 34.0));
	float kamm = exp(-quad(welt.z / (h * 0.09))) * (0.35 + brechen(rx - 6.0)) * (1.0 - schulter(rx));
	float streifen = smoothstep(0.62, 0.8, t2) * smoothstep(0.08, 0.5, welt.y / hoehe) * step(0.0, welt.z) * 0.45;
	float kronen = smoothstep(0.73, 0.86, t1) * smoothstep(0.25, 0.9, duenung) * 0.7;
	float menge = clamp(walze * 1.5 + einschlag * 1.2 + kamm * 0.9, 0.0, 1.0);
	float schaum = smoothstep(1.0 - menge, 1.25 - menge, t1 * 0.55 + t3 * 0.45 + menge * 0.18) * step(0.02, menge);
	schaum = clamp(schaum + streifen * smoothstep(0.35, 0.65, t3) + kronen * t3, 0.0, 1.0);
	vec3 kf = texture(kraeusel, q * 0.21 + vec2(uhr * 0.03, 0.0)).xyz * 2.0 - 1.0;
	vec3 nf = normalize(nor + vec3(kf.x, 0.0, kf.y) * 1.3);
	vec3 sf = schaumfarbe * (0.56 + 0.4 * clamp(dot(nf, s), 0.0, 1.0) + 0.22 * t3) * (1.0 - schatten * 0.4);
	f = mix(f, sf, schaum);

	f = dunst(f, welt, CAMERA_POSITION_WORLD, TIME);
	ALBEDO = f;
}
