shader_type spatial;
// 돋보기 알: 뒤의 화면을 가운데 쪽으로 당겨 크게 보여 준다
render_mode unshaded, shadows_disabled;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform vec2 mid = vec2(0.5);
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	if (r > 1.0) discard;
	vec2 at = mid + (SCREEN_UV - mid) * mix(0.42, 0.62, r * r);
	ALBEDO = texture(screen, at).rgb * 1.08 + vec3(0.25) * smoothstep(0.12, 0.0, abs(length(q - vec2(-0.1, 0.1)) - 0.85)) * step(q.y, -0.25) * step(q.x, 0.0);
}
