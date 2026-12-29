shader_type sky;
uniform vec3 sonne = vec3(0.3, 0.3, -0.9);
uniform vec3 horizont : source_color = vec3(0.86, 0.58, 0.42);
uniform vec3 mittel : source_color = vec3(0.46, 0.58, 0.80);
uniform vec3 zenit : source_color = vec3(0.16, 0.34, 0.64);
uniform vec3 glut : source_color = vec3(1.0, 0.80, 0.50);
uniform float polarlicht = 0.0;
uniform sampler2D wolken : repeat_enable, filter_linear_mipmap;

void sky() {
	vec3 d = EYEDIR;
	float y = clamp(d.y, 0.0, 1.0);
	vec3 f = mix(horizont, mittel, smoothstep(0.0, 0.16, y));
	f = mix(f, zenit, smoothstep(0.14, 0.75, y));
	float s = max(dot(d, sonne), 0.0);
	f += glut * vec3(1.0, 0.7, 0.55) * pow(s, 6.0) * 0.18;
	f += glut * pow(s, 90.0) * 0.45;
	f += vec3(1.0, 0.93, 0.75) * smoothstep(0.9994, 0.9998, s) * 6.0;
	if (d.y > 0.0) {
		vec2 uv = d.xz / (d.y + 0.22) * 0.23 + vec2(TIME * 0.0015, 0.0);
		float w = texture(wolken, uv * vec2(1.0, 2.1)).r * 0.75 + texture(wolken, uv * 3.7).r * 0.25;
		w = smoothstep(0.48, 0.78, w) * smoothstep(0.02, 0.18, d.y);
		vec3 wf = mix(mittel * 1.1, mix(vec3(1.0), glut, 0.8), pow(s, 2.0) * 0.8 + 0.2);
		f = mix(f, wf, w * 0.85);
	} else {
		f = mix(f, vec3(0.10, 0.17, 0.22), clamp(-d.y * 12.0, 0.0, 1.0));
	}
	if (polarlicht > 0.0 && d.y > 0.03) {
		float a = atan(d.x, -d.z);
		float welle = texture(wolken, vec2(a * 0.35 + TIME * 0.006, d.y * 0.15)).r;
		float band = exp(-pow((d.y - 0.22 - welle * 0.3) * 9.0, 2.0));
		float strahl = 0.5 + 0.5 * sin(a * 38.0 + welle * 14.0 + TIME * 0.7);
		f += mix(vec3(0.1, 1.0, 0.55), vec3(0.5, 0.25, 1.0), smoothstep(0.2, 0.5, d.y)) * band * (0.25 + strahl * 0.45) * polarlicht;
	}
	COLOR = f;
}
