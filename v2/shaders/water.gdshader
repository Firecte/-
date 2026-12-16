shader_type spatial;
// 호수. 잔물결과 빛 반사, 가장자리의 얕은 물빛.
render_mode blend_mix, cull_disabled, depth_draw_always;

uniform vec3 deep : source_color = vec3(0.04, 0.17, 0.24);
uniform vec3 shallow : source_color = vec3(0.12, 0.38, 0.42);
uniform vec3 foam : source_color = vec3(0.85, 0.9, 0.88);
uniform float clarity = 0.93;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;

float wave(vec2 p, float t) {
	return sin(p.x * 0.9 + t * 1.3) * 0.5 + sin(p.y * 1.3 - t * 1.1) * 0.35 + sin((p.x + p.y) * 2.1 + t * 2.0) * 0.15;
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += wave(w.xz * 0.6, TIME) * 0.035;
}

void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float e = 0.15;
	float hx = wave((w.xz + vec2(e, 0.0)) * 0.6, TIME) - wave((w.xz - vec2(e, 0.0)) * 0.6, TIME);
	float hz = wave((w.xz + vec2(0.0, e)) * 0.6, TIME) - wave((w.xz - vec2(0.0, e)) * 0.6, TIME);
	vec3 n = normalize(vec3(-hx * 0.35, 1.0, -hz * 0.35));
	NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;

	float scene_depth = texture(depth_tex, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	vec4 view = INV_PROJECTION_MATRIX * ndc;
	view.xyz /= view.w;
	// 물 표면에서 그 뒤 바닥까지의 시선 방향 거리(m)
	float depth_diff = VERTEX.z - view.z;
	float thickness = clamp(depth_diff * 0.6, 0.0, 1.0);
	// 물가에는 거품 띠가 생겨 물과 땅의 경계가 또렷하다.
	float edge = 1.0 - smoothstep(0.0, 0.35, depth_diff);
	edge *= 0.6 + 0.4 * sin(w.x * 2.7 + w.z * 1.9 + TIME * 1.4);
	ALBEDO = mix(mix(shallow, deep, thickness), foam, edge);
	// 하늘이 거울처럼 비쳐 회색 막처럼 보이지 않도록 반사는 부드럽고 약하게 둔다.
	ALPHA = max(mix(0.62, clarity, thickness), edge * 0.9);
	ROUGHNESS = 0.22;
	METALLIC = 0.0;
	SPECULAR = 0.3;
}
