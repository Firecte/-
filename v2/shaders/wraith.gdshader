shader_type spatial;
// 서리귀. 가장자리만 푸르게 빛나는 반투명한 형체가 아래로 갈수록 흩어진다.
render_mode blend_add, unshaded, depth_draw_never, cull_back, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.55, 0.8, 1.0);
uniform float fade = 1.0;
uniform float height = 2.0;

void vertex() {
	float wob = sin(TIME * 2.3 + VERTEX.y * 3.0) * 0.06 * (1.0 - VERTEX.y / height);
	VERTEX.x += wob;
	VERTEX.z += cos(TIME * 1.9 + VERTEX.y * 2.0) * 0.05;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float base = smoothstep(0.0, 0.8, UV.y < 0.5 ? 1.0 : 1.0);
	float flicker = 0.75 + 0.25 * sin(TIME * 7.0 + FRAGCOORD.y * 0.05);
	ALBEDO = tint * (0.12 + rim * 1.4) * fade * flicker * base;
}
