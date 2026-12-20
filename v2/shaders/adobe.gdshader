shader_type spatial;
render_mode cull_disabled;
// Local-space plaster grain: stable between frames, no image download or UV seams.
varying vec3 wall_pos;
float grain_hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}
float grain(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(grain_hash(i), grain_hash(i + vec3(1,0,0)), f.x),
		mix(grain_hash(i + vec3(0,1,0)), grain_hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(grain_hash(i + vec3(0,0,1)), grain_hash(i + vec3(1,0,1)), f.x),
		mix(grain_hash(i + vec3(0,1,1)), grain_hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void vertex() {
	wall_pos = VERTEX;
}
void fragment() {
	float mottling = grain(wall_pos * 3.5) * 0.65 + grain(wall_pos * 38.0) * 0.35;
	ALBEDO = COLOR.rgb * mix(0.80, 1.06, mottling);
	ROUGHNESS = 0.97;
}
