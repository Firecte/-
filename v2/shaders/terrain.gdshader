shader_type spatial;
// 땅. 꼭짓점 색(생물군, 높이, 비탈)에 월드 좌표 잡음으로 얼룩을 더해 넓은 면이 밋밋하지 않게 한다.
// 비가 오면(wet) 땅이 어둡고 촉촉하게 반짝인다.

uniform float wet : hint_range(0.0, 1.0) = 0.0;
varying vec3 world_pos;
varying vec3 slope;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	slope = MODEL_NORMAL_MATRIX * NORMAL;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float big = vnoise(world_pos.xz * 0.045);
	float mid = vnoise(world_pos.xz * 0.31);
	float fine = vnoise(world_pos.xz * 2.3);
	float sand = smoothstep(0.3, 0.85, COLOR.a);
	float near_detail = 1.0 - smoothstep(9.0, 48.0, length(VERTEX));
	// 풀밭은 옅은 금빛과 그늘진 초록이 무리 지어 섞인다.
	vec3 grass = mix(vec3(0.47, 0.71, 0.63), vec3(1.32, 1.1, 0.7), smoothstep(0.27, 0.82, big * 0.7 + mid * 0.3));
	c *= mix(grass * (0.82 + 0.34 * fine), vec3(1.0), max(sand, smoothstep(12.0, 27.0, world_pos.y)));
	if (sand > 0.0) {
		// 바람을 받는 능선과 그 반대쪽의 적갈색 그늘. 먼 곳과 비스듬한 면은 잔무늬를 감춘다.
		float face = smoothstep(-0.36, 0.32, dot(slope.xz, vec2(0.87, 0.49)));
		vec3 dune = mix(vec3(0.57, 0.39, 0.48), vec3(1.22, 1.1, 0.88), face);
		float phase = dot(world_pos.xz, vec2(23.0, 7.0)) + 8.0 * mid + 4.0 * big + world_pos.y * 2.2;
		float ridge = sin(phase) + 0.4 * sin(2.0 * phase - 1.0);
		float lines = ridge * (1.0 - smoothstep(0.6, 3.0, fwidth(phase)));
		float grain = hash(floor(world_pos.xz * 55.0)) - 0.5;
		dune *= 0.96 + 0.09 * big + near_detail * (0.075 * lines + 0.12 * grain);
		c *= mix(vec3(1.0), dune, sand);
	}
	float puddle = smoothstep(0.62, 0.8, vnoise(world_pos.xz * 0.18)) * wet;
	c = mix(c, c * 0.6, wet * 0.55);
	c = mix(c, vec3(0.2, 0.24, 0.27), puddle * 0.45);
	ALBEDO = c;
	ROUGHNESS = mix(0.96, 0.35, wet * 0.6 + puddle * 0.4);
	SPECULAR = mix(0.25, 0.5, wet);
}
