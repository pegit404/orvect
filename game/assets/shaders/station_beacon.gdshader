shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec3 signal_color : source_color;
uniform vec2 energy_range;
uniform float phase;
uniform bool strobe;
varying flat float offset;

void vertex() {
	// 六組塔體錯峰，底部燈比塔頂再偏移半個週期。
	offset = float(INSTANCE_ID % 6) * TAU / 6.0 + (VERTEX.y < 0.0 ? PI : 0.0);
}

float flash(float t) {
	return smoothstep(0.0, 0.045, t) * (1.0 - smoothstep(0.17, 0.25, t));
}

void fragment() {
	float t = mod(phase + offset, TAU);
	float intensity = strobe ? flash(t - 0.2) + flash(t - 0.7) : 0.5 + 0.5 * sin(t);
	ALBEDO = signal_color * mix(energy_range.x, energy_range.y, intensity);
}
