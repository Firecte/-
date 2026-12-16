shader_type spatial;
// 호수. 잔물결과 빛 반사, 가장자리의 얕은 물빛.
render_mode blend_mix, cull_disabled, depth_draw_always;

uniform vec3 deep : source_color = vec3(0.05, 0.16, 0.2);
uniform vec3 shallow : source_color = vec3(0.16, 0.35, 0.36);
uniform float clarity = 0.82;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;

float wave(vec2 p, float t) {
	return sin(p.x * 0.9 + t * 1.3) * 0.5 + sin(p.y * 1.3 - t * 1.1) * 0.35 + sin((p.x + p.y) * 2.1 + t * 2.0) * 0.15;
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += wave(w.xz * 0.6, TIME) * 0.035;
}

void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float e = 0.15;
	float hx = wave((w.xz + vec2(e, 0.0)) * 0.6, TIME) - wave((w.xz - vec2(e, 0.0)) * 0.6, TIME);
	float hz = wave((w.xz + vec2(0.0, e)) * 0.6, TIME) - wave((w.xz - vec2(0.0, e)) * 0.6, TIME);
	vec3 n = normalize(vec3(-hx * 0.35, 1.0, -hz * 0.35));
	NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;

	float scene_depth = texture(depth_tex, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
	vec4 view = INV_PROJECTION_MATRIX * ndc;
	view.xyz /= view.w;
	float thickness = clamp((VERTEX.z - view.z) * 0.6, 0.0, 1.0);

	ALBEDO = mix(shallow, deep, thickness);
	ALPHA = mix(0.45, clarity, thickness);
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.7;
}
