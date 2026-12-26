// Dieselbe Formel steht in scripts/fluss.gd (welle), damit das Floß auf den Wellen sitzt.
global uniform float fluss_zeit;
// Höhe des Wasserspiegels, wie Fluss.pegel()
float pegel(float s) {
	float q = (s - 240.0) / 210.0;
	if (q < 0.0) return 0.0;
	return -4.4 * (floor(q) + smoothstep(0.0, 3.5 / 210.0, fract(q)));
}
// 1 auf der fallenden Kante, danach auslaufender Kessel
float sturz(float s) {
	float q = (s - 240.0) / 210.0;
	if (q < -0.02) return 0.0;
	float m = (fract(q + 0.02) - 0.02) * 210.0;
	return smoothstep(-1.6, 0.0, m) * smoothstep(17.0, 4.0, m);
}
float welle(vec2 xz, float wild) {
	float s = -xz.y;
	float a = sin(s * 0.9 + xz.x * 0.5 - fluss_zeit * 2.2) * 0.5 + sin(s * 0.53 - xz.x * 0.8 - fluss_zeit * 1.5) * 0.5;
	return a * (0.08 + 0.58 * wild);
}
