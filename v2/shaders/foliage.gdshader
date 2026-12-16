shader_type spatial;
// 나뭇잎과 풀. 바람에 끝이 흔들리고, 인스턴스 색(COLOR)으로 나무마다 빛깔이 다르다.

uniform vec3 albedo : source_color = vec3(0.2, 0.35, 0.25);
uniform float sway = 0.05;
uniform float sway_base = 0.0;
uniform float roughness = 0.9;
uniform float translucency = 0.25;
varying vec3 leaf;

void vertex() {
	leaf = INSTANCE_CUSTOM.rgb;
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max(VERTEX.y - sway_base, 0.0);
	float t = TIME * 1.25 + origin.x * 0.21 + origin.z * 0.17;
	float gust = 0.6 + 0.4 * sin(TIME * 0.31 + origin.x * 0.02);
	VERTEX.x += sin(t) * sway * h * gust;
	VERTEX.z += cos(t * 0.83) * sway * 0.6 * h * gust;
}

void fragment() {
	ALBEDO = albedo * leaf;
	ROUGHNESS = roughness;
	BACKLIGHT = albedo * leaf * translucency;
}
