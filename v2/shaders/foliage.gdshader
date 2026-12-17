shader_type spatial;
// 나뭇잎과 풀. 바람에 끝이 흔들리고, 인스턴스 색(COLOR)으로 나무마다 빛깔이 다르다.

uniform vec3 albedo : source_color = vec3(0.2, 0.35, 0.25);
uniform float sway = 0.05;
uniform float sway_base = 0.0;
uniform float roughness = 0.9;
uniform float translucency = 0.25;
// MultiMesh가 아닌 한 그루(베는 중이거나 쓰러지는 나무)는 이 값으로 잎 색을 받는다.
// 껍질 셰이더의 notch(0)·notch_geo(1)와 같은 물체에 쓰이므로 번호를 따로 준다.
instance uniform vec4 solo_leaf : source_color, instance_index(2) = vec4(0.0);
varying vec3 leaf;
varying vec3 local;

void vertex() {
	local = VERTEX;
	leaf = solo_leaf.a > 0.0 ? solo_leaf.rgb : INSTANCE_CUSTOM.rgb;
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max(VERTEX.y - sway_base, 0.0);
	float t = TIME * 1.25 + origin.x * 0.21 + origin.z * 0.17;
	float gust = 0.6 + 0.4 * sin(TIME * 0.31 + origin.x * 0.02);
	VERTEX.x += sin(t) * sway * h * gust;
	VERTEX.z += cos(t * 0.83) * sway * 0.6 * h * gust;
}

void fragment() {
	float crown = smoothstep(2.1, 6.8, local.y);
	vec3 branch = local + 0.16 * sin(local.yzx * 5.0 + local.zxy * 4.0);
	float detail = sin(branch.x * 8.0 + branch.z * 5.0) * sin(branch.y * 11.0 - branch.z * 3.0);
	vec3 tint = mix(vec3(0.33, 0.45, 0.32), vec3(1.17, 1.06, 0.72), crown);
	ALBEDO = albedo * leaf * tint * (0.93 + detail * 0.18);
	ROUGHNESS = roughness;
	BACKLIGHT = ALBEDO * translucency;
}
