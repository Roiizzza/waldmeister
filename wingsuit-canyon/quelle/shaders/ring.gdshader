shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Flammenkranz um die Ringe. UV.x läuft einmal rundherum (0 = oben), UV.y von innen (0) nach außen (1).
// art: 0 Feuer, 1 Blitze, 2 Kristallzacken, 3 Wirbel mit Funken
global uniform float fluss_zeit;
uniform sampler2D karte : filter_linear_mipmap, repeat_enable;
uniform int art = 0;
uniform vec3 kern : source_color = vec3(1.0, 0.95, 0.62);
uniform vec3 mitte : source_color = vec3(1.0, 0.45, 0.04);
uniform vec3 rand : source_color = vec3(0.75, 0.05, 0.0);
uniform float kraft = 1.0;     // 1 = nächster Ring, klein = wartet noch
uniform float blass = 1.0;     // Ausblenden der Druckwelle
const float REIF = 0.157;      // hier liegt der Ring selbst
float zu(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { VERTEX.z += UV.y * 0.7; }
void fragment() {
	float t = fluss_zeit;
	float a = UV.x;
	float h = (UV.y - REIF) / (1.0 - REIF);
	float oben = 0.5 + 0.5 * cos(a * TAU);
	float innen = smoothstep(-0.17, -0.02, h);
	float hitze = 0.0;
	float al = 0.0;
	if (art == 0) {
		float n = texture(karte, vec2(a * 4.0, UV.y * 0.42 - t * 0.50)).b * 0.62 + texture(karte, vec2(a * 9.0 + 0.3, UV.y * 0.8 - t * 0.95)).b * 0.38;
		n = clamp((n - 0.27) / 0.36, 0.0, 1.0);
		float lang = mix(0.42, 1.0, oben) * mix(0.34, 1.0, kraft);   // Flammen schlagen nach oben höher
		float f = n * 1.05 + 0.32 - max(h, 0.0) / lang;
		al = smoothstep(0.0, 0.28, f) * innen;
		hitze = clamp(f * 0.72 + (n - 0.5) * 0.35, 0.0, 1.0);
	} else if (art == 1) {
		float takt = floor(t * 15.0);
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float n = texture(karte, vec2(a * (5.0 + fi * 3.0) + zu(vec2(takt, fi)), fi * 0.37 + takt * 0.13)).b - 0.45;
			float d = abs(h - 0.05 - fi * 0.13 * kraft - n * (0.45 + fi * 0.5) * (0.35 + 0.65 * kraft));
			float an = i == 0 ? 1.0 : step(0.35, zu(vec2(floor(a * 7.0), takt + fi)));
			hitze = max(hitze, an * smoothstep(0.085, 0.0, d));
			al = max(al, an * smoothstep(0.20, 0.0, d) * (0.85 - fi * 0.15));
		}
		al = max(al, innen * smoothstep(0.55 * kraft + 0.1, 0.0, max(h, 0.0)) * 0.35);
	} else if (art == 2) {
		for (int i = 0; i < 2; i++) {
			float zahl = i == 0 ? 22.0 : 34.0;
			float q = a * zahl + float(i) * 0.5;
			float z = floor(mod(q, zahl));
			float f = fract(q);
			float lang = (0.25 + 0.75 * zu(vec2(z, float(i) + 3.0))) * mix(0.35, 0.95, kraft) * (i == 0 ? 1.0 : 0.6);
			float zacke = lang * (1.0 - abs(f - 0.5) * 2.0) - max(h, 0.0);
			float s = smoothstep(0.0, 0.03, zacke) * innen;
			float licht = (f < 0.5 ? 0.18 : 0.52) + 0.45 * smoothstep(0.12, 0.0, abs(fract(h * 0.7 - t * 0.55 + zu(vec2(z, 9.0))) - 0.5)) + 0.22 * smoothstep(0.25, 0.0, h);
			if (s > al) { al = s * 0.94; hitze = clamp(licht, 0.0, 1.0); }
		}
	} else {
		float w = a * 5.0 + h * 0.9 - t * 0.55;
		float n = texture(karte, vec2(a * 3.0 + h * 0.5 - t * 0.22, h * 0.35 + 0.2)).b;
		float band = smoothstep(0.30, 0.05, abs(fract(w) - 0.5) + h * 0.30 - (n - 0.42) * 0.7);
		float lang = mix(0.40, 1.0, kraft);
		al = band * smoothstep(lang, lang * 0.3, max(h, 0.0)) * innen;
		hitze = al * (1.0 - h * 0.7);
		vec2 g = vec2(a * 44.0 - t * 1.6, h * 5.0 - t * 0.35);   // Glühwürmchen
		vec2 c = floor(g);
		c.x = mod(c.x, 44.0);
		float punkt = smoothstep(0.34, 0.05, length(fract(g) - 0.5)) * step(0.72, zu(c)) * (0.55 + 0.45 * sin(t * 7.0 + zu(c + 4.0) * 40.0)) * smoothstep(lang + 0.1, 0.1, h);
		al = max(al, punkt * innen);
		hitze = max(hitze, punkt);
	}
	float glut = smoothstep(0.075, 0.02, abs(h)) * 0.95;   // glühender Reif
	al = max(al, glut);
	hitze = max(hitze, glut * mix(0.55, 1.0, kraft));
	vec3 f = mix(rand, mitte, smoothstep(0.05, 0.45, hitze));
	f = mix(f, kern, smoothstep(0.55, 1.0, hitze));
	ALBEDO = f * mix(1.0, art == 2 ? 1.0 : 1.35, smoothstep(0.35, 1.0, hitze)) * mix(0.85, 1.15, kraft);
	ALPHA = clamp(al * blass * smoothstep(1.0, 0.86, UV.y) * mix(0.8, 1.0, kraft), 0.0, 1.0);
}
