shader_type spatial;
// Böden, Wände und Figuren: Muster je Welt
uniform vec4 farbe : source_color = vec4(1.0);
uniform int muster = 0;
uniform float rand_an = 1.0;
varying vec3 wp;
varying vec3 wn;
float h21(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float rausch(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 n = abs(wn);
	vec2 p = n.y > 0.6 ? wp.xz : (n.x > n.z ? wp.zy : wp.xy);
	vec2 f = fract(p);
	vec2 e = min(f, 1.0 - f);
	float r = min(e.x, e.y);
	float quer = e.x < e.y ? f.y : f.x;
	float m = 0.0;
	if (muster == 0) { // Stoff mit Steppnaht
		m += sin(p.x * 88.0) * sin(p.y * 88.0) * 0.05 + (rausch(p * 3.0) - 0.5) * 0.08;
		float naht = smoothstep(0.022, 0.012, abs(r - 0.11)) * step(0.38, fract(quer * 7.0)) * rand_an;
		m += naht * 0.3;
	} else if (muster == 1) { // Kellerstein
		m += (rausch(p * 5.0) - 0.5) * 0.2 + (rausch(p * 17.0) - 0.5) * 0.1;
		m -= smoothstep(0.07, 0.0, r) * 0.22 * rand_an;
	} else if (muster == 2) { // Tapete mit Punkten
		vec2 q = fract(p * 2.0) - 0.5;
		m += smoothstep(0.17, 0.13, length(q)) * 0.17;
		m -= smoothstep(0.04, 0.0, r) * 0.08 * rand_an;
	} else if (muster == 3) { // Wiese
		m += (rausch(p * 4.0) - 0.5) * 0.22 + (rausch(vec2(p.x * 26.0, p.y * 9.0)) - 0.5) * 0.22;
	} else if (muster == 4) { // Blechplatte
		m += (rausch(vec2(p.x * 2.0, p.y * 40.0)) - 0.5) * 0.06;
		m -= smoothstep(0.03, 0.01, abs(r - 0.07)) * 0.16 * rand_an;
		m += smoothstep(0.045, 0.03, length(e - vec2(0.14))) * 0.3 * rand_an;
	} else if (muster == 5) { // Dielen
		m += (rausch(vec2(p.x * 2.0, p.y * 22.0)) - 0.5) * 0.24;
		m -= smoothstep(0.03, 0.0, abs(fract(p.y * 2.0) - 0.5) < 0.47 ? 1.0 : 0.0) * 0.16;
	}
	vec3 c = farbe.rgb * (1.0 + m);
	if (n.y < 0.5) c *= clamp(1.0 + wp.y * 0.55, 0.35, 1.0); // Kanten fallen in die Tiefe ab
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
