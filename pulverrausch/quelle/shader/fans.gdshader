shader_type spatial;
// Zuschauer hüpfen und jubeln
void vertex() {
	float takt = TIME * 6.0 + float(INSTANCE_ID) * 1.7;
	VERTEX.y += max(0.0, sin(takt)) * 0.18;
}
void fragment() {
	ALBEDO = COLOR.rgb * 0.8;
	ROUGHNESS = 0.8;
}
