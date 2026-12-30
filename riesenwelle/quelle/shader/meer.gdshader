shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://shader/gemeinsam.gdshaderinc"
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
	float glanz = pow(max(dot(r, s), 0.0), 380.0) * 5.0 + pow(max(dot(r, s), 0.0), 40.0) * 0.22;
	f += sonnenfarbe * glanz * nah;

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
	vec3 sf = schaumfarbe * (0.62 + 0.3 * clamp(dot(nor, s), 0.0, 1.0) + 0.22 * t3);
	f = mix(f, sf, schaum);

	// Dunst zum Horizont
	f = mix(f, horizont, smoothstep(90.0, 520.0, dist));
	ALBEDO = f;
}
