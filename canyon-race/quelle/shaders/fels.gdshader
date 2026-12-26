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
uniform float nass_radius = 0.0;   // > 0: Fels steht im Wasser
uniform bool leicht = false;   // halbe Texturzugriffe für schwächere Handys
varying vec3 wp;
varying vec3 wn;
varying float ursprung;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Spiegelkamera steht unter dem Wasser: alles unter der Oberfläche auf den Wasserspiegel drücken.
	// (Früher per discard im Fragment-Shader, das bremst Handy-Grafikchips stark.)
	if (CAMERA_POSITION_WORLD.y < wasser_y && wp.y < wasser_y) {
		wp.y = wasser_y;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	}
	ursprung = MODEL_MATRIX[3].y;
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
	vec3 farbe = texture(schichten, vec2(0.5, -(wp.y + biegung + hoehe * 1.4) / 46.0)).rgb;
	farbe *= 0.62 + 0.72 * hoehe;
	farbe = mix(farbe, vec3(0.20, 0.075, 0.045), clamp((0.62 - ao) * 0.9, 0.0, 0.6));

	// Sand sammelt sich auf flachen Stellen
	float flach = smoothstep(0.74, 0.90, n.y + (hoehe - 0.5) * 0.22) * sandig;
	vec4 sa = texture(sand, wp.xz * 0.16);
	vec4 sg = leicht ? vec4(0.5) : texture(sand, wp.xz * 0.021);
	vec3 sandfarbe = mix(vec3(0.60, 0.31, 0.16), vec3(0.80, 0.51, 0.29), sg.b) * (0.8 + 0.4 * sa.b);
	farbe = mix(farbe, sandfarbe, flach);
	vec3 sn = vec3(sa.r * 2.0 - 1.0, 0.0, sa.g * 2.0 - 1.0) * 0.8;
	tn = mix(tn * tiefe, sn, flach);
	ao = mix(ao, sa.a, flach);

	farbe *= helligkeit;
	// COLOR.b = Piste (1 in der Mitte): festgefahrener Sand mit Reifenspuren
	float piste = smoothstep(0.02, 0.30, COLOR.b);
	float rille = smoothstep(0.10, 0.04, abs(COLOR.b - 0.76)) * 0.45 + smoothstep(0.05, 0.02, abs(COLOR.b - 0.52)) * 0.25;
	farbe = mix(farbe, vec3(0.50, 0.30, 0.17) * (0.78 + 0.4 * sa.b) * (1.0 - rille), piste * 0.85);
	float nass = clamp(COLOR.g * 1.3 - hoehe * 0.3, 0.0, 1.0);
	if (nass_radius > 0.0) nass = 1.0 - smoothstep(0.1, 0.7, (wp.y - ursprung) / nass_radius);
	farbe *= mix(1.0, 0.5, nass);
	ROUGHNESS = mix(mix(0.92, 0.7, hoehe * (1.0 - flach)), 0.22, nass);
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
}
