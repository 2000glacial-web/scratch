shader_type canvas_item;
// 화면 전체에 옛날 게임기 느낌: 색 수 줄이기 + 점무늬, 따뜻한 빛/차가운 그림자, 가장자리 어둡게
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform vec2 grid = vec2(960.0, 540.0);
uniform float depth = 40.0;
uniform float dither = 1.0;
uniform float tone = 1.0;
uniform float flash = 0.0;

const float B[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 cool = c * vec3(0.84, 1.03, 1.07) + vec3(0.0, 0.012, 0.014);
	vec3 warm = c * vec3(1.06, 1.0, 0.9);
	c = mix(c, mix(cool, warm, smoothstep(0.08, 0.5, l)), tone);
	vec2 q = UV - 0.5;
	c *= 1.0 - dot(q, q) * 0.75;
	c += flash * vec3(1.0, 0.85, 0.5) * 0.35;
	ivec2 p = ivec2(floor(UV * grid));
	float t = (B[(p.y % 4) * 4 + p.x % 4] + 0.5) / 16.0 - 0.5;
	vec3 d = floor(c * depth + t + 0.5) / depth;
	COLOR = vec4(mix(c, d, dither), 1.0);
}
