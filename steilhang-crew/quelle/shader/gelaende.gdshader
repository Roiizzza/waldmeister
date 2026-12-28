shader_type spatial;
uniform sampler2D boden : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D boden_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D gras : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fels : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D fels_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float naesse = 0.0;
uniform float schlamm = 0.0;
varying vec3 welt;
varying vec3 wn;

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}

void fragment() {
	float steil = 1.0 - clamp(wn.y, 0.0, 1.0);
	vec2 uv = steil > 0.45 ? vec2(welt.x + welt.z, welt.y * 1.6) : welt.xz;
	float grob = texture(boden, welt.xz * 0.013).r * 3.0;
	float fein = texture(fels, welt.xz * 0.05).r;
	vec3 erde = texture(boden, uv * 0.19).rgb;
	vec3 wiese = texture(gras, uv * 0.16).rgb * 1.15;
	vec3 stein = texture(fels, uv * 0.11).rgb;
	float g = smoothstep(0.78, 1.12, grob + (fein - 0.3) * 0.9);
	float s = smoothstep(0.24, 0.46, steil + (fein - 0.3) * 0.35);
	vec3 f = mix(erde, wiese, g);
	f = mix(f, stein, s);
	// unter Wasser nur Schlamm
	f = mix(f, erde * vec3(0.45, 0.42, 0.3), (1.0 - smoothstep(-2.5, -0.6, welt.y)) * step(0.5, schlamm));
	// grosse Helligkeitsflecken gegen sichtbare Wiederholung
	float fleck = 0.75 + 0.8 * texture(fels, welt.xz * 0.0063).r;
	// COLOR.r = vorberechnete Verschattung (in Mulden)
	ALBEDO = f * fleck * COLOR.r * (0.72 - naesse * 0.22);
	ROUGHNESS = mix(0.95, 0.4, naesse * (1.0 - g));
	SPECULAR = 0.15 + naesse * 0.25;
	NORMAL_MAP = mix(texture(boden_n, uv * 0.19).rgb, texture(fels_n, uv * 0.11).rgb, s);
	NORMAL_MAP_DEPTH = 1.0;
}
