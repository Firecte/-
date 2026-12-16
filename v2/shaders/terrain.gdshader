shader_type spatial;
// 땅. 꼭짓점 색(생물군, 높이, 비탈)에 월드 좌표 잡음으로 얼룩을 더해 넓은 면이 밋밋하지 않게 한다.
// 비가 오면(wet) 땅이 어둡고 촉촉하게 반짝인다.

uniform float wet : hint_range(0.0, 1.0) = 0.0;
varying vec3 world_pos;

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
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float big = vnoise(world_pos.xz * 0.045);
	float mid = vnoise(world_pos.xz * 0.31);
	float fine = vnoise(world_pos.xz * 2.3);
	// 큰 얼룩은 색조를, 작은 얼룩은 밝기를 흔든다.
	c *= 0.88 + 0.16 * big + 0.1 * mid + 0.05 * fine;
	c = mix(c, c * vec3(1.05, 1.0, 0.86), clamp(big - 0.5, 0.0, 0.5));
	float puddle = smoothstep(0.62, 0.8, vnoise(world_pos.xz * 0.18)) * wet;
	c = mix(c, c * 0.6, wet * 0.55);
	c = mix(c, vec3(0.2, 0.24, 0.27), puddle * 0.45);
	ALBEDO = c;
	ROUGHNESS = mix(0.96, 0.35, wet * 0.6 + puddle * 0.4);
	SPECULAR = mix(0.25, 0.5, wet);
}
