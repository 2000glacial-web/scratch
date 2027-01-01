shader_type spatial;
// 팩의 은박 봉투. 윗부분은 tear만큼 옆에서부터 벌어진다
render_mode cull_back;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float gain = 0.5;
uniform float strip = 0.0;
uniform float tear = 0.0; // 0~1
uniform float dir = 1.0;
uniform float width = 0.26;
uniform vec3 inside : source_color = vec3(0.0); // 손전등에 비친 재질의 색
uniform float seed = 0.0;
uniform float hot = 0.0; // 마우스가 닿았을 때

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float crease(vec2 p) { return noise(p * vec2(7.0, 5.0) + seed) * 0.7 + noise(p * vec2(19.0, 9.0) - seed) * 0.3; }

void vertex() {
	float front = -width * 0.5 + tear * (width + 0.01);
	float d = max(0.0, front - VERTEX.x * dir);
	VERTEX.z += d * mix(0.06, 0.8, strip) * (strip > 0.5 ? 1.0 : smoothstep(0.35, 0.0, UV.y) * sign(NORMAL.z));
	VERTEX.y += d * 0.45 * strip;
}

void fragment() {
	vec2 dx = dFdx(UV) / 3.0, dy = dFdy(UV) / 3.0;
	vec3 c = vec3(0.0);
	for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) c += texture(tex, UV + dx * float(i) + dy * float(j)).rgb;
	c /= 9.0;
	float e = 0.02;
	float h = crease(UV), hx = crease(UV + vec2(e, 0)), hy = crease(UV + vec2(0, e));
	vec2 n = vec2(h - hx, h - hy) * 1.1;
	NORMAL = normalize(NORMAL + (TANGENT * n.x + BINORMAL * n.y));
	ALBEDO = c * gain * (0.88 + 0.24 * h);
	float body = smoothstep(0.1, 0.3, UV.y) * smoothstep(0.95, 0.7, UV.y) * smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.8, UV.x);
	EMISSION = inside * body * 0.85 + c * hot * 0.16;
	METALLIC = 0.45;
	ROUGHNESS = 0.34;
	SPECULAR = 0.6;
}
