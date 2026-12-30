shader_type sky;
uniform sampler2D rauschen : repeat_enable, filter_linear_mipmap;
uniform vec3 zenit : source_color = vec3(0.1, 0.35, 0.75);
uniform vec3 horizont : source_color = vec3(0.7, 0.83, 0.95);
uniform vec3 wolke : source_color = vec3(1.0);
uniform float dichte = 0.4;
uniform float sterne = 0.0;
uniform float blitz = 0.0;
void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 c = mix(horizont, zenit, pow(h, 0.55));
	vec2 p = EYEDIR.xz / (abs(EYEDIR.y) + 0.22);
	float n = texture(rauschen, p * 0.13 + TIME * 0.004).r * 0.7 + texture(rauschen, p * 0.41 + TIME * 0.009).r * 0.3;
	float w = smoothstep(0.78 - dichte * 0.55, 0.92 - dichte * 0.35, n);
	c = mix(c, wolke * (0.75 + 0.35 * n), w * smoothstep(0.0, 0.12, EYEDIR.y));
	float s = step(0.9975, fract(sin(dot(floor(EYEDIR.xz * 260.0 / (abs(EYEDIR.y) + 0.4)), vec2(12.98, 78.23))) * 43758.5));
	c += vec3(s * sterne * (1.0 - w));
	if (LIGHT0_ENABLED) {
		float d = max(0.0, dot(EYEDIR, LIGHT0_DIRECTION));
		c += LIGHT0_COLOR * (smoothstep(0.9993, 0.9997, d) * 3.0 + pow(d, 24.0) * 0.18) * (1.0 - w * 0.8);
	}
	COLOR = c + vec3(blitz * 0.6);
}
