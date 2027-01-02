shader_type spatial;
// 릴. 안쪽 조명을 받은 종이처럼 위아래가 어둡다
render_mode unshaded, cull_back, shadows_disabled;
uniform sampler2D art : source_color, filter_linear_mipmap;
uniform int lit = 0;
uniform int red = 0;
uniform float dim = 0.0;
uniform float blur = 0.0;
uniform float pulse = 0.0;
varying float sym;
varying float cell;
varying float tilt; // 릴이 앞을 보는 정도

void vertex() { sym = UV2.x; cell = UV2.y; tilt = (MODEL_MATRIX * vec4(NORMAL, 0.0)).z; }

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 1.12 + 0.5, (UV.y - 0.5) * 1.12 + 0.5);
	vec4 c = vec4(0.0);
	for (int i = 0; i < 7; i++) {
		vec2 q = p + vec2(0.0, (float(i) - 3.0) * 0.11 * blur);
		vec2 k = clamp(q, 0.004, 0.996);
		vec4 s = textureGrad(art, vec2((floor(sym + 0.5) + k.x) / 6.0, k.y), dFdx(UV) / vec2(6.0, 1.0), dFdy(UV) / vec2(6.0, 1.0));
		c += vec4(s.rgb * s.a, s.a) * step(0.0, q.x) * step(q.x, 1.0) * step(0.0, q.y) * step(q.y, 1.0) / 7.0;
	}
	int id = 1 << int(cell + 0.5);
	float on = (lit & id) != 0 ? 1.0 : 0.0;
	float bad = (red & id) != 0 ? 1.0 : 0.0;
	vec3 paper = mix(vec3(0.93, 0.87, 0.74), vec3(1.0, 0.86, 0.32), on * (0.6 + 0.4 * pulse));
	paper = mix(paper, vec3(1.0, 0.16, 0.12), bad * (0.45 + 0.45 * pulse));
	paper *= 1.0 - 0.14 * smoothstep(0.47, 0.5, abs(UV.y - 0.5));
	vec3 o = paper * (1.0 - c.a) + c.rgb;
	o *= 1.0 - 0.95 * smoothstep(0.03, 0.14, 1.0 - tilt);
	o *= 1.0 - dim * 0.62 * (1.0 - max(on, bad));
	ALBEDO = o * (1.0 + 0.25 * max(on, bad));
}
