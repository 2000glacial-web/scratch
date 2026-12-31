shader_type spatial;
// 릴 하나. 그림 차례(cells)를 받아 도트 그림을 둥근 통에 감아 그린다
uniform sampler2D pics : source_color, filter_nearest;
uniform int cells[36];
uniform float pos = 0.0; // 가운데 줄에 온 칸
uniform float blur = 0.0;
uniform float power = 1.0;
uniform vec3 lit = vec3(0.0); // 맞은 줄의 칸 (위, 가운데, 아래)
uniform float dim = 0.0; // 맞은 칸만 남기고 어둡게

vec3 cell(float x, float v) {
	int i = int(mod(floor(v), 36.0));
	vec4 p = texture(pics, vec2((float(cells[i]) + clamp(x * 1.06 - 0.03, 0.004, 0.996)) / 7.0, fract(v)));
	vec3 paper = vec3(0.70, 0.64, 0.62);
	return mix(paper, p.rgb, p.a * step(0.0, x * 1.06 - 0.03) * step(x * 1.06 - 0.03, 1.0));
}

void fragment() {
	float a = (UV.y - 0.5) * 2.0;
	float y = asin(clamp(a * 0.7, -1.0, 1.0)) / 0.7754 * 1.5; // 위아래가 살짝 눌린 둥근 통
	float v = pos + 0.5 + y;
	vec3 c = cell(UV.x, v);
	if (blur > 0.0) {
		for (int i = 1; i < 6; i++) c += cell(UV.x, v + float(i) * blur * 0.16);
		c /= 6.0;
	}
	float hit = y < -0.5 ? lit.x : (y < 0.5 ? lit.y : lit.z);
	float edge = smoothstep(0.0, 0.05, abs(fract(v) - 0.5) * -1.0 + 0.5);
	c *= mix(1.0, mix(0.35, 1.35, hit), dim) * mix(0.8, 1.0, edge);
	float sh = 1.0 - a * a * a * a * 0.6;
	ALBEDO = c * sh * 0.22;
	EMISSION = c * sh * 0.55 * power;
	ROUGHNESS = 0.7;
}
