shader_type canvas_item;
// Bildnachbearbeitung: Tempo-Unschärfe, Sonnenstrahlen, Farbstimmung
uniform sampler2D schirm : hint_screen_texture, filter_linear;
uniform float tempo = 0.0;
uniform vec2 sonne_uv = vec2(0.5, 0.2);
uniform float strahlen = 0.0;
uniform float wasser = 0.0;

uniform float linien = 0.0;
uniform float blitz = 0.0;
uniform float frost = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 weg = uv - vec2(0.5, 0.52);
	float rand_ = smoothstep(0.12, 0.62, length(weg));
	vec3 f = texture(schirm, uv).rgb;
	float m = tempo * rand_ * 0.055;
	if (m > 0.001) {
		for (int i = 1; i < 7; i++) {
			f += texture(schirm, uv - weg * m * float(i) / 6.0).rgb;
		}
		f /= 7.0;
	}
	if (strahlen > 0.01) {
		vec2 schritt = (sonne_uv - uv) / 18.0;
		vec2 p = uv;
		float licht = 0.0;
		float g = 1.0;
		for (int i = 0; i < 18; i++) {
			p += schritt;
			vec3 c = texture(schirm, p).rgb;
			licht += max(dot(c, vec3(0.33)) - 0.72, 0.0) * g;
			g *= 0.91;
		}
		f += vec3(1.0, 0.72, 0.42) * licht * 0.22 * strahlen;
	}
	float l = dot(f, vec3(0.299, 0.587, 0.114));
	f = mix(vec3(l), f, 1.2);
	f *= mix(vec3(0.90, 1.00, 1.10), vec3(1.08, 1.00, 0.90), smoothstep(0.15, 0.85, l));
	f = clamp(f, 0.0, 1.0);
	f = mix(f, f * f * (3.0 - 2.0 * f), 0.35);
	f *= 1.0 - 0.32 * smoothstep(0.35, 0.85, length(weg));
	f = mix(f, vec3(0.02, 0.22, 0.28), wasser * 0.6);
	COLOR = vec4(f, 1.0);
	// Tempostreifen, Sturz-Blitz und Frost am Rand
	vec2 mm = SCREEN_UV - vec2(0.5, 0.52);
	float rand = smoothstep(0.22, 0.62, length(mm * vec2(1.0, 1.15)));
	float w = atan(mm.y, mm.x) * 34.0;
	float zelle = floor(w);
	float zufall = fract(sin(zelle * 91.7 + floor(TIME * 18.0) * 37.1) * 4375.5);
	float strich = step(0.78, zufall) * smoothstep(0.5, 0.1, abs(fract(w) - 0.5));
	COLOR.rgb += vec3(0.85, 0.93, 1.0) * strich * rand * linien * 0.38;
	COLOR.rgb = mix(COLOR.rgb, vec3(0.95, 0.1, 0.12), blitz * rand * 0.8);
	COLOR.rgb = mix(COLOR.rgb, vec3(0.82, 0.92, 1.0), frost * rand * (0.6 + 0.4 * zufall));
}
