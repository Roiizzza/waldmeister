shader_type spatial;
render_mode cull_disabled;
uniform vec4 farbe : source_color = vec4(1.0);
uniform vec4 farbe2 : source_color = vec4(1.0);
uniform float t = 1.0;       // wie weit der Faden schon gespannt ist
uniform float bogen = 0.0;   // Wurfbogen beim Spannen
uniform float sack = 0.12;   // Durchhang
uniform float laenge = 3.0;
uniform vec4 last = vec4(-9.0, 0.0, -9.0, 0.0); // Orte und Stärke der Figuren
varying float u;
void vertex() {
	u = UV.x;
	float d = sack * 4.0 * u * (1.0 - u);
	float fest = smoothstep(0.0, 0.12, u) * smoothstep(1.0, 0.88, u);
	d += last.y * exp(-pow((u - last.x) * laenge / 0.75, 2.0)) * fest;
	d += last.w * exp(-pow((u - last.z) * laenge / 0.75, 2.0)) * fest;
	VERTEX.y += bogen * sin(3.14159 * u) * 0.9 - d + sin(TIME * 2.4 + u * 7.0) * 0.018 * fest;
	VERTEX.z += sin(TIME * 1.7 + u * 5.0) * 0.02 * fest;
}
void fragment() {
	if (u > t) discard;
	float s = sin(UV2.x * 42.0 + UV.y * 6.28318) * 0.5 + 0.5;
	ALBEDO = mix(farbe2.rgb, farbe.rgb, smoothstep(0.15, 0.7, s));
	ROUGHNESS = 0.8;
	SPECULAR = 0.15;
}
