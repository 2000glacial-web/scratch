shader_type canvas_item;
// 화면 가장자리를 물들인다
uniform vec3 tint = vec3(1.0, 0.05, 0.02);
uniform float power = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	COLOR = vec4(tint, smoothstep(0.45, 1.5, length(p)) * power);
}
