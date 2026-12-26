// Dieselbe Formel steht in scripts/kurs.gd (welle), damit das Kajak auf den Wellen sitzt.
global uniform float fluss_zeit;
float welle(vec2 xz, float wild) {
	float s = -xz.y;
	float a = sin(s * 0.9 + xz.x * 0.5 - fluss_zeit * 2.2) * 0.5 + sin(s * 0.53 - xz.x * 0.8 - fluss_zeit * 1.5) * 0.5;
	return a * (0.08 + 0.58 * wild);
}
