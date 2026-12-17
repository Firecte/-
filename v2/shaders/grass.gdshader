shader_type spatial;
// 여러 잎이 한 포기로 흔들리고, 바람이 지나가는 방향을 따라 빛이 변한다.
render_mode cull_disabled;

varying float light;
varying vec3 tint;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float t = TIME * 1.72 + origin.x * 0.35 + origin.z * 0.29;
	float gust = 0.5 + 0.5 * sin(dot(origin.xz, vec2(0.51, 0.18)) + TIME * 2.2);
	VERTEX.xz += (0.46 + gust) * VERTEX.y * VERTEX.y * vec2(sin(t) * 0.26, cos(t * 0.8) * 0.15);
	light = 0.8 + 0.27 * gust + 0.15 * UV.x;
	tint = COLOR.rgb;
}

void fragment() {
	ALBEDO = mix(vec3(0.08, 0.115, 0.036), vec3(0.7, 0.84, 0.48), UV.y) * tint * light;
	ROUGHNESS = 0.93;
	BACKLIGHT = ALBEDO * 0.48;
}
