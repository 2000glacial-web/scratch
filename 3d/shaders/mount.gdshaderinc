// 창고의 돈산 모양. scripts/vault.gd의 height()와 똑같아야 한다
uniform vec3 mount = vec3(-8.0, 0.6, 0.2); // 가운데 x, z, 크기 0~1
uniform float slump = 0.0; // 와르르 무너진 정도

float cone(vec2 q, vec2 at, float r, float h) {
	float s = 1.0 - (sqrt(dot(q - at, q - at) + 0.12) - 0.2) / r;
	return h * (s > 0.0 ? s * (0.8 + 0.2 * s) : s * 0.8);
}

float height(vec2 p) {
	vec2 q = (p - mount.xy) / mount.z;
	float a = cone(q, vec2(0.0, 0.0), 5.4 + 0.5 * slump, 6.9 - 0.9 * slump);
	float b = cone(q, vec2(0.3, -3.1), 4.3, 4.7);
	float c = cone(q, vec2(1.0, 2.6), 3.4, 2.7);
	float d = cone(q, vec2(2.4, -0.9), 3.2, 3.1);
	float h = max(max(a, b), max(c, d));
	float bump = sin(p.x * 2.3 + p.y * 1.1) * sin(p.y * 2.9 - p.x * 0.7) * 0.6 + sin(p.x * 6.1 + p.y * 3.0) * sin(p.y * 5.3 - p.x * 2.0) * 0.25;
	return h * mount.z + bump * 0.2 * min(1.0, mount.z * 1.6);
}

vec3 slope(vec2 p) {
	float e = 0.06;
	float h = height(p);
	return normalize(vec3(h - height(p + vec2(e, 0.0)), e, h - height(p + vec2(0.0, e))));
}
