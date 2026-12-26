// Dieselbe Formel steht in scripts/fluss.gd (welle), damit das Floß auf den Wellen sitzt.
global uniform float fluss_zeit;
global uniform float gefaelle;
// Höhe des Wasserspiegels, wie Fluss.pegel(): Becken, dazwischen hohe Wasserfälle
float pegel(float s) {
	float q = s / 110.0;
	return -110.0 * gefaelle * (floor(q) + smoothstep(0.0, 7.0 / 110.0, fract(q)));
}
float sturz(float s) {
	float m = (fract(s / 110.0 + 0.03) - 0.03) * 110.0;
	return smoothstep(-2.5, 0.0, m) * smoothstep(42.0, 9.0, m) * smoothstep(0.02, 0.12, gefaelle);
}
float welle(vec2 xz, float wild) {
	float s = -xz.y;
	float a = sin(s * 0.9 + xz.x * 0.5 - fluss_zeit * 2.2) * 0.5 + sin(s * 0.53 - xz.x * 0.8 - fluss_zeit * 1.5) * 0.5;
	return a * (0.08 + 0.58 * wild);
}
