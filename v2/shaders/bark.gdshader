shader_type spatial;
// 나무껍질과 돌. 인스턴스 색으로 색조를 바꾼다.

uniform vec3 albedo : source_color = vec3(0.3, 0.22, 0.16);
uniform float roughness = 0.95;

void fragment() {
	ALBEDO = albedo * COLOR.rgb;
	ROUGHNESS = roughness;
}
