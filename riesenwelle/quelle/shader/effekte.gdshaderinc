// Gemeinsame Effekte für Meer und Lippe. Nach gemeinsam.gdshaderinc einbinden.
uniform float fein = 1.0; // 0 = Grafik „Schnell“

// Wasserkaustik: wandernde helle Lichtnetze
float kaustik(vec2 p, float zeit) {
	float a = texture(rauschen, p * 0.11 + vec2(zeit * 0.035, zeit * 0.022)).r;
	float b = texture(rauschen, p * 0.14 - vec2(zeit * 0.028, -zeit * 0.031)).r;
	return pow(clamp(1.0 - abs(a - b) * 5.0, 0.0, 1.0), 6.0);
}

// Dunst wie Volumennebel: liegt flach über dem Wasser, leuchtet zur Sonne hin warm
vec3 dunst(vec3 farbe, vec3 welt, vec3 kamera, float zeit) {
	vec3 weg = welt - kamera;
	float d = length(weg);
	vec3 richtung = normalize(vec3(weg.x, max(weg.y, 0.0) * 0.2 + 0.006 * d, weg.z));
	float schwaden = texture(rauschen, welt.xz * 0.004 + vec2(zeit * 0.006, 0.0)).r;
	float tief = exp(-max(welt.y, 0.0) * 0.09);
	float menge = 1.0 - exp(-max(d - 45.0, 0.0) * (0.0022 + 0.0042 * schwaden * tief));
	menge = max(menge, smoothstep(200.0, 620.0, d));
	return mix(farbe, himmel(richtung, zeit), menge);
}
