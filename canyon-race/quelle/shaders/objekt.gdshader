shader_type spatial;
// Ausrüstung: Grundfarbe mit Abrieb und Staub, dazu feine Oberflächenstruktur.
global uniform vec3 sonne_richtung;
global uniform vec4 sonne_farbe : source_color;
uniform sampler2D fels : filter_linear_mipmap, repeat_enable;
uniform vec3 farbe : source_color = vec3(1.0);
uniform vec3 schmutz : source_color = vec3(0.34, 0.17, 0.09);
uniform float abrieb = 0.4;
uniform float rau = 0.6;
uniform float metall = 0.0;
uniform float relief = 0.35;
uniform float streifen = 0.0;
uniform float leuchten = 0.0;
uniform float muster = 0.0;
uniform float vertexfarbe = 0.0;  // Farbe aus dem Netz (zusammengefasste Gegner)
varying vec3 op;
varying vec3 on;
void vertex() { op = VERTEX; on = NORMAL; }
void fragment() {
	vec3 b = pow(abs(normalize(on)), vec3(4.0));
	b /= b.x + b.y + b.z;
	vec4 g = texture(fels, op.zy * 0.45) * b.x + texture(fels, op.xz * 0.45) * b.y + texture(fels, op.xy * 0.45) * b.z;
	vec4 k = texture(fels, (op.xz + op.yy) * 1.9);
	float m = smoothstep(0.62, 0.30, g.b * 0.7 + k.b * 0.4) + (1.0 - g.a) * 0.6;
	m = clamp(m * abrieb * 1.5, 0.0, 0.9);
	vec3 grundfarbe = mix(farbe, COLOR.rgb, vertexfarbe);
	float mu = max(muster, COLOR.a * 2.0 * vertexfarbe);
	vec3 f = grundfarbe * (0.88 + 0.24 * k.b);
	if (streifen > 0.0) f = mix(f, vec3(0.86, 0.80, 0.68), step(abs(fract(op.z * streifen) - 0.5), 0.07));
	if (mu > 0.5 && mu < 1.5) {   // Rennstreifen in Pfeilform
		float pf = fract(op.z * 0.85 + abs(op.x) * 1.7 + 0.1);
		f = mix(f, vec3(0.02, 0.16, 0.42), step(0.72, pf));
		f = mix(f, vec3(0.95, 0.95, 0.9), step(0.66, pf) * step(pf, 0.72));
	}
	if (mu > 1.5) {   // Wingsuit: Stoffbahnen, helle Außenfelder, dunkle Nähte
		float ax = abs(op.x); float schraeg = ax * 0.75 - op.z * 0.42;
		f = mix(f, vec3(0.93, 0.93, 0.88), step(0.62, schraeg + 0.18));
		f = mix(f, vec3(0.95, 0.20, 0.02), step(0.52, schraeg + 0.18) * step(schraeg + 0.18, 0.62));
		f *= 1.0 - 0.55 * smoothstep(0.012, 0.004, abs(fract(ax / 0.16) - 0.5) * 0.16);
	}
	ALBEDO = mix(f, schmutz, m);
	ROUGHNESS = mix(rau, 0.95, m);
	METALLIC = metall * (1.0 - m);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((g.r - 0.5) + (k.r - 0.5) * 0.4, 0.0, (g.g - 0.5) + (k.g - 0.5) * 0.4, 0.0)).xyz * relief);
	float rand = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	RIM = 0.0;
	EMISSION = sonne_farbe.rgb * rand * 0.35 * (0.25 + 0.75 * grundfarbe) + grundfarbe * leuchten;
}
