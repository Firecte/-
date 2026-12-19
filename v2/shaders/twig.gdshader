shader_type spatial;
// 줄기에 달린 곁가지 (2.14). 껍질은 꼭짓점 색, 잎(알파 0으로 표시한 꼭짓점)은 나무의 잎 색을 받는다.
// MultiMesh에서는 INSTANCE_CUSTOM, 따로 그리는 가지(꺾이는 중, 쓰러지는 나무)는 solo_leaf.

uniform float roughness = 0.9;
instance uniform vec4 solo_leaf : source_color, instance_index(2) = vec4(0.0);
varying vec3 leaf;
varying float leafy;

void vertex() {
	leaf = solo_leaf.a > 0.0 ? solo_leaf.rgb : INSTANCE_CUSTOM.rgb;
	leafy = 1.0 - step(0.5, COLOR.a);
	if (leafy > 0.5) {
		vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float t = TIME * 1.7 + origin.x * 0.31 + origin.z * 0.23;
		float reach = max(VERTEX.x, 0.0);
		VERTEX.y += sin(t) * 0.02 * reach;
		VERTEX.z += cos(t * 0.8) * 0.015 * reach;
	}
}

void fragment() {
	// 꼭짓점 색은 sRGB 값이라 줄기(껍질 셰이더, source_color)와 맞게 선형으로 바꾼다
	vec3 bark = pow(COLOR.rgb, vec3(2.2));
	// 잎은 나무 잎 셰이더의 아래쪽(가지 높이) 빛깔과 맞춘다
	ALBEDO = leafy > 0.5 ? leaf * vec3(0.42, 0.52, 0.38) : bark;
	ROUGHNESS = roughness;
	BACKLIGHT = leafy > 0.5 ? ALBEDO * 0.25 : vec3(0.0);
}
