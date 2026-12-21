shader_type spatial;
// 2.19: 땅에 떨어진 물건의 테두리만 반짝이게 한다(겉껍질을 살짝 부풀려 뒷면만 그린다).
// 물건 가운데(center)에서 바깥쪽으로 밀어 모서리가 끊기지 않게 하고,
// 멀리서도 테두리 굵기가 비슷하게 보이도록 거리만큼 굵게 한다.
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 glow_color : source_color = vec3(1.0, 0.8, 0.36);
uniform float width_per_meter = 0.0055;
uniform float min_width = 0.01;
uniform float max_width = 0.07;
instance uniform vec3 center = vec3(0.0);
instance uniform float phase = 0.0;

varying vec3 world_pos;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float dist = length(wp - CAMERA_POSITION_WORLD);
	float w = clamp(dist * width_per_meter, min_width, max_width);
	vec3 out_dir = VERTEX - center;
	out_dir = length(out_dir) > 0.0001 ? normalize(out_dir) : NORMAL;
	VERTEX += normalize(mix(NORMAL, out_dir, 0.75)) * w;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// 천천히 숨 쉬듯 짙어졌다 옅어지고, 하얗게 반짝이는 띠가 테두리를 따라 지나간다.
	// 밝은 풀밭 낮에도 보이게 더하기가 아니라 덮어 그린다.
	float breathe = 0.6 + 0.25 * sin(TIME * 2.6 + phase);
	float band = sin(dot(world_pos, vec3(9.0, 13.0, 7.0)) - TIME * 5.0 + phase);
	float sparkle = pow(max(band, 0.0), 12.0);
	ALBEDO = mix(glow_color * 1.25, vec3(1.0, 0.98, 0.9), sparkle * 0.8);
	ALPHA = clamp(breathe + sparkle * 0.5, 0.0, 1.0);
}
