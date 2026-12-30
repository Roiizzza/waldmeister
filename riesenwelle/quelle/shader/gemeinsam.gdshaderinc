// Himmel, Wellenform und Dünung – Gegenstück zu scripts/welle.gd
uniform vec3 sonne = vec3(0.4, 0.25, -0.88);
uniform vec3 horizont : source_color = vec3(0.75, 0.86, 0.95);
uniform vec3 zenit : source_color = vec3(0.1, 0.35, 0.72);
uniform vec3 sonnenfarbe : source_color = vec3(1.0, 0.92, 0.75);
uniform vec3 wolkenfarbe : source_color = vec3(1.0);
uniform float wolkendichte = 0.45;
uniform float blitzlicht = 0.0;
uniform sampler2D rauschen : repeat_enable, filter_linear_mipmap;

vec3 himmel(vec3 d, float zeit) {
	float h = clamp(d.y, 0.0, 1.0);
	vec3 f = mix(horizont, zenit, pow(h, 0.55));
	float s = max(dot(d, normalize(sonne)), 0.0);
	f += sonnenfarbe * (pow(s, 900.0) * 6.0 + pow(s, 60.0) * 0.22 + pow(s, 6.0) * 0.06);
	if (d.y > 0.0) {
		vec2 uv = d.xz / (d.y + 0.18) * 0.16 + vec2(zeit * 0.004, 0.0);
		float w = texture(rauschen, uv).r * 0.65 + texture(rauschen, uv * 2.7).r * 0.35;
		float m = smoothstep(1.0 - wolkendichte - 0.12, 1.0 - wolkendichte + 0.2, w) * smoothstep(0.0, 0.16, d.y);
		vec3 wf = mix(wolkenfarbe * 0.62, wolkenfarbe, smoothstep(0.45, 0.8, w)) + sonnenfarbe * pow(s, 8.0) * 0.35;
		f = mix(f, wf, m * 0.92);
	}
	return f + vec3(0.6, 0.65, 0.8) * blitzlicht;
}

uniform float hoehe = 5.0;
uniform float xp = 0.0;
uniform float uhr = 0.0;
uniform float tempo = 8.0;
uniform float duenung = 0.4;

// pow() mit negativer Basis ist undefiniert und reißt Löcher ins Wasser
float quad(float a) { return a * a; }
float brechen(float rx) { return smoothstep(-7.0, 3.0, -rx); }
float weiss(float rx) { return smoothstep(5.0, 18.0, -rx); }
float schulter(float rx) { return smoothstep(18.0, 50.0, rx); }
float hoehe_bei(float x) {
	float rx = x - xp;
	return hoehe * (1.0 + 0.09 * sin(x * 0.047) + 0.05 * sin(x * 0.113 + 1.3)) * (1.0 - 0.55 * weiss(rx)) * (1.0 - 0.45 * schulter(rx));
}
float welle(float x, float ab) {
	float h = hoehe_bei(x);
	float w = weiss(x - xp);
	float p;
	if (ab >= 0.0) {
		p = h * exp(-pow(ab / (h * (1.45 - 0.55 * brechen(x - xp))), 1.7));
	} else {
		float q = -ab / (h * 2.6);
		p = h * exp(-q * q);
	}
	float r = (ab - hoehe * 0.9) / (hoehe * 0.45);
	return p + w * hoehe * 0.2 * exp(-r * r);
}
float duenung_bei(float x, float ab) {
	// Tiefwasserwellen: omega = sqrt(g * k)
	vec4 w[4] = vec4[4](vec4(0.93, 0.37, 23.0, 0.45), vec4(-0.45, 0.89, 13.0, 0.28), vec4(0.2, -0.98, 7.5, 0.17), vec4(-0.8, -0.6, 4.3, 0.1));
	float z = ab + uhr * tempo;
	float sum = 0.0;
	for (int i = 0; i < 4; i++) {
		float k = 6.2831853 / w[i].z;
		sum += w[i].w * sin(k * (w[i].x * x + w[i].y * z) - sqrt(9.81 * k) * uhr);
	}
	float n = ab / (hoehe * 2.0);
	return sum * duenung * (1.0 - 0.75 * exp(-n * n));
}
float flaeche(float x, float ab) { return welle(x, ab) + duenung_bei(x, ab); }
