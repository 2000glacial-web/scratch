shader_type spatial;
// 카드팩. 겉모습 차이(로고 밀림, 봉합선 색, 은박 모서리, 빛바램)를 팩마다 따로 얹는다
// INSTANCE_CUSTOM = (겉모습, 주름, 마우스가 닿음, 뜯어진 정도)  COLOR.r = 돋보기 테두리
render_mode cull_back;
uniform sampler2D front : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D back : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D logo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float gain = 0.62;
varying flat vec4 k;
varying flat float ring;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float crease(vec2 p) { return noise(p * vec2(6.0, 5.0) + k.y * 97.0) * 0.7 + noise(p * vec2(17.0, 9.0) - k.y * 53.0) * 0.3; }

void vertex() {
	k = INSTANCE_CUSTOM;
	ring = COLOR.r;
	float strip = UV2.x;
	float d = max(0.0, -0.13 + k.w * 0.27 - VERTEX.x);
	float s = UV.x > 1.5 ? -1.0 : 1.0;
	VERTEX.z += d * mix(0.06, 0.8, strip) * (strip > 0.5 ? 1.0 : smoothstep(0.35, 0.0, UV.y) * s);
	VERTEX.y += d * 0.45 * strip;
}

void fragment() {
	bool rear = UV.x > 1.5;
	vec2 uv = vec2(rear ? UV.x - 2.0 : UV.x, UV.y);
	int look = int(k.x + 0.5);
	vec3 c = rear ? texture(back, uv).rgb : texture(front, uv).rgb;
	// 로고: 인쇄 어긋남이면 오른쪽으로 밀린다
	vec2 half_size = rear ? vec2(0.25, 0.1625) : vec2(0.37, 0.2405);
	vec2 mid = vec2(0.5 + (look == 1 ? 0.105 : 0.0), rear ? 0.36 : 0.4);
	vec2 q = (uv - mid) / half_size * 0.5 + 0.5;
	vec4 l = texture(logo, q);
	if (min(q.x, q.y) < 0.0 || max(q.x, q.y) > 1.0) l = vec4(0.0);
	c = mix(c, l.rgb, l.a);
	// 봉합선
	bool seam = uv.y < 0.1 || uv.y > 0.9;
	if (seam) c *= look == 2 ? vec3(0.95, 0.36, 0.02) : vec3(0.8, 0.09, 0.05);
	float metal = 0.35;
	float rough = 0.36;
	vec3 glow = vec3(0.0);
	// 은박 비침: 오른쪽 위 모서리
	if (look == 3) {
		float e = uv.x - uv.y * 0.95 + (noise(uv * 22.0 + k.y * 40.0) - 0.5) * 0.06;
		float m = smoothstep(0.62, 0.66, e);
		float band = 0.5 + 0.5 * sin(dot(uv, vec2(17.0, -13.0)) + dot(NORMAL, vec3(9.0, 7.0, 0.0)) + TIME * 1.6);
		c = mix(c, vec3(0.72, 0.77, 0.84) * (0.45 + 0.85 * band), m);
		glow = vec3(0.9, 0.95, 1.0) * m * pow(band, 6.0) * 0.9;
		rough = mix(rough, 0.2, m);
	}
	// 빛바램
	if (look == 4) {
		float g = dot(c, vec3(0.3, 0.59, 0.11));
		c = mix(mix(c, vec3(g), 0.38), vec3(0.6, 0.58, 0.48), 0.2);
		rough = 0.7;
		metal = 0.0;
	}
	float h = crease(uv), hx = crease(uv + vec2(0.02, 0)), hy = crease(uv + vec2(0, 0.02));
	vec2 n = vec2(h - hx, h - hy) * (seam ? 0.3 : 0.9);
	NORMAL = normalize(NORMAL + (TANGENT * n.x + BINORMAL * n.y));
	ALBEDO = c * gain * (0.88 + 0.24 * h);
	vec2 b = min(uv, 1.0 - uv) * vec2(0.26, 0.4);
	float edge = 1.0 - smoothstep(0.009, 0.013, min(b.x, b.y));
	EMISSION = glow + c * k.z * 0.3 + vec3(1.0, 1.0, 0.85) * edge * max(ring * 1.5, k.z * 0.7);
	ALBEDO = mix(ALBEDO, vec3(0.0), edge * min(1.0, ring + k.z));
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.55;
}
