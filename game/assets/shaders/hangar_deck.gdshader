shader_type spatial;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 paint : source_color;
uniform float metal;
uniform float finish;
varying vec3 location;
varying vec3 axis;

void vertex() {
	location = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	axis = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(axis);
	vec3 weight = pow(abs(n), vec3(6.0));
	weight /= dot(weight, vec3(1.0));
	vec3 p = location * 0.23;
	float grain = dot(weight, vec3(texture(wear,p.zy).r, texture(wear,p.xz).r, texture(wear,p.xy).r));
	// 只讓低處的水平甲板積水，使用連續的世界座標跨越板件。
	float pools = texture(wear, location.xz * vec2(0.061,0.108)).r;
	float wet = smoothstep(0.535,0.585,pools + 0.09*(grain-0.5)) * smoothstep(0.94,0.99,n.y)
			* (1.0-smoothstep(0.18,0.25,location.y));
	vec2 a = texture(relief,p.zy).rg * 2.0 - 1.0;
	vec2 b = texture(relief,p.xz).rg * 2.0 - 1.0;
	vec2 c = texture(relief,p.xy).rg * 2.0 - 1.0;
	vec3 detail = weight.x*vec3(0.0,-a.y,a.x) + weight.y*vec3(b.x,0.0,-b.y) + weight.z*vec3(c.x,-c.y,0.0);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX)*detail*mix(0.24,0.02,wet));
	ALBEDO = paint.rgb * (0.91+0.18*grain) * mix(1.0,0.38,wet);
	METALLIC = mix(metal,0.05,wet);
	ROUGHNESS = mix(clamp(finish*0.65+grain*0.45,0.24,0.88),0.065,wet);
	SPECULAR = mix(0.5,0.38,wet);
}