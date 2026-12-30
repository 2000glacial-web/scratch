shader_type spatial;
uniform sampler2D strip : source_color, filter_linear_mipmap, repeat_enable;
uniform float pos = 0.0;
uniform float blur = 0.0;
uniform float span = 0.92; // 위아래로 보이는 칸 수의 절반
uniform float power = 1.0;

void fragment() {
	// 둥근 릴처럼 위아래가 눌려 보이게
	float a = (UV.y - 0.5) * 2.0;
	float y = asin(clamp(a * 0.92, -1.0, 1.0)) / 1.17;
	float v = (pos + 0.5 + y * span) / 22.0;
	vec3 c = texture(strip, vec2(UV.x, v)).rgb;
	if (blur > 0.0) {
		for (int i = 1; i < 5; i++) c += texture(strip, vec2(UV.x, v + float(i) * blur * 0.0055)).rgb;
		c /= 5.0;
	}
	float sh = 1.0 - a * a * 0.75;
	ALBEDO = c * sh * 0.25;
	EMISSION = c * sh * 0.5 * power;
	ROUGHNESS = 0.6;
}
