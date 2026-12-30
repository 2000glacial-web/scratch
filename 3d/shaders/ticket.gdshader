shader_type spatial;
// 복권: 인쇄면 위에 은박을 덮고, 긁은 곳(mask)만 벗겨 보여 준다
uniform sampler2D paper : source_color, filter_linear;
uniform sampler2D foil : source_color, filter_linear;
uniform sampler2D mask : filter_nearest;
uniform float gold = 0.0;
uniform vec4 area = vec4(0.0273, 0.4063, 0.7422, 0.5625); // 은박 자리: x, y, 너비, 높이

void fragment() {
	// 낮은 해상도에서도 글씨가 또렷하도록 점 하나를 아홉 번 나눠 읽는다
	vec2 dx = dFdx(UV) / 3.0;
	vec2 dy = dFdy(UV) / 3.0;
	vec3 c = vec3(0.0);
	for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) c += texture(paper, UV + dx * float(i) + dy * float(j)).rgb;
	c /= 9.0;
	vec2 m = (UV - area.xy) / area.zw;
	float metal = 0.0;
	if (m.x > 0.0 && m.x < 1.0 && m.y > 0.0 && m.y < 1.0) {
		float k = texture(mask, m).r;
		vec3 f = texture(foil, m).rgb;
		f = mix(f, f * vec3(1.35, 1.0, 0.4), gold);
		float edge = k - texture(mask, m + vec2(0.0, 0.012)).r;
		c = mix(c * (1.0 - 0.35 * clamp(-edge, 0.0, 1.0)), f, step(0.5, k));
		metal = step(0.5, k);
	}
	ALBEDO = c * 0.46;
	ROUGHNESS = mix(0.85, 0.38, metal);
	METALLIC = metal * 0.35;
	SPECULAR = 0.3;
}
