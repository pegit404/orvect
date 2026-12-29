shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.06, 0.50, 1.0, 1.0);
uniform float flow_speed = 18.0;
uniform float pulse_frequency = 12.0;
uniform float emission_power = 4.0;
uniform float age = 0.0;
uniform float duration = 0.95;

void vertex() {
	// 固定兩端，只將寬度軸轉向鏡頭，從側面看也能保留白芯。
	vec3 along = MODELVIEW_MATRIX[1].xyz;
	vec3 across = cross(along, -MODELVIEW_MATRIX[3].xyz);
	if (dot(across, across) > 0.000001) {
		MODELVIEW_MATRIX[0].xyz = normalize(across);
	}
}

void fragment() {
	float t = clamp(age / duration, 0.0, 1.0);
	float d = abs(UV.x * 2.0 - 1.0) / (1.0 - 0.55*t);
	float phase = (1.0 - UV.y) * pulse_frequency - age * flow_speed;
	float wave = 0.75 + 0.25 * sin(phase);
	float core = 1.0 - smoothstep(0.045, 0.135, d);
	float halo = exp(-4.7 * d * d) * (1.0 - smoothstep(0.7, 1.0, d));
	float pulse = pow(wave, 4.0);
	vec3 plasma = glow_color.rgb * halo * (0.24 + pulse);
	ALBEDO = (plasma + core_color.rgb * core * wave) * emission_power;
	ALPHA = (1.0 - t) * (1.0 - t) * smoothstep(0.0, 0.055, UV.y);
}
