shader_type spatial;
// 서리귀. 가장자리만 푸르게 빛나는 반투명한 형체가 아래로 갈수록 해진 옷자락처럼 흩어진다.
render_mode blend_add, unshaded, depth_draw_never, cull_back, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.55, 0.8, 1.0);
uniform float fade = 1.0;
uniform float height = 2.0;
// 1이면 아래 끝을 해진 자락처럼 흩뜨린다.
uniform float tatter = 1.0;

varying float drift;

void vertex() {
	float low = clamp(0.5 - VERTEX.y / height, 0.0, 1.0);
	float wob = sin(TIME * 2.3 + VERTEX.y * 3.0) * 0.06 * low;
	VERTEX.x += wob + sin(TIME * 3.1 + VERTEX.z * 6.0) * 0.05 * low * low;
	VERTEX.z += cos(TIME * 1.9 + VERTEX.y * 2.0) * 0.05 * low;
	drift = low;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	// 옷자락 끝: 세로 줄무늬 잡음으로 아래쪽 경계를 들쭉날쭉하게 만든다.
	// 원기둥 옆면의 UV.y는 0(위)~0.5(아래)이므로 두 배로 편다.
	float v = UV.y * 2.0;
	float strands = 0.5 + 0.25 * sin(UV.x * 37.0 + TIME * 1.7) + 0.25 * sin(UV.x * 83.0 - TIME * 2.3);
	float edge = 0.62 + 0.3 * strands;
	float hem = mix(1.0, 1.0 - smoothstep(edge - 0.22, edge, v), tatter);
	float flicker = 0.8 + 0.2 * sin(TIME * 7.0 + FRAGCOORD.y * 0.05);
	vec3 col = tint * (0.1 + rim * 1.3) + vec3(0.05, 0.08, 0.12) * drift;
	ALBEDO = col * fade * flicker * hem;
}
