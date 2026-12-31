shader_type canvas_item;
// 화면 전체에 옛날 게임기 느낌: 색 수 줄이기 + 점무늬, 따뜻한 빛/차가운 그림자, 가장자리 어둡게
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform vec2 grid = vec2(960.0, 540.0);
uniform float depth = 40.0;
uniform float dither = 1.0;
uniform float tone = 1.0;
uniform float flash = 0.0;
uniform float tipsy = 0.0; // 취함: 둘로 겹쳐 보인다
uniform float sleepy = 0.0; // 졸림: 위아래에서 눈꺼풀이 내려온다
uniform float white = 0.0; // 엔딩의 새벽빛
uniform float black = 0.0; // 기절
uniform float tt = 0.0;

const float B[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void fragment() {
	vec2 at = SCREEN_UV + tipsy * vec2(sin(SCREEN_UV.y * 9.0 + tt * 1.7), cos(SCREEN_UV.x * 7.0 + tt * 1.3)) * 0.005;
	vec3 c = texture(screen, at).rgb;
	if (tipsy > 0.0) {
		vec2 o = vec2(0.011 + 0.008 * sin(tt * 1.1), 0.004 * sin(tt * 0.8)) * tipsy;
		c = c * 0.4 + texture(screen, at + o).rgb * 0.3 + texture(screen, at - o).rgb * 0.3;
	}
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 cool = c * vec3(0.84, 1.03, 1.07) + vec3(0.0, 0.012, 0.014);
	vec3 warm = c * vec3(1.06, 1.0, 0.9);
	c = mix(c, mix(cool, warm, smoothstep(0.08, 0.5, l)), tone);
	vec2 q = UV - 0.5;
	c *= 1.0 - dot(q, q) * 0.75;
	float lid = abs(q.y + 0.12 * q.x * q.x) * 2.0;
	c *= 1.0 - sleepy * 0.35;
	c *= 1.0 - smoothstep(1.0 - sleepy * 0.5, 1.12 - sleepy * 0.32, lid) * step(0.01, sleepy);
	c = mix(c, vec3(1.0, 0.93, 0.78), white);
	c *= 1.0 - black;
	c += flash * vec3(1.0, 0.85, 0.5) * 0.35;
	ivec2 p = ivec2(floor(UV * grid));
	float t = (B[(p.y % 4) * 4 + p.x % 4] + 0.5) / 16.0 - 0.5;
	vec3 d = floor(c * depth + t + 0.5) / depth;
	COLOR = vec4(mix(c, d, dither), 1.0);
}
