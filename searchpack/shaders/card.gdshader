shader_type spatial;
// 카드 인쇄면. 좋은 등급일수록 테두리가 더 밝게 반짝인다
render_mode cull_back;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float gain = 0.5;
uniform float holo = 0.0;
uniform int grade = 0; // 1 레어: 파란 빛이 테두리를 돈다 / 2 초레어: 보랏빛 두 줄기와 반짝이 / 3 대박: 금빛 테두리와 무지개
uniform vec2 size = vec2(0.25, 0.35);
uniform float off = 0.0; // 아직 없는 카드
uniform float flash = 0.0;
uniform float hole = 0.0; // 숫자가 튀어나간 자리

vec3 hsv(float h) { return clamp(abs(fract(h + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 dx = dFdx(UV) / 3.0, dy = dFdy(UV) / 3.0;
	vec3 c = vec3(0.0);
	for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) c += texture(tex, UV + dx * float(i) + dy * float(j)).rgb;
	c /= 9.0;
	c = mix(c, vec3(0.1, 0.045, 0.01), hole * (1.0 - smoothstep(0.2, 0.25, abs(UV.y - 0.47))) * step(0.075, min(UV.x, 1.0 - UV.x)));
	float l = dot(c, vec3(0.3, 0.6, 0.1));
	float band = UV.x * 0.8 + UV.y * 0.5 - TIME * 0.22 + dot(NORMAL, vec3(1.5, 1.0, 0.0));
	float s = pow(0.5 + 0.5 * sin(band * 9.0), 4.0);
	c = mix(c, c * 0.75 + hsv(band) * 0.45, holo * (0.25 + 0.45 * s));
	c = mix(c, vec3(0.045, 0.06, 0.12) * (1.0 - 0.45 * smoothstep(0.3, 0.9, 1.0 - l)), off);
	ALBEDO = c * gain;
	EMISSION = c * (flash * 0.9 + holo * s * 0.1 * (1.0 - off));
	if (grade > 0) {
		vec2 m = min(UV, 1.0 - UV) * size / size.x;
		float edge = 1.0 - smoothstep(0.055, 0.068, min(m.x, m.y));
		vec2 p = (UV - 0.5) * size;
		float a = atan(p.y, p.x) / 6.28318;
		float n = grade == 1 ? 1.0 : 2.0;
		float run = pow(1.0 - fract(a * n - TIME * (0.35 + 0.12 * float(grade))), 3.5);
		float slant = pow(max(0.0, sin((UV.x + UV.y * 0.6 - TIME * 0.45) * 4.2)), 24.0); // 카드를 비스듬히 지나가는 빛
		vec3 col = grade == 1 ? vec3(0.08, 0.42, 1.0) : grade == 2 ? mix(vec3(0.9, 0.08, 0.8), vec3(0.5, 0.2, 1.0), run) : mix(vec3(1.0, 0.72, 0.15), hsv(a * 2.0 - TIME * 0.5), 0.45);
		vec2 g = floor(UV * vec2(26.0, 36.0));
		float tw = step(0.93, hash(g)) * pow(0.5 + 0.5 * sin(TIME * 3.0 + hash(g + 3.0) * 40.0), 12.0) * (1.0 - smoothstep(0.1, 0.5, length(fract(UV * vec2(26.0, 36.0)) - 0.5)));
		vec3 e = col * edge * (0.1 * float(grade) + run * (1.4 + 0.5 * float(grade))) + vec3(1.0) * edge * pow(run, 4.0);
		e += (grade > 1 ? 0.5 : 0.22) * slant * mix(vec3(1.0), col, 0.4);
		if (grade > 1) e += tw * mix(vec3(1.0), col, 0.3) * (grade == 3 ? 2.2 : 1.5);
		EMISSION += e * (1.0 - off);
	}
	ROUGHNESS = mix(0.55, 0.3, holo);
	SPECULAR = 0.4;
}
