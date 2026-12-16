shader_type spatial;
// 나무껍질과 돌. 인스턴스 색으로 색조를 바꾼다.
// 베는 중인 나무는 도끼 자국(쐐기 모양 홈)을 실제로 파낸다: 홈 안쪽 껍질을 지우고,
// 따로 그린 밝은 속나무 면(notch_face)이 드러나게 한다. 쓰러질 때는 벤 자리 아래를 지운다.

uniform vec3 albedo : source_color = vec3(0.3, 0.22, 0.16);
uniform float roughness = 0.95;
// x, z = 홈이 파이는 방향(물체 좌표), y = 홈 깊이(0이면 없음), w = 벤 자리 아래를 지울지(1)
instance uniform vec4 notch : instance_index(0) = vec4(0.0, 0.0, 0.0, 0.0);
// x = 홈 바닥 높이, y = 홈 입구 높이, z = 그 높이의 줄기 반지름
instance uniform vec4 notch_geo : instance_index(1) = vec4(0.6, 0.3, 0.25, 0.0);
varying vec3 obj;

void vertex() {
	obj = VERTEX;
}

void fragment() {
	if (notch.y > 0.0) {
		vec2 dir = normalize(notch.xz + vec2(1e-5));
		float s = dot(obj.xz, dir);
		float u = s - (notch_geo.z - notch.y);
		float y = obj.y - notch_geo.x;
		if (u > 0.0 && y > 0.0 && y < notch_geo.y * (u / notch.y) + 0.002) {
			discard;
		}
	}
	if (notch.w > 0.5 && obj.y < notch_geo.x) {
		discard;
	}
	ALBEDO = albedo * COLOR.rgb;
	ROUGHNESS = roughness;
}
