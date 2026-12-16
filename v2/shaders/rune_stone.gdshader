shader_type spatial;
// 룬이 새겨진 돌. 봉화대와 제단에 쓴다. 불이 붙으면 새김이 빛나고 돌 표면도 따뜻해진다.
// 무늬는 물체 좌표로 만든다: 원기둥은 둘레 각도와 높이, 상자는 앞뒤 면의 x와 높이.

uniform vec3 stone : source_color = vec3(0.46, 0.44, 0.42);
uniform vec3 rune : source_color = vec3(1.0, 0.55, 0.2);
uniform float glow = 0.0;
uniform float warm = 0.0;
uniform bool cylindrical = true;
// x: 원기둥이면 둘레의 칸 수, 상자면 1m당 칸 수. y: 1m당 세로 칸 수.
uniform vec2 cells = vec2(8.0, 1.5);
uniform float y_min = -10.0;
uniform float y_max = 10.0;

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

// 칸 하나에 새긴 룬. 늘 세로 줄기가 있고, 비스듬한 가지가 붙는다(한글 자모처럼 보이지 않도록 가로획과 고리는 쓰지 않는다).
float glyph(vec2 f, float h) {
	vec2 p = f - 0.5;
	float s = fract(h * 7.0) > 0.5 ? 1.0 : -1.0;
	float k = floor(fract(h * 3.7) * 5.0);
	float d = seg(p, vec2(0.0, -0.34), vec2(0.0, 0.34));
	if (k < 1.0) {
		d = min(d, seg(p, vec2(0.0, 0.06), vec2(0.2 * s, 0.26)));
		d = min(d, seg(p, vec2(0.0, -0.12), vec2(0.2 * s, 0.08)));
	} else if (k < 2.0) {
		d = min(d, seg(p, vec2(0.0, 0.34), vec2(-0.19, 0.12)));
		d = min(d, seg(p, vec2(0.0, 0.34), vec2(0.19, 0.12)));
	} else if (k < 3.0) {
		d = min(d, seg(p, vec2(0.0, 0.02), vec2(-0.19, 0.28)));
		d = min(d, seg(p, vec2(0.0, 0.02), vec2(0.19, 0.28)));
	} else if (k < 4.0) {
		d = min(d, seg(p, vec2(0.0, 0.34), vec2(0.18 * s, 0.17)));
		d = min(d, seg(p, vec2(0.18 * s, 0.17), vec2(0.0, 0.0)));
		d = min(d, seg(p, vec2(0.0, 0.0), vec2(0.2 * s, -0.34)));
	} else {
		d = min(d, seg(p, vec2(-0.18, -0.3), vec2(0.18, 0.3)));
		d = min(d, seg(p, vec2(0.18, -0.3), vec2(-0.18, 0.3)));
	}
	return (1.0 - smoothstep(0.035, 0.06, d)) * step(0.12, fract(h * 29.0));
}

void fragment() {
	vec2 c;
	// 면의 가운데가 칸의 가운데에 오도록 반 칸 민다.
	if (cylindrical) {
		c = vec2((atan(lp.z, lp.x) / 6.2831853 + 0.5) * cells.x, lp.y * cells.y + 0.5);
	} else {
		c = vec2(lp.x * cells.x + 0.5, lp.y * cells.y + 0.5);
	}
	vec2 id = floor(c);
	float m = glyph(fract(c), hash(id));
	m *= step(y_min, lp.y) * step(lp.y, y_max);
	if (cylindrical) {
		m *= 1.0 - step(0.6, abs(ln.y));
	} else {
		m *= step(0.5, abs(ln.z));
	}
	float grain = hash(floor(lp.xz * 7.0) + floor(lp.y * 7.0) * 3.1);
	ALBEDO = stone * (0.92 + 0.08 * grain) * (1.0 - 0.45 * m);
	ROUGHNESS = 1.0;
	EMISSION = rune * m * glow + stone * warm * 0.3;
}
