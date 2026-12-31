shader_type spatial;
// 돈더미의 속: 겉의 돈 사이로 비치는 어두운 언덕
render_mode skip_vertex_transform;
#include "res://shaders/heap.gdshaderinc"
uniform vec3 tint = vec3(0.45, 0.28, 0.07);
varying vec3 at;

void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = height(o.xz);
	at = vec3(o.x, h, o.z);
	VERTEX = (VIEW_MATRIX * vec4(o.x, h - 0.012, o.z, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(slope(o.xz), 0.0)).xyz);
}

void fragment() {
	if (at.y < 0.0) {
		discard;
	}
	vec2 c = floor(at.xz * 45.0);
	float n = fract(sin(dot(c, vec2(12.9, 78.2))) * 43758.5);
	ALBEDO = tint * (0.45 + 0.75 * n);
	METALLIC = 0.2;
	ROUGHNESS = 0.6;
}
