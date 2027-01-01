shader_type spatial;
// 지폐와 다발: 위아래 면에만 그림, 옆면은 종이 단면
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float gain = 0.5;
uniform float holo = 0.0;
varying vec3 n;
varying vec3 at;
void vertex() { n = NORMAL; at = VERTEX; }
void fragment() {
	vec3 c = texture(tex, vec2(at.x / 0.19 + 0.5, at.z / 0.09 + 0.5)).rgb;
	if (abs(n.y) < 0.5) c = mix(vec3(0.75, 0.73, 0.62), vec3(0.4, 0.42, 0.34), step(0.5, fract(at.y * 300.0)));
	ALBEDO = c * gain;
	ROUGHNESS = 0.85;
}
