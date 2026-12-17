shader_type spatial;
// 수면의 큰 너울은 메시로, 바람 따라 흐트러지는 잔물결은 법선으로 그린다.
render_mode blend_mix, cull_disabled, depth_draw_always;

uniform vec3 deep : source_color = vec3(0.035, 0.25, 0.38);
uniform vec3 shallow : source_color = vec3(0.12, 0.50, 0.53);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.84);
uniform float sky_amount = 1.0;
uniform bool reflections = true;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D scene_tex : hint_screen_texture, filter_linear, repeat_disable;
varying vec3 world_pos;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += 0.023 * sin(dot(p.xz, vec2(0.68, 0.43)) + TIME * 1.35)
		+ 0.011 * sin(dot(p.xz, vec2(-0.53, 1.22)) - TIME * 1.62);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float scene_distance(vec2 uv, mat4 inv_proj) {
	float z = textureLod(depth_tex, uv, 0.0).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, z), 1.0);
	return -v.z / v.w;
}

// 화면 안의 맞은편 숲·기슭을 찾는다. 화면 끝이나 가려진 면은 하늘 반사로 이어진다.
vec4 shore_reflection(vec3 start, vec3 ray, mat4 proj, mat4 inv_proj) {
	float last = 0.0;
	for (int k = 1; k <= 16; k++) {
		float dist = 0.55 * float(k * k);
		vec3 p = start + ray * dist;
		vec4 clip = proj * vec4(p, 1.0);
		vec2 uv = 0.5 + 0.5 * clip.xy / clip.w;
		vec2 edge = min(uv, 1.0 - uv);
		if (clip.w < 0.0 || min(edge.x, edge.y) <= 0.0) {
			break;
		}
		if (-p.z > scene_distance(uv, inv_proj)) {
			for (int j = 0; j < 4; j++) {
				float mid = (dist + last) * 0.5;
				vec3 q = start + ray * mid;
				vec4 test = proj * vec4(q, 1.0);
				vec2 st = 0.5 + 0.5 * test.xy / test.w;
				if (-q.z > scene_distance(st, inv_proj)) {
					dist = mid;
					uv = st;
				} else {
					last = mid;
				}
			}
			float error = -(start + ray * dist).z - scene_distance(uv, inv_proj);
			float weight = (1.0 - smoothstep(1.1, 3.5, error)) * smoothstep(0.0, 0.065, min(edge.x, edge.y));
			return vec4(textureLod(scene_tex, uv, 0.0).rgb, weight);
		}
		last = dist;
	}
	return vec4(0.0);
}

void fragment() {
	vec2 p = world_pos.xz;
	float t = TIME;
	float range = length(VERTEX);
	vec2 wind = p + 0.23 * sin(p.yx * vec2(1.2, 0.73) + t * 0.64);
	float a = sin(dot(wind, vec2(2.9, 4.8)) - t * 2.32);
	float b = sin(dot(wind, vec2(-3.2, 7.4)) - t * 2.67 + a);
	float c = sin(dot(wind, vec2(8.8, 16.5)) - t * 3.72 + b);
	float d = sin(dot(wind, vec2(15.3, -8.7)) + t * 3.91 + a);
	float e = sin(dot(wind, vec2(-9.3, 32.1)) - t * 4.46 + d + c);
	vec2 slope = vec2(0.018, 0.024) * a + vec2(-0.011, 0.026) * b;
	slope += (vec2(c + d, 1.6 * c - d) * 0.022 + vec2(-0.011, 0.035) * e)
		* (1.0 - smoothstep(6.0, 38.0, range));
	slope *= 1.0 - 0.82 * smoothstep(15.0, 90.0, range);
	vec3 n = normalize(vec3(slope.x, 1.0, slope.y));
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world_pos);
	NORMAL = mat3(VIEW_MATRIX) * n;

	float depth = max(0.0, scene_distance(SCREEN_UV, INV_PROJECTION_MATRIX) + VERTEX.z);
	float thickness = 1.0 - exp(-0.44 * depth);
	float ndv = clamp(dot(n, eye), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.0);
	float foam = (1.0 - smoothstep(0.0, 0.19, depth)) * smoothstep(-0.6, 1.4, a + 0.65 * b);
	vec3 water = mix(shallow, deep, thickness);
	ALBEDO = mix(water, vec3(0.5, 0.64, 0.62), foam * 0.72);
	// 2.13: 아주 얕은 물가에서는 서서히 투명해져, 2m 지형 격자를 따라 각지게 보이던 물가 선을 부드럽게 한다.
	ALPHA = mix(0.4, 0.97, thickness) * smoothstep(0.0, 0.32, depth);
	ROUGHNESS = 0.33;
	SPECULAR = 0.12;

	vec3 sky = mix(vec3(0.085, 0.24, 0.36), vec3(0.44, 0.62, 0.74), fresnel);
	vec3 reflected = sky * (0.018 + sky_amount * 0.75);
	if (reflections && eye.y > 0.0) {
		vec3 ray = reflect(-eye, normalize(vec3(slope.x * 0.34, 1.0, slope.y * 0.34)));
		ray.y = max(ray.y, 0.004);
		vec4 shore = shore_reflection(VERTEX, mat3(VIEW_MATRIX) * ray, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
		reflected = mix(reflected, shore.rgb, shore.a);
	}
	// 아침저녁 빛은 길게, 작은 물결 위 햇빛은 점으로 부서진다.
	vec3 halfway = normalize(eye + sun_dir);
	float highlight = max(0.0, dot(n, halfway));
	float shine = pow(highlight, 950.0) * 4.8 + pow(highlight, 175.0) * 0.28;
	EMISSION = reflected * (0.14 + 0.78 * fresnel) + sun_color * sky_amount * shine;
}
