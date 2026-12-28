shader_type canvas_item;
render_mode unshaded;
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	COLOR = vec4(0.004,0.009,0.018,0.18*smoothstep(0.38,1.95,dot(d,d)));
}