shader_type spatial;
// 당첨 때 퍼지는 빛살(kind 0)과 구슬 칸에서 솟는 빛기둥(kind 1). 굵은 칸으로 찍어 옛날 게임기처럼 보이게 한다
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 tint = vec3(1.0, 0.7, 0.3);
uniform float power = 0.0;
uniform float spin = 0.0;
uniform float hole = 0.0;
uniform float rainbow = 0.0;
uniform float hue = 0.0;
uniform int kind = 0;

vec3 hsv(float h) {
	return clamp(abs(fract(h + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = (floor(UV * 220.0) + 0.5) / 110.0 - 1.0;
	float r = length(p);
	float v;
	float h = hue;
	if (kind == 0) {
		float a = atan(p.y, p.x);
		v = smoothstep(-0.1, 0.5, sin(a * 9.0 + spin)) * step(hole, r) * smoothstep(1.0, hole * 0.7, r);
		h += a / TAU;
	} else {
		v = pow(clamp(UV.y, 0.0, 1.0), 1.6) * (1.0 - abs(p.x) * 0.6);
		h += UV.y * 0.6;
	}
	ALBEDO = mix(tint, hsv(h), rainbow) * 1.4;
	ALPHA = clamp(v * power, 0.0, 1.0);
}
