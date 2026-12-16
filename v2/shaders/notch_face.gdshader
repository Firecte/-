shader_type spatial;
render_mode cull_disabled;
// 도끼 홈 안쪽과 그루터기·통나무의 벤 면. 밝은 속나무에 나이테를 그린다.
// 물체 좌표에서 육각 줄기 바깥으로 나간 부분은 지워 껍질과 딱 맞게 한다.

uniform vec3 wood : source_color = vec3(0.86, 0.71, 0.5);
// x = 밑동 반지름, y = 꼭대기 반지름, z = 줄기 높이
instance uniform vec4 trunk = vec4(0.26, 0.12, 6.0, 0.0);
varying vec3 obj;

void vertex() {
	obj = VERTEX;
}

float hex_dist(vec2 p) {
	float d = 0.0;
	for (int k = 0; k < 6; k++) {
		float a = 0.5235988 + float(k) * 1.0471976;
		d = max(d, dot(p, vec2(sin(a), cos(a))));
	}
	return d;
}

void fragment() {
	float r = mix(trunk.x, trunk.y, clamp(obj.y / max(trunk.z, 0.01), 0.0, 1.0)) * 0.866;
	if (hex_dist(obj.xz) > r) {
		discard;
	}
	float d = length(obj.xz);
	float rings = 0.5 + 0.5 * sin(d * 110.0);
	vec3 c = wood * (0.86 + 0.12 * rings);
	c = mix(c, wood * 0.62, smoothstep(r * 0.82, r, hex_dist(obj.xz)));
	ALBEDO = c;
	ROUGHNESS = 0.9;
}
