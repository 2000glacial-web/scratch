shader_type spatial;
// 카드 인쇄면. 반짝과 대박은 기울기와 시간에 따라 무지갯빛이 지나간다
render_mode cull_back;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float gain = 0.5;
uniform float holo = 0.0;
uniform float off = 0.0; // 아직 없는 카드
uniform float flash = 0.0;

vec3 hsv(float h) { return clamp(abs(fract(h + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }

void fragment() {
	vec2 dx = dFdx(UV) / 3.0, dy = dFdy(UV) / 3.0;
	vec3 c = vec3(0.0);
	for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) c += texture(tex, UV + dx * float(i) + dy * float(j)).rgb;
	c /= 9.0;
	float l = dot(c, vec3(0.3, 0.6, 0.1));
	float band = UV.x * 0.8 + UV.y * 0.5 - TIME * 0.22 + dot(NORMAL, vec3(1.5, 1.0, 0.0));
	float s = pow(0.5 + 0.5 * sin(band * 9.0), 4.0);
	c = mix(c, c * 0.75 + hsv(band) * 0.45, holo * (0.25 + 0.45 * s));
	c = mix(c, vec3(0.045, 0.06, 0.12) * (1.0 - 0.45 * smoothstep(0.3, 0.9, 1.0 - l)), off);
	ALBEDO = c * gain;
	EMISSION = c * (flash * 0.9 + holo * s * 0.1 * (1.0 - off));
	ROUGHNESS = mix(0.55, 0.3, holo);
	SPECULAR = 0.4;
}
