shader_type spatial;
// Fels und Sand: Normal Mapping, Umgebungsverdeckung, Gesteinsschichten, nasser Rand am Ufer.
#include "wellen.gdshaderinc"
global uniform float wasser_y;
global uniform vec3 sonne_richtung;
global uniform vec4 sonne_farbe : source_color;
uniform sampler2D fels : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D schichten : source_color, filter_linear_mipmap, repeat_enable;
uniform float skala = 0.085;
uniform float tiefe = 1.25;
uniform float sandig = 1.0;
uniform float helligkeit = 1.0;
uniform float schicht_laenge = 46.0;
uniform vec3 ritze : source_color = vec3(0.485, 0.304, 0.235);   // Farbe tiefer Spalten
uniform vec3 flach_a : source_color = vec3(0.797, 0.594, 0.437); // Sand, Gras, Schnee oder Asche auf flachen Stellen
uniform vec3 flach_b : source_color = vec3(0.906, 0.742, 0.576);
uniform float flach_ab = 0.74;
uniform float moos = 0.0;
uniform vec3 moos_farbe : source_color = vec3(0.25, 0.42, 0.12);
uniform float quader = 0.0;    // gemauerte Blöcke
uniform float glut = 0.0;      // glühende Risse
uniform vec3 glut_farbe : source_color = vec3(1.0, 0.35, 0.05);
uniform float glatt = 0.0;     // Eis
uniform bool leicht = false;   // halbe Texturzugriffe für schwächere Handys
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Spiegelkamera steht unter dem Wasser: alles unter der Oberfläche auf den Wasserspiegel drücken.
	// (Früher per discard im Fragment-Shader, das bremst Handy-Grafikchips stark.)
	if (CAMERA_POSITION_WORLD.y < wasser_y && wp.y < wasser_y) {
		wp.y = wasser_y;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	}
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 b = pow(abs(n), vec3(5.0));
	b /= b.x + b.y + b.z;
	vec4 tx;
	vec4 tz;
	vec4 ty;
	if (leicht) {   // eine schräge Projektion statt drei
		tx = texture(fels, vec2(wp.z + wp.x * 0.6, -wp.y + (wp.x + wp.z) * 0.5 * b.y) * skala);
		tz = tx;
		ty = tx;
	} else {
		tx = texture(fels, vec2(wp.z, -wp.y) * skala);
		tz = texture(fels, vec2(wp.x + 3.7, -wp.y) * skala);
		ty = texture(fels, wp.xz * skala * 0.9);
	}
	vec4 nah = texture(fels, vec2(wp.z + wp.x, -wp.y * 1.1) * skala * 3.7);
	vec3 tn = vec3(0.0);
	tn.zy += (tx.rg * 2.0 - 1.0) * vec2(1.0, -1.0) * b.x;
	tn.xy += (tz.rg * 2.0 - 1.0) * vec2(1.0, -1.0) * b.z;
	tn.xz += (ty.rg * 2.0 - 1.0) * b.y;
	vec2 nd = (nah.rg * 2.0 - 1.0) * vec2(1.0, -1.0) * (1.0 - b.y);
	tn += vec3(nd.x * b.z, nd.y, nd.x * b.x) * 0.55;
	float hoehe = tx.b * b.x + tz.b * b.z + ty.b * b.y;
	float ao = tx.a * b.x + tz.a * b.z + ty.a * b.y;
	ao *= mix(1.0, nah.a, 0.5);

	float biegung = sin(wp.z * 0.021) * 1.6 + sin(wp.x * 0.05 + wp.z * 0.009) * 1.1;
	vec3 farbe = texture(schichten, vec2(0.5, -(wp.y + biegung + hoehe * 1.4) / schicht_laenge)).rgb;
	farbe *= 0.62 + 0.72 * hoehe;
	farbe = mix(farbe, ritze, clamp((0.62 - ao) * 0.9, 0.0, 0.6));

	if (quader > 0.0) {   // Fugen im Verband, etwas Farbwechsel je Stein
		float u = b.x > b.z ? wp.z : wp.x;
		float reihe = floor(wp.y / 1.7);
		vec2 q = vec2(u / 3.4 + mod(reihe, 2.0) * 0.5, wp.y / 1.7);
		vec2 f = abs(fract(q) - 0.5);
		float fuge = smoothstep(0.455, 0.49, f.x + (hoehe - 0.5) * 0.02) + smoothstep(0.42, 0.485, f.y);
		farbe *= 0.86 + 0.28 * fract(sin(dot(floor(q), vec2(12.9898, 78.233))) * 43758.5);
		farbe = mix(farbe, ritze, clamp(fuge, 0.0, 1.0) * quader * 0.85);
	}
	if (moos > 0.0) {
		float mo = smoothstep(0.42, 0.68, nah.b * 0.45 + (1.0 - hoehe) * 0.3 + n.y * 0.45 + 0.22 * sin(wp.z * 0.11 + wp.y * 0.07)) * moos;
		farbe = mix(farbe, moos_farbe * (0.55 + 0.8 * nah.b), mo * (1.0 - b.y));
	}
	// Sand sammelt sich auf flachen Stellen
	float flach = smoothstep(flach_ab, flach_ab + 0.16, n.y + (hoehe - 0.5) * 0.22) * sandig;
	vec4 sa = texture(sand, wp.xz * 0.16);
	vec4 sg = leicht ? vec4(0.5) : texture(sand, wp.xz * 0.021);
	vec3 sandfarbe = mix(flach_a, flach_b, sg.b) * (0.8 + 0.4 * sa.b);
	farbe = mix(farbe, sandfarbe, flach);
	vec3 sn = vec3(sa.r * 2.0 - 1.0, 0.0, sa.g * 2.0 - 1.0) * 0.8;
	tn = mix(tn * tiefe, sn, flach);
	ao = mix(ao, sa.a, flach);

	farbe *= helligkeit;
	float nass = 1.0 - smoothstep(0.1, 1.1, wp.y - pegel(-wp.z) + hoehe * 0.35);
	farbe *= mix(1.0, 0.5, nass);
	ROUGHNESS = mix(mix(0.92, 0.7, hoehe * (1.0 - flach)), 0.22, max(nass, glatt));
	SPECULAR = 0.35;
	vec3 wnn = normalize(n + tn);
	NORMAL = normalize((VIEW_MATRIX * vec4(wnn, 0.0)).xyz);
	ALBEDO = farbe;
	AO = ao * COLOR.r;
	AO_LIGHT_AFFECT = 0.55;
	// Streiflicht an den Kanten, wenn die Sonne hinter dem Fels steht
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float rand = pow(1.0 - clamp(dot(wnn, v), 0.0, 1.0), 3.0);
	float gegen = pow(clamp(dot(-v, sonne_richtung), 0.0, 1.0), 3.0);
	EMISSION = sonne_farbe.rgb * farbe * rand * gegen * ao * COLOR.r * 0.9;
	if (glatt > 0.0) EMISSION += farbe * vec3(0.10, 0.22, 0.32) * rand * glatt;
	if (glut > 0.0) {
		float riss = smoothstep(0.40, 0.20, hoehe) * smoothstep(0.35, 0.75, 0.5 + 0.5 * sin(wp.z * 0.13 + wp.y * 0.21 + wp.x * 0.1));
		riss *= smoothstep(34.0, 0.0, wp.y - pegel(-wp.z)) * (0.75 + 0.25 * sin(fluss_zeit * 1.7 + wp.z * 0.2));
		EMISSION += glut_farbe * (riss * 2.6 + 0.35 * smoothstep(7.0, 0.0, wp.y - pegel(-wp.z))) * glut;
	}
}
