shader_type spatial;
render_mode cull_disabled;
global uniform float fluss_zeit;
global uniform float wasser_y;
global uniform vec4 sonne_farbe : source_color;
uniform float gruen = 0.0;
varying float ho;
varying vec3 ton;
void vertex() {
	ho = UV.y;
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	VERTEX.x += sin(fluss_zeit * 2.0 + w.z) * 0.06 * ho;
	ton = mix(mix(vec3(0.20, 0.25, 0.09), vec3(0.42, 0.38, 0.17), fract(w.z * 7.31)), mix(vec3(0.06, 0.20, 0.03), vec3(0.16, 0.34, 0.06), fract(w.z * 7.31)), gruen);
}
void fragment() {
	ALBEDO = ton * (0.35 + 0.85 * ho);
	EMISSION = sonne_farbe.rgb * ton * ho * 0.25;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
