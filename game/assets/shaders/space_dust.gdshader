shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, shadows_disabled, blend_add, depth_draw_never;
// 讓微塵在攝影機周圍循環出現，提供速度感。

uniform float half_size = 45.0;
varying float fade;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 offset = mod(origin - CAMERA_POSITION_WORLD + half_size, 2.0 * half_size) - half_size;
	fade = 1.0 - smoothstep(half_size * 0.5, half_size, length(offset));
	fade *= smoothstep(2.0, 6.0, length(offset));
	VERTEX = (VIEW_MATRIX * vec4(CAMERA_POSITION_WORLD + offset + VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = vec3(0.75, 0.7, 0.62) * fade * 0.45;
}
