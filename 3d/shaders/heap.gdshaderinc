// 돈더미 언덕의 모양. scripts/heap.gd의 height()와 똑같아야 한다
uniform vec4 hill = vec4(-2.95, -2.1, 0.42, 0.5); // 가운데 x, z, 반지름 x, z
uniform float top = 0.1;
uniform float slump = 0.0; // 와르르 무너진 정도

float height(vec2 p) {
	vec2 r = hill.zw * (1.0 + 0.1 * slump);
	vec2 q = (p - hill.xy) / r;
	float s = 1.0 - dot(q, q);
	if (s <= 0.0) {
		return s * 0.4;
	}
	float bump = sin(p.x * 7.0 + p.y * 3.0) * sin(p.y * 6.0 - p.x * 2.0);
	return top * (1.0 - 0.28 * slump) * s * (0.6 + 0.4 * s) * (1.0 + 0.16 * bump);
}

vec3 slope(vec2 p) {
	float e = 0.03;
	float h = height(p);
	return normalize(vec3(h - height(p + vec2(e, 0.0)), e, h - height(p + vec2(0.0, e))));
}
