shader_type spatial;
// 납작한 판 위에 깊은 구멍을 그린다: 시선을 구멍 안으로 이어서 벽과 바닥 중 먼저 닿는 곳의 색을 칠한다
render_mode unshaded, shadows_disabled;
uniform float deep = 0.1; // 판 반지름에 견준 깊이
uniform float moon = 0.0; // 다 뚫리면 바닥에서 달빛이 든다
uniform float lit = 1.0;
varying vec3 eye;
varying vec3 pos;

void vertex() {
	pos = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float rnd(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 cell = (floor(UV * 30.0) + 0.5) / 15.0 - 1.0;
	float edge = 0.86 + 0.1 * rnd(floor(vec2(atan(cell.y, cell.x) * 3.0, 1.0)));
	if (length(cell) > edge) {
		discard;
	}
	vec3 d = normalize(pos - eye);
	vec2 o = pos.xz;
	float r = 0.24;
	float a = dot(d.xz, d.xz);
	float b = dot(o, d.xz);
	float c = dot(o, o) - r * r;
	float wall = (-b + sqrt(max(0.0, b * b - a * c))) / max(a, 0.0001);
	float bottom = deep / max(0.001, -d.y);
	float t = min(wall, bottom);
	vec3 h = pos + d * t;
	float down = -h.y;
	vec3 dirt = mix(vec3(0.30, 0.18, 0.09), vec3(0.16, 0.10, 0.07), step(0.5, rnd(floor(vec2(atan(h.z, h.x) * 5.0, down * 40.0)))));
	if (bottom < wall) {
		dirt = mix(vec3(0.36, 0.23, 0.12), vec3(0.24, 0.15, 0.08), step(0.5, rnd(floor(h.xz * 50.0))));
		dirt = mix(dirt, vec3(0.55, 0.8, 1.0), moon);
	}
	float shade = 0.34 * exp(-down * 8.0) * lit;
	vec3 col = dirt * mix(shade, 1.0, moon * step(bottom, wall));
	col += vec3(0.16, 0.34, 0.55) * moon * floor(smoothstep(0.02, 0.32, down) * 5.0) / 5.0;
	ALBEDO = col;
}
