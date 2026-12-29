shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform float heat = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = atan(p.y, p.x);
	float r = length(p) * (1.0 + 0.09 * sin(11.0*a) + 0.045 * sin(23.0*a));
	float rim = 1.0 - smoothstep(0.0, 0.17, abs(r - 0.51));
	float core = 1.0 - smoothstep(0.0, 0.49, r);
	ALBEDO = vec3(0.018, 0.007, 0.003) + vec3(1.0, 0.21, 0.025) * rim * (0.21 + 3.0 * heat) + vec3(0.36, 0.83, 1.0) * core * heat * heat * 5.0;
	ALPHA = 1.0 - smoothstep(0.56, 0.96, r);
}
