shader_type spatial;
// 풀포기. 뿌리는 어둡고 끝은 밝으며, 바람에 끝이 흔들린다.
render_mode cull_disabled;

uniform vec3 root_color : source_color = vec3(0.1, 0.2, 0.12);
uniform vec3 tip_color : source_color = vec3(0.42, 0.55, 0.28);

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = VERTEX.y;
	float t = TIME * 1.7 + origin.x * 0.35 + origin.z * 0.29;
	VERTEX.x += sin(t) * 0.12 * h * h;
	VERTEX.z += cos(t * 0.8) * 0.08 * h * h;
}

void fragment() {
	float h = clamp(UV.y, 0.0, 1.0);
	ALBEDO = mix(root_color, tip_color, 1.0 - h) * COLOR.rgb;
	ROUGHNESS = 0.9;
	BACKLIGHT = tip_color * 0.3;
}
