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

// Surfer als Kugeln (xyz = Ort, w = Radius): für Schatten und Spiegelbild im Wasser
uniform vec4 figur[5];
uniform vec3 brett_ort;
uniform float kontakt = 1.0;

// Wie stark trifft ein Strahl von p in Richtung d auf den Surfer?
float verdeckt(vec3 p, vec3 d, float weich) {
	float v = 0.0;
	for (int i = 0; i < 5; i++) {
		vec3 c = figur[i].xyz - p;
		float t = max(dot(c, d), 0.0);
		float ab_ = length(c - d * t);
		float rand_ = figur[i].w + t * weich;
		v = max(v, (1.0 - smoothstep(figur[i].w * 0.5, rand_ + 0.12, ab_)) * step(0.05, t) / (1.0 + t * 0.06));
	}
	return v;
}
