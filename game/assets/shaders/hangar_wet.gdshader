shader_type spatial;
uniform sampler2D base : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color;
varying vec3 world;
varying float up;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	up = (MODEL_NORMAL_MATRIX * NORMAL).y;
}
void fragment() {
	vec2 p = world.xz;
	float grain = texture(wear,p*0.074).r;
	float water = texture(wear,p*vec2(0.015,0.026)).r;
	float wet = smoothstep(0.565,0.622,water+0.08*(grain-0.5))*smoothstep(0.94,0.999,up);
	vec3 surface = texture(orm,UV).rgb;
	ALBEDO = texture(base,UV).rgb*tint.rgb*mix(1.0,0.62,wet);
	ROUGHNESS = mix(clamp(surface.g+0.32*(grain-0.5),0.22,0.96),0.065,wet);
	METALLIC = mix(surface.b,0.0,wet);
	vec2 slope = texture(relief,p*0.074).rg*2.0-1.0;
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(slope.x,0.0,-slope.y)*mix(0.31,0.012,wet));
}