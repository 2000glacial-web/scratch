shader_type spatial;
// 카드 한 장. 앞에서 보면 뒷면 무늬(back)가, 뒤집으면 그림(face)이 보인다. curl만큼 오른쪽 아래 모서리가 말려 올라온다
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D face : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D back : source_color, filter_linear_mipmap_anisotropic;
uniform int grade = 0;
uniform float curl = 0.0;
uniform float flash = 0.0;
varying float shade;

vec3 hsv(float h) { return clamp(abs(fract(h + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }

void vertex() {
	shade = 1.0;
	if (curl > 0.0) {
		vec2 d = normalize(vec2(-1.0, 1.15));
		float s = dot(VERTEX.xy - vec2(0.125, -0.175), d);
		float arc = curl * 0.43 - s;
		const float R = 0.028;
		if (arc > 0.0) {
			float a = min(arc / R, PI);
			float to = curl * 0.43 - R * sin(a) + max(0.0, arc - PI * R);
			VERTEX.xy += d * (to - s);
			VERTEX.z += R * (1.0 - cos(a));
			shade = 0.62 + 0.38 * abs(cos(a));
		} else shade = 1.0 - 0.45 * exp(arc / 0.02);
	}
}

void fragment() {
	vec3 c;
	if (FRONT_FACING) c = texture(back, UV).rgb;
	else {
		vec2 uv = vec2(1.0 - UV.x, UV.y);
		c = texture(face, uv).rgb;
		if (grade > 1) {
			float band = uv.x * 0.8 + uv.y * 0.5 - TIME * 0.22;
			float s = pow(0.5 + 0.5 * sin(band * 9.0), 4.0);
			vec2 m = min(uv, 1.0 - uv) * vec2(1.0, 1.4);
			float edge = 1.0 - smoothstep(0.045, 0.055, min(m.x, m.y));
			vec3 col = grade == 2 ? hsv(band * 1.3) : grade == 3 ? vec3(1.0, 0.75, 0.25) : vec3(1.0);
			c = mix(c, c * 0.8 + col * 0.4, (0.15 + 0.35 * s) * (edge > 0.0 ? 1.0 : grade == 4 ? 0.0 : 0.45));
			c += col * edge * s * (grade > 2 ? 0.9 : 0.4);
		}
	}
	ALBEDO = c * shade * (1.0 + flash);
}
