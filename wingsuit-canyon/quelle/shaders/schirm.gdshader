shader_type spatial;
render_mode cull_disabled;
// Gleitschirm. UV.x läuft über die Spannweite (0..1), UV.y von vorn nach hinten.
global uniform vec4 sonne_farbe : source_color;
uniform int design = 0;
uniform vec3 a : source_color = vec3(0.95, 0.22, 0.03);
uniform vec3 b : source_color = vec3(0.93, 0.93, 0.88);
float kreis(vec2 p, vec2 c, float r) { return length(p - c) - r; }
float kiste(vec2 p, vec2 c, vec2 g) { vec2 d = abs(p - c) - g; return max(d.x, d.y); }
void fragment() {
	float z = UV.x * 9.0;
	float kammer = floor(z);
	vec2 p = vec2((UV.x - 0.5) * 5.0, UV.y - 0.52);   // etwa quadratisch, Mitte des Schirms
	vec3 f = mod(kammer, 2.0) < 0.5 ? a : b;
	float metall = 0.0;
	if (design == 1) {          // Himmel mit Wolken
		f = mix(a, b, smoothstep(0.0, 1.0, UV.y));
		float w = min(min(kreis(p, vec2(-1.1, 0.05), 0.20), kreis(p, vec2(-0.85, 0.0), 0.27)), kreis(p, vec2(-0.58, 0.07), 0.18));
		w = min(w, min(kreis(p, vec2(0.75, -0.08), 0.17), min(kreis(p, vec2(0.98, -0.13), 0.24), kreis(p, vec2(1.22, -0.07), 0.16))));
		f = mix(f, vec3(1.0), smoothstep(0.02, -0.01, w));
	} else if (design == 2) {   // Wespe, Streifen quer
		f = mod(floor(UV.y * 6.0 + abs(p.x) * 0.8), 2.0) < 0.5 ? a : b;
	} else if (design == 3) {   // Pirat
		f = a;
		float s = min(kreis(p, vec2(0.0, -0.09), 0.27), kiste(p, vec2(0.0, 0.17), vec2(0.15, 0.10)));
		s = max(s, -min(kreis(p, vec2(-0.11, -0.06), 0.075), kreis(p, vec2(0.11, -0.06), 0.075)));
		s = max(s, -kiste(p, vec2(0.0, 0.055), vec2(0.022, 0.035)));
		s = max(s, -min(kiste(p, vec2(-0.05, 0.22), vec2(0.010, 0.05)), kiste(p, vec2(0.05, 0.22), vec2(0.010, 0.05))));
		vec2 q = vec2(abs(p.x) - 0.62, p.y);                                  // gekreuzte Knochen links und rechts
		vec2 k1 = vec2(q.x * 0.8 + q.y * 0.6, -q.x * 0.6 + q.y * 0.8);
		vec2 k2 = vec2(q.x * 0.8 - q.y * 0.6, q.x * 0.6 + q.y * 0.8);
		float kn = min(kiste(k1, vec2(0.0), vec2(0.24, 0.032)), kiste(k2, vec2(0.0), vec2(0.24, 0.032)));
		kn = min(kn, min(min(kreis(abs(k1), vec2(0.25, 0.035), 0.045), kreis(abs(k2), vec2(0.25, 0.035), 0.045)), 9.0));
		f = mix(f, b, smoothstep(0.012, -0.008, min(s, kn)));
		if (abs(abs(p.x) - 1.75) < 0.10) f = vec3(0.75, 0.05, 0.04);
	} else if (design == 4) {   // Regenbogen
		float h = kammer / 9.0;
		f = clamp(abs(fract(h + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
		f = mix(vec3(0.02), f * f, 0.95);
	} else if (design == 5) {   // Gold
		f = mix(a, b, 0.5 + 0.5 * sin(z * 6.2832 + UV.y * 5.0));
		metall = 0.65;
	}
	float naht = smoothstep(0.06, 0.0, min(fract(z), 1.0 - fract(z)));
	f *= 1.0 - 0.35 * naht;
	ALBEDO = f;
	METALLIC = metall;
	ROUGHNESS = mix(0.65, 0.30, metall);
	EMISSION = f * (sonne_farbe.rgb * 0.16 + metall * 0.75);
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
