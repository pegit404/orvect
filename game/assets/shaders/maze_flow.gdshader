shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform vec4 tint : source_color;
uniform float phase;

void fragment() {
	float edge = abs(UV.y * 2.0 - 1.0);
	float x = UV.x * 4.0;
	float tip = fract(x + edge * 0.28);
	float arrow = smoothstep(0.22, 0.29, tip) * (1.0 - smoothstep(0.50, 0.58, tip));
	float wave = pow(max(0.0, cos(TAU * (UV.x - phase))), 3.0);
	float rails = 1.0 - smoothstep(0.015, 0.075, abs(edge - 0.89));
	float signal_light = arrow * (1.0 - smoothstep(0.58, 0.75, edge)) + rails * 0.65;
	ALBEDO = tint.rgb * (1.3 + wave * 3.6) * signal_light;
	ALPHA = 1.0;
}
