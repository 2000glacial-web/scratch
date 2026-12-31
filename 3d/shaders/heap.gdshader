shader_type spatial;
// 창고의 돈산 겉에 얹힌 돈. 자리(x, z)는 붙박이이고, 산이 자라면 그 위로 떠오른다
render_mode skip_vertex_transform, cull_back;
#include "res://shaders/mount.gdshaderinc"
uniform sampler2D tex : source_color, filter_nearest_mipmap, hint_default_white;
uniform vec3 tint = vec3(1.0);
uniform vec2 rep = vec2(1.0);
uniform float metal = 0.0;
uniform float rough = 0.8;
uniform float glow = 0.0;
uniform float jitter = 0.0;

varying float shade; // 하나하나 또렷하게 조금씩 다른 밝기

void vertex() {
	shade = mix(0.5, 1.15, INSTANCE_CUSTOM.y);
	vec3 o = MODEL_MATRIX[3].xyz;
	float h = height(o.xz);
	if (h <= 0.0) {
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
		vec3 w = vec3(o.x, h + INSTANCE_CUSTOM.z * 0.05 + jitter * 0.05 * abs(sin(TIME * 30.0 + INSTANCE_CUSTOM.y * 90.0)), o.z) + b * VERTEX;
		VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
		NORMAL = normalize((VIEW_MATRIX * vec4(b * NORMAL, 0.0)).xyz);
	}
	UV = UV * rep;
}

void fragment() {
	ALBEDO = texture(tex, UV).rgb * tint * shade;
	METALLIC = metal;
	ROUGHNESS = rough;
	EMISSION = tint * glow * shade;
}
