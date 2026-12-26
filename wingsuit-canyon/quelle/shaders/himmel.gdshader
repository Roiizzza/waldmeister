shader_type sky;
// Verlaufshimmel mit Sonne, Staubschleier und fernen Tafelbergen.
uniform vec3 oben : source_color;
uniform vec3 unten : source_color;
uniform vec3 schein : source_color;
uniform vec3 berg : source_color;
uniform vec3 sonne;
uniform float staub = 0.0;
uniform float berge = 1.0;
uniform float sterne = 0.0;
uniform sampler2D karte : filter_linear, repeat_enable;

float tafel(float w, float s) {
	// Tafelberge: breite Plateaus mit schrägen Flanken
	float n = 0.5 + 0.28 * sin(w * 5.0 * s + 0.6) + 0.22 * sin(w * 11.7 * s + 2.0) + 0.10 * sin(w * 29.0 * s);
	float st = 0.35 * smoothstep(0.30, 0.38, n) + 0.35 * smoothstep(0.55, 0.60, n) + 0.3 * smoothstep(0.78, 0.82, n);
	return st * 0.9 + 0.1 * n;
}
void sky() {
	vec3 d = EYEDIR;
	float h = max(d.y, 0.0);
	vec3 f = mix(unten, oben, pow(clamp(h * 1.5, 0.0, 1.0), 0.62));
	float c = max(dot(d, normalize(sonne)), 0.0);
	f += schein * (pow(c, 7.0) * 0.38 + pow(c, 60.0) * 0.6);
	// dünne Schleierwolken
	vec2 wv = d.xz / (h + 0.18);
	float wo = texture(karte, wv * vec2(0.05, 0.16) + vec2(0.1, 0.03)).b * 0.6 + texture(karte, wv * vec2(0.13, 0.31)).b * 0.4;
	f = mix(f, f * 0.6 + schein * 0.6, smoothstep(0.42, 0.75, wo) * 0.4 * smoothstep(0.03, 0.3, h) * (1.0 - staub));
	f += schein * smoothstep(0.99925, 0.9996, c) * 7.0 * (1.0 - staub * 0.6);
	if (sterne > 0.0) {
		vec3 z = floor(d * 90.0);
		float r = fract(sin(dot(z, vec3(12.99, 78.23, 37.72))) * 43758.5);
		f += vec3(0.8, 0.9, 1.0) * step(0.9965, r) * smoothstep(0.45, 0.1, length(fract(d * 90.0) - 0.5)) * sterne * smoothstep(0.05, 0.3, h);
	}
	float w = atan(d.x, -d.z);
	float m1 = (0.015 + tafel(w, 1.0) * 0.10) * berge - (1.0 - berge);
	float m2 = tafel(w + 2.0, 1.7) * 0.06 * berge - (1.0 - berge);
	vec3 fern = mix(berg, unten, 0.70 + 0.25 * staub);
	vec3 nah = mix(berg, unten, 0.50 + 0.42 * staub);
	f = mix(f, fern + schein * pow(c, 10.0) * 0.25, smoothstep(0.0015, -0.0015, d.y - m1));
	f = mix(f, nah + schein * pow(c, 10.0) * 0.18, smoothstep(0.0015, -0.0015, d.y - m2));
	COLOR = f;
}
