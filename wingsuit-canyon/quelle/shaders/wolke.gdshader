shader_type spatial;
render_mode unshaded, shadows_disabled;
// Wolkenmeer unter den Himmelsinseln
global uniform float fluss_zeit;
global uniform vec3 sonne_richtung;
global uniform vec4 sonne_farbe : source_color;
uniform sampler2D karte : filter_linear_mipmap, repeat_enable;
uniform vec3 hell : source_color = vec3(1.0, 0.97, 0.93);
uniform vec3 dunkel : source_color = vec3(0.40, 0.56, 0.82);
varying vec3 wp;
float hoehe(vec2 p) {
	p += vec2(fluss_zeit * 0.6, fluss_zeit * 0.3);
	return sin(p.x * 0.055 + sin(p.y * 0.031) * 1.7) * 1.6 + sin(p.y * 0.071 + p.x * 0.023) * 1.4 + sin(p.x * 0.16 - p.y * 0.11) * 0.7;
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += hoehe(wp.xz);
}
void fragment() {
	vec2 p = wp.xz;
	float t = fluss_zeit;
	float a = texture(karte, p * 0.011 + vec2(t * 0.002)).b * 0.6 + texture(karte, p * 0.037 - vec2(t * 0.004, 0.0)).b * 0.4;
	float licht = (hoehe(p + sonne_richtung.xz * 5.0) - hoehe(p)) * -0.26 + a * 1.5 - 0.30;
	ALBEDO = mix(dunkel, hell * mix(vec3(1.0), sonne_farbe.rgb, 0.35), clamp(licht, 0.0, 1.0));
}
