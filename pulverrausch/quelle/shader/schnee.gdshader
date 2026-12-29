shader_type spatial;
uniform sampler2D korn : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 licht_farbe : source_color = vec3(0.93, 0.95, 1.0);
uniform vec3 schatten_farbe : source_color = vec3(0.55, 0.66, 0.9);
varying vec3 welt;
varying vec4 art;   // r: Mulde, g: Blankeis, b: Piste, a: Markierung

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	art = COLOR;
}

void fragment() {
	float grob = texture(korn, welt.xz * 0.021).r;
	float fein = texture(korn, welt.xz * 0.37).r;
	vec3 f = mix(schatten_farbe, licht_farbe, clamp(art.r * 1.1 - 0.15 + grob * 0.35, 0.0, 1.0));
	// Pistenraupen-Rillen
	float rille = sin(welt.x * 22.0) * 0.5 + 0.5;
	float nah = 1.0 - smoothstep(10.0, 45.0, length(VERTEX));
	f *= 1.0 - 0.07 * rille * art.b * nah;
	// Glitzern
	float funke = step(0.82, texture(korn, welt.xz * 1.9).r * texture(korn, welt.xz * 2.7 + VIEW.xy * 0.6).r * 1.55);
	f += funke * 0.55 * nah;
	vec3 eis = mix(vec3(0.16, 0.42, 0.6), vec3(0.55, 0.8, 0.9), fein);
	f = mix(f, eis, art.g);
	f = mix(f, vec3(0.95, 0.12, 0.12), art.a);
	// Gletscherspalte: tiefblaues Eis, nach unten fast schwarz
	float tiefe = art.g * (1.0 - smoothstep(0.0, 0.5, art.r));
	f = mix(f, vec3(0.015, 0.09, 0.22), tiefe * 0.92);
	ALBEDO = f * 0.86;
	ROUGHNESS = mix(mix(0.72, 0.08, art.g), 1.0, tiefe);
	SPECULAR = (0.35 + art.g * 0.5) * (1.0 - tiefe);
	NORMAL_MAP = texture(relief, welt.xz * 0.16).rgb;
	NORMAL_MAP_DEPTH = mix(0.55, 0.15, art.g);
	RIM = 0.25;
	RIM_TINT = 0.3;
}
