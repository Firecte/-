shader_type spatial;
// 불꽃·불티 입자. 화면을 향한 둥근 빛 덩어리를 더해 그려 번짐(글로우)을 만든다.
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled;

uniform float intensity = 1.35;
uniform float softness = 2.2;
uniform vec4 tint : source_color = vec4(1.0);
// 불마다 다른 세기. 작은 화로 불은 낮춰서 낮에도 하얗게 바래지 않게 한다.
instance uniform float strength = 1.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float a = pow(clamp(1.0 - dot(uv, uv), 0.0, 1.0), softness);
	ALBEDO = COLOR.rgb * tint.rgb * intensity * strength * a * COLOR.a;
}
