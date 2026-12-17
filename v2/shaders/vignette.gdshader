shader_type canvas_item;
// 화면 가장자리 효과. 추위(푸른 서리), 잿불(붉은 맥박), 약한 불씨(어둠)를 겹친다.

uniform float cold : hint_range(0.0, 1.0) = 0.0;
uniform float ash : hint_range(0.0, 1.0) = 0.0;
uniform float dark : hint_range(0.0, 1.0) = 0.0;
uniform float sand : hint_range(0.0, 1.0) = 0.0;
uniform float hurt : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float edge = clamp(length(uv * vec2(0.9, 1.1)) - 0.35, 0.0, 1.0);
	vec4 col = vec4(0.0);
	// 어둠
	col = mix(col, vec4(0.0, 0.0, 0.0, 1.0), clamp(edge * 1.4 * dark, 0.0, 0.85));
	// 노출된 동안만 렌즈 가장자리로 모래가 흩날린다.
	if (sand > 0.0) {
		vec2 p = vec2(UV.x - TIME * 0.92, UV.y + UV.x * 0.11);
		float gust = 0.5 + 0.5 * sin(p.y * 17.0 + 2.0 * sin(p.x * 5.0) + TIME);
		float grains = smoothstep(0.98, 1.0, hash(floor(p * vec2(110.0, 540.0))));
		float dust = sand * (0.06 + edge * (0.22 * gust + 0.47 * grains));
		col = mix(col, vec4(0.93, 0.59, 0.28, 1.0), dust);
	}
	// 서리: 가장자리에 결정 무늬
	float frost_noise = hash(floor(UV * vec2(160.0, 90.0)));
	float frost = smoothstep(0.15, 0.9, edge + frost_noise * 0.25) * cold;
	col = mix(col, vec4(0.72, 0.88, 1.0, 1.0), frost * 0.55);
	// 잿불: 붉게 맥박친다
	float pulse = 0.6 + 0.4 * sin(TIME * 6.0);
	col = mix(col, vec4(0.55, 0.06, 0.02, 1.0), smoothstep(0.1, 1.0, edge) * ash * pulse * 0.8);
	// 피격
	col = mix(col, vec4(0.95, 0.20, 0.11, 1.0), smoothstep(0.0, 1.0, edge) * hurt * 0.6);
	COLOR = col;
}
