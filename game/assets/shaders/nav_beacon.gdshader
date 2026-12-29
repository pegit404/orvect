shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

// 編號環面向鏡頭，保留深度測試，避免隔牆看見標記。
void vertex() {
	MODELVIEW_MATRIX = mat4(vec4(1.,0.,0.,0.), vec4(0.,1.,0.,0.),
		vec4(0.,0.,1.,0.), VIEW_MATRIX * MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = max(fwidth(r), 0.005);
	float ring = 1.0 - smoothstep(0.035, 0.035 + aa, abs(r - 0.71));
	float ticks = (1.0 - smoothstep(0.05, 0.05 + aa, min(abs(p.x), abs(p.y))))
		* (1.0 - smoothstep(0.10, 0.10 + aa, abs(r - 0.87)));
	float lines = max(ring, ticks);
	ALBEDO = mix(vec3(0.003, 0.025, 0.014), vec3(0.04, 1.0, 0.28) * 3.4, lines);
	ALPHA = max(lines, 0.9 * (1.0 - smoothstep(0.67, 0.71, r)));
}
