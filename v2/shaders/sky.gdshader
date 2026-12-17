shader_type sky;
// 시간대에 따라 바뀌는 하늘. 해와 달, 해 질 녘 노을, 밤하늘의 별을 그린다.

uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform float daylight : hint_range(0.0, 1.0) = 1.0;
uniform float dusk : hint_range(0.0, 1.0) = 0.0;
uniform vec3 day_top : source_color = vec3(0.235, 0.49, 0.78);
uniform vec3 day_horizon : source_color = vec3(0.81, 0.865, 0.895);
uniform vec3 night_top : source_color = vec3(0.012, 0.018, 0.045);
uniform vec3 night_horizon : source_color = vec3(0.05, 0.065, 0.11);
uniform vec3 dusk_glow : source_color = vec3(1.0, 0.46, 0.095);

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	float up = smoothstep(-0.02, 0.55, h);
	vec3 col = mix(mix(night_horizon, night_top, up), mix(day_horizon, day_top, up), daylight);

	float to_sun = max(dot(d, sun_dir), 0.0);
	float to_moon = max(dot(d, moon_dir), 0.0);
	// 노을: 해가 있는 쪽 지평선을 붉게 물들인다.
	float haze = dusk * (0.45 + 0.55 * pow(to_sun, 3.0)) * (1.0 - up);
	col = mix(col, vec3(0.92, 0.29, 0.118), haze * 0.78);
	col += dusk_glow * haze * (0.25 + 1.4 * pow(to_sun, 7.0));
	col += vec3(1.0, 0.8, 0.48) * pow(to_sun, 14.0) * daylight * 0.42;
	// 해
	col += vec3(1.0, 0.86, 0.62) * smoothstep(0.9992, 0.9996, to_sun) * 6.0 * max(daylight, dusk);
	col += vec3(1.0, 0.62, 0.24) * pow(to_sun, 98.0) * 1.25 * max(daylight, dusk);
	// 달과 달무리
	float night = 1.0 - daylight;
	col += vec3(0.78, 0.85, 1.0) * smoothstep(0.99935, 0.99965, to_moon) * 2.2 * night;
	col += vec3(0.25, 0.32, 0.5) * pow(to_moon, 40.0) * 0.35 * night;
	// 별: 화면 반영(큐브맵)에는 그리지 않는다.
	if (!AT_CUBEMAP_PASS && h > 0.0) {
		vec3 cell = floor(d * 420.0);
		float s = hash(cell);
		float star = step(0.9982, s) * smoothstep(0.02, 0.3, h) * night * night;
		float twinkle = 0.55 + 0.45 * sin(TIME * (1.5 + s * 3.0) + s * 80.0);
		col += vec3(0.9, 0.93, 1.0) * star * twinkle * 1.4;
	}
	// 지평선 아래는 숲의 어둠으로 가라앉는다.
	col = mix(col, col * 0.3, 1.0 - smoothstep(-0.25, 0.0, h));
	COLOR = col;
}
