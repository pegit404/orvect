shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec2 edge = abs(UV * 2.0 - 1.0);
	float tint = 1.0 - (1.0 - pow(edge.x, 5.0)) * (1.0 - pow(edge.y, 5.0));
	COLOR = vec4(1.0, 0.025, 0.008, COLOR.a * tint * 0.76);
}
