shader_type spatial;
render_mode specular_schlick_ggx, cull_back;

uniform float zeit = 0.0;
uniform sampler2D wellen_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D spiegel : source_color, filter_linear, repeat_disable;
uniform float spiegel_an = 1.0;
uniform vec3 sonne = vec3(0.3, 0.3, -0.9);
uniform vec3 tief : source_color = vec3(0.01, 0.09, 0.13);
uniform vec3 flach : source_color = vec3(0.03, 0.30, 0.30);
uniform vec3 himmel : source_color = vec3(0.55, 0.66, 0.82);

varying vec3 welt;
varying float hoehe;
varying vec2 steigung;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = 0.0;
	vec2 st = vec2(0.0);
	// dieselben Wellen wie Strecke.welle()
	vec2 d[3] = {vec2(0.8, 0.6), vec2(-0.5, 0.86), vec2(0.96, -0.28)};
	float k[3] = {0.22, 0.41, 0.87};
	float f[3] = {1.5, 2.0, 2.9};
	float a[3] = {0.20, 0.10, 0.045};
	for (int i = 0; i < 3; i++) {
		float p = dot(w.xz, d[i]) * k[i] + zeit * f[i];
		h += a[i] * sin(p);
		st += d[i] * k[i] * a[i] * cos(p);
	}
	VERTEX.y += h;
	welt = vec3(w.x, h, w.z);
	hoehe = h;
	steigung = st;
}

void fragment() {
	vec3 n1 = texture(wellen_normal, welt.xz * 0.085 + vec2(zeit * 0.021, zeit * 0.013)).xyz * 2.0 - 1.0;
	vec3 n2 = texture(wellen_normal, welt.xz * 0.23 + vec2(-zeit * 0.035, zeit * 0.027)).xyz * 2.0 - 1.0;
	float weit = length(VERTEX);
	float fein = 1.0 - smoothstep(40.0, 220.0, weit);
	vec2 kraeuseln = (n1.xy * 0.55 + n2.xy * 0.35) * (0.25 + 0.75 * fein);
	vec3 n = normalize(vec3(-steigung.x - kraeuseln.x * 0.45, 1.0, -steigung.y + kraeuseln.y * 0.45));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 blick = normalize(CAMERA_POSITION_WORLD - welt);
	float fresnel = 0.03 + 0.97 * pow(1.0 - clamp(dot(n, blick), 0.0, 1.0), 4.0);
	// Streulicht: Wellenkämme leuchten gegen die Sonne
	float durch = clamp(hoehe * 2.2 + 0.35, 0.0, 1.0) * pow(clamp(dot(-blick, sonne) * 0.5 + 0.5, 0.0, 1.0), 2.0);
	vec3 farbe = mix(tief, flach, durch);
	vec3 r = reflect(-blick, n);
	vec3 bild = mix(vec3(0.66, 0.55, 0.52), himmel, clamp(r.y * 3.0, 0.0, 1.0));
	if (spiegel_an > 0.5) {
		vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + kraeuseln * 0.035 + steigung * 0.03;
		bild = texture(spiegel, clamp(uv, vec2(0.002), vec2(0.998))).rgb;
	}
	float schaum = smoothstep(0.24, 0.33, hoehe + (n2.x + n1.y) * 0.07) * fein;
	ALBEDO = mix(farbe * (1.0 - fresnel), vec3(0.85), schaum * 0.45);
	EMISSION = bild * clamp(fresnel * 1.1 + 0.04, 0.0, 0.72) + flach * durch * 0.12;
	ROUGHNESS = mix(0.07, 0.6, schaum);
	SPECULAR = 0.5;
	METALLIC = 0.0;
}
