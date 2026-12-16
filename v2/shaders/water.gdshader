shader_type spatial;
// 호수. 잔물결과 하늘빛 반사, 가장자리의 얕은 물빛과 거품.
// 2.0에서는 회갈색 진흙처럼 보여서, 비스듬히 볼수록 하늘빛이 비치고(프레넬) 잔물결 반짝임을 더했다.
render_mode blend_mix, cull_disabled, depth_draw_always;

uniform vec3 deep : source_color = vec3(0.03, 0.2, 0.3);
uniform vec3 shallow : source_color = vec3(0.1, 0.42, 0.44);
uniform vec3 foam : source_color = vec3(0.85, 0.9, 0.88);
uniform vec3 sky_tint : source_color = vec3(0.5, 0.66, 0.78);
// 낮에는 1, 밤에는 0 가까이 (세계가 하늘 밝기에 맞춰 넣는다)
uniform float sky_amount = 1.0;
uniform float clarity = 0.93;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;

float wave(vec2 p, float t) {
	return sin(p.x * 0.9 + t * 1.3) * 0.5 + sin(p.y * 1.3 - t * 1.1) * 0.35 + sin((p.x + p.y) * 2.1 + t * 2.0) * 0.15;
}

float ripple(vec2 p, float t) {
	return sin(p.x * 3.1 + t * 2.4) * sin(p.y * 2.7 - t * 1.9) * 0.5
		+ sin((p.x - p.y) * 5.3 + t * 3.1) * 0.25
		+ sin((p.x * 0.6 + p.y) * 8.7 - t * 3.7) * 0.12;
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
	float rx = ripple(w.xz + vec2(e, 0.0), TIME) - ripple(w.xz - vec2(e, 0.0), TIME);
	float rz = ripple(w.xz + vec2(0.0, e), TIME) - ripple(w.xz - vec2(0.0, e), TIME);
	// 멀리 갈수록 잔물결은 흐려진다(반짝임이 지글거리지 않게)
	float near = 1.0 - smoothstep(15.0, 70.0, -VERTEX.z);
	vec3 n = normalize(vec3(-hx * 0.35 - rx * 0.25 * near, 1.0, -hz * 0.35 - rz * 0.25 * near));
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
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.0);
	vec3 water = mix(shallow, deep, thickness);
	// 엔진의 반사(SPECULAR)도 하늘을 비추므로 직접 섞는 하늘빛은 적게 둔다(많으면 얼음처럼 하얘짐).
	water = mix(water, sky_tint * (0.2 + 0.55 * sky_amount), fres * 0.45);
	ALBEDO = mix(water, foam, edge);
	ALPHA = max(mix(0.62, clarity, thickness), edge * 0.9);
	ROUGHNESS = 0.1;
	METALLIC = 0.0;
	SPECULAR = 0.42;
}
