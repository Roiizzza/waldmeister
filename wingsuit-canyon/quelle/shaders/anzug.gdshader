shader_type spatial;
// Wingsuit: Stoffbahnen, Körper zeichnet sich ab, Hinterkante flattert, Flügel biegen sich in der Kurve.
// COLOR.r = Körperanteil (0 Flügel, 1 Körper), UV = (Abstand von der Mitte 0..1, vorn 0 .. hinten 1), UV2.x = 1 oben, 0 unten
global uniform float fluss_zeit;
global uniform vec4 sonne_farbe : source_color;
uniform sampler2D fels : filter_linear_mipmap, repeat_enable;
uniform vec3 farbe : source_color = vec3(0.1, 0.7, 0.8);
uniform vec3 akzent : source_color = vec3(1.0, 0.35, 0.05);
uniform vec3 hell : source_color = vec3(0.95, 0.95, 0.90);
uniform int design = 0;
uniform float flattern = 1.0;
uniform float kurve = 0.0;    // -1..1, Verwindung in der Kurve
uniform float zug = 0.0;      // -1 Sturzflug .. 1 Steigen
varying vec3 op;
varying float koerper;
varying float oben;
vec3 biege(vec3 p) {   // dieselbe Formel steht in flieger.gd (_biege) für Hände und Füße
	float ax = abs(p.x);
	p.y += kurve * p.x * ax * 0.16 + zug * ax * ax * 0.10 - zug * max(p.z - 0.2, 0.0) * max(p.z - 0.2, 0.0) * 0.16;
	float sturz = max(-zug, 0.0);
	p.z += sturz * ax * ax * 0.30;
	p.x *= 1.0 - sturz * 0.16 * ax;
	return p;
}
void vertex() {
	op = VERTEX;
	koerper = COLOR.r;
	oben = UV2.x;
	float u = UV.y;
	float w = (1.0 - koerper) * u * u * flattern;
	VERTEX = biege(VERTEX);
	VERTEX.y += w * (sin(fluss_zeit * 34.0 + op.x * 11.0 - u * 6.0) * 0.020 + sin(fluss_zeit * 57.0 - op.x * 19.0 - u * 9.0) * 0.010);
}
void fragment() {
	float ax = abs(op.x);
	float u = UV.y;
	float px = fwidth(ax) + 0.0005;
	float fl = 1.0 - smoothstep(0.30, 0.55, koerper);           // Flügelstoff
	vec3 dunkel = mix(farbe * 0.22, vec3(0.030, 0.034, 0.042), 0.45);
	vec3 f = farbe;
	float leucht = 0.0;
	float schraeg = ax * 0.80 - op.z * 0.42;
	if (design == 0) {          // Klassik: helle Flügelspitzen
		f = mix(f, hell, step(0.50, schraeg));
		leucht = step(0.42, schraeg) * step(schraeg, 0.50);
	} else if (design == 1) {   // Flammen von der Vorderkante
		float z = abs(fract(ax * 4.6 + 0.2) - 0.5) * 2.0;
		float l = 0.30 + 0.42 * z * z + 0.10 * sin(ax * 23.0);
		f = mix(mix(hell, vec3(1.0, 0.75, 0.10), 0.5), f, smoothstep(l * 0.55 - 0.02, l * 0.55 + 0.02, u));
		leucht = smoothstep(l * 0.55 - 0.01, l * 0.55 + 0.02, u) * smoothstep(l + 0.02, l - 0.02, u);
	} else if (design == 2) {   // Pfeile
		float p = fract((op.z + ax * 0.95) * 2.3);
		f = mix(f, dunkel, step(0.62, p));
		leucht = step(0.50, p) * step(p, 0.62);
	} else if (design == 3) {   // Wespe: Querstreifen
		float p = fract((op.z - ax * 0.25) * 3.1 + 0.1);
		f = mix(f, vec3(0.035), step(0.55, p));
		leucht = smoothstep(0.90, 0.95, u) * 0.8;
	} else if (design == 4) {   // Strahlen aus der Schulter
		float w = atan(ax, op.z + 0.62) * 7.0;
		f = mix(f, f * 0.42 + vec3(0.10, 0.02, 0.16), step(0.5, fract(w)));
		leucht = smoothstep(0.06, 0.02, abs(fract(w) - 0.5));
	} else {                    // Carbon mit Leuchtlinien
		vec2 c = floor(op.xz * 26.0);
		f *= 0.7 + 0.6 * mod(c.x + c.y, 2.0);
		leucht = smoothstep(0.018, 0.008, abs(schraeg - 0.34)) + smoothstep(0.018, 0.008, abs(schraeg - 0.52)) + smoothstep(0.93, 0.96, u);
	}
	f = mix(f, akzent, clamp(leucht, 0.0, 1.0));
	// Luftkammern: helle Wölbung, dunkle Naht
	float k = fract(ax / 0.145);
	float naht = smoothstep(0.030 + px * 3.0, 0.0, min(k, 1.0 - k));
	float woelb = sin(k * PI);
	f *= mix(1.0, 0.80 + 0.24 * woelb, fl);
	f *= 1.0 - 0.55 * naht * fl;
	// Körper in dunklem Stoff mit farbigem Seitenstreifen, abgesetzte Vorder- und Hinterkante
	vec3 kf = mix(dunkel, farbe * 0.55, smoothstep(0.62, 0.50, koerper));
	f = mix(kf, f, fl);
	leucht *= fl;
	float kante = smoothstep(0.050, 0.030, u) + smoothstep(0.972, 0.982, u);
	f = mix(f, dunkel, clamp(kante, 0.0, 1.0) * fl);
	f *= mix(0.55, 1.0, oben);
	vec4 falte = texture(fels, op.xz * vec2(0.55, 0.28) + vec2(0.0, fluss_zeit * 0.02));
	f *= 0.90 + 0.20 * falte.b;
	ALBEDO = f;
	ROUGHNESS = mix(0.42, 0.58, falte.b);
	SPECULAR = 0.45;
	vec3 n = vec3((k - 0.5) * sign(op.x) * 0.55 * fl + (falte.r - 0.5) * 0.35, 0.0, (falte.g - 0.5) * 0.35);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	float rand = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// dünner Stoff: Licht scheint von oben leicht durch
	EMISSION = sonne_farbe.rgb * f * (rand * 0.45 + 0.10 * fl) + akzent * clamp(leucht, 0.0, 1.0) * 0.38;
}
