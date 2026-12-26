shader_type spatial;
render_mode specular_schlick_ggx;
// Fluss: ebene Spiegelung, Fresnel, Kaustik auf dem Grund, Schaum in Stromschnellen.
#include "wellen.gdshaderinc"
global uniform vec3 sonne_richtung;
global uniform vec4 sonne_farbe : source_color;
uniform sampler2D karte : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand : filter_linear_mipmap, repeat_enable;
uniform sampler2D spiegel : source_color, filter_linear, repeat_disable;
uniform float spiegel_an = 1.0;
uniform bool leicht = false;
uniform vec3 himmel : source_color = vec3(0.7, 0.8, 0.9);
uniform vec3 tief : source_color = vec3(0.02, 0.17, 0.16);
uniform vec3 mittel : source_color = vec3(0.07, 0.36, 0.31);
uniform vec3 grund_a : source_color = vec3(0.620, 0.485, 0.368);
uniform vec3 grund_b : source_color = vec3(0.832, 0.701, 0.557);
varying vec3 wp;
varying float wild;
varying float ufer;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wild = COLOR.r;
	ufer = COLOR.g; // 0 Mitte, 1 Ufer
	VERTEX.y += welle(wp.xz, wild) * (1.0 - ufer * 0.8);
	wp.y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float t = fluss_zeit;
	vec2 p = wp.xz;
	vec2 fl = vec2(0.0, t * (1.0 + wild));
	vec4 a = texture(karte, p * vec2(0.13, 0.085) + fl * 0.16);
	vec4 b = texture(karte, p.yx * vec2(0.21, 0.27) + vec2(t * 0.23, t * 0.03));
	vec4 c = texture(karte, p * 0.031 + fl * 0.035);
	vec2 nn = (a.rg - 0.5) * 1.3 + (b.gr - 0.5) * 0.8 + (c.rg - 0.5) * 0.9;
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float dist = length(CAMERA_POSITION_WORLD - wp);
	nn *= (0.55 + 1.1 * wild) * mix(1.0, 0.3, smoothstep(15.0, 110.0, dist));
	vec3 n = normalize(vec3(nn.x, 1.0, nn.y));

	// Grund: Brechung verschiebt Kies und Kaustik mit der Tiefe
	float tiefe = mix(2.6, 0.02, smoothstep(0.35, 1.0, ufer + (c.b - 0.5) * 0.25));
	vec2 gp = p - v.xz / max(v.y, 0.25) * tiefe * 0.6 + nn * tiefe * 0.5;
	vec4 g = texture(sand, gp * 0.13);
	vec3 grund = mix(grund_a, grund_b, g.b) * (0.6 + 0.5 * g.a);
	float k1 = texture(karte, gp * 0.17 + vec2(t * 0.021, t * 0.05)).a;
	float k2 = leicht ? k1 : texture(karte, gp * 0.14 - vec2(t * 0.034, -t * 0.03)).a;
	float kaustik = min(k1, k2) * 1.6 + k1 * k2;
	grund += grund * kaustik * sonne_farbe.rgb * 1.5 * smoothstep(0.02, 0.5, tiefe) * (1.0 - wild);
	float sicht = exp(-tiefe * 1.15);
	vec3 koerper = mix(mix(tief, mittel, 0.35 + 0.5 * c.b), grund, sicht);

	// Spiegelbild
	vec2 suv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + nn * vec2(0.045, 0.07);
	vec3 r = mix(himmel, texture(spiegel, clamp(suv, vec2(0.002), vec2(0.998))).rgb, spiegel_an);
	float fres = 0.04 + 0.96 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 4.0);
	fres = clamp(fres * 1.15, 0.0, 0.88);

	// Schaum
	float muster = a.b * 0.55 + b.b * 0.45;
	float kamm = welle(p, wild) / 0.66;
	float schaum = smoothstep(0.55, 0.85, muster + wild * 0.36 + kamm * 0.38 - 0.19) * smoothstep(0.05, 0.4, wild);
	schaum = max(schaum, smoothstep(0.80, 1.02, ufer + (muster - 0.5) * 0.35 + sin(t * 1.3 + p.y * 0.6) * 0.03) * smoothstep(0.35, 0.6, b.b) * 0.8);

	// Wasserfall: senkrechte Schlieren auf der Kante, brodelnder Kessel darunter
	float st = sturz(-p.y);
	float steil = clamp((pegel(-p.y + 0.4) - pegel(-p.y - 0.4)) * -1.2, 0.0, 1.0);
	float faden = steil < 0.01 ? 0.0 : texture(karte, vec2(p.x * 0.45, wp.y * 0.03 + t * 0.9)).b * 0.6 + texture(karte, vec2(p.x * 1.1, wp.y * 0.055 + t * 1.4)).b * 0.4;
	schaum = max(schaum, st * smoothstep(0.62 - st * 0.45, 0.80 - st * 0.35, muster + 0.08));
	schaum = mix(schaum, smoothstep(0.22, 0.55, faden), steil);

	// Sonnenglitzern
	vec3 h = normalize(v + sonne_richtung);
	vec3 ng = normalize(vec3(nn.x * 1.5, 1.0, nn.y * 1.5));
	float glanz = smoothstep(4.0, 16.0, dist) * pow(clamp(dot(ng, h), 0.0, 1.0), 520.0);

	ALBEDO = mix(koerper * (1.0 - fres), vec3(0.93, 0.92, 0.88), schaum);
	EMISSION = (koerper * mix(vec3(0.16), himmel * 0.45, 0.6) * (1.0 - fres) + r * fres + sonne_farbe.rgb * glanz * 3.2) * (1.0 - schaum);
	ROUGHNESS = 0.9;
	SPECULAR = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
