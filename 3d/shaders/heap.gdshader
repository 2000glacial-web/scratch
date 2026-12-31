shader_type spatial;
// 돈더미 겉에 얹힌 돈. 자리(x, z)는 붙박이이고, 언덕이 자라면 그 위로 떠오른다
render_mode skip_vertex_transform, cull_back;
#include "res://shaders/heap.gdshaderinc"
uniform sampler2D tex : source_color, filter_nearest_mipmap, hint_default_white;
uniform vec3 tint = vec3(1.0);
uniform vec2 rep = vec2(1.0);
uniform float metal = 0.0;
uniform float rough = 0.8;
uniform float glow = 0.0;
uniform vec2 band = vec2(0.0, 1.0); // 이 모양이 차지하는 몫
uniform float sorted = 0.0;
uniform float few = 1.0; // 돈이 적을 때 보일 만큼만
uniform float jitter = 0.0;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float pick = INSTANCE_CUSTOM.x;
	float ang = atan(o.z - hill.y, max(o.x - hill.x, 0.001)) / PI + 0.5;
	pick = mix(pick, clamp(ang * 1.3 - 0.2 + (pick - 0.5) * 0.06, 0.0, 0.9999), sorted);
	float h = height(o.xz);
	if (h <= 0.0 || pick < band.x || pick >= band.y || INSTANCE_CUSTOM.y > few) {
		VERTEX = vec3(0.0, 0.0, 1000.0);
	} else {
		vec3 n = slope(o.xz);
		vec3 t = normalize(cross(vec3(0.0, 0.0, 1.0), n));
		mat3 m = mat3(-t, n, cross(n, t));
		if (dot(m[0], vec3(1.0, 0.0, 0.0)) < 0.0) {
			m[0] = -m[0];
			m[2] = -m[2];
		}
		mat3 b = m * mat3(MODEL_MATRIX);
		vec3 w = vec3(o.x, h + INSTANCE_CUSTOM.z * 0.02 + jitter * 0.05 * abs(sin(TIME * 30.0 + INSTANCE_CUSTOM.y * 90.0)), o.z) + b * VERTEX;
		VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
		NORMAL = normalize((VIEW_MATRIX * vec4(b * NORMAL, 0.0)).xyz);
	}
	UV = UV * rep;
}

void fragment() {
	ALBEDO = texture(tex, UV).rgb * tint;
	METALLIC = metal;
	ROUGHNESS = rough;
	EMISSION = tint * glow;
}
