shader_type spatial;
// 寫實隕石：多層岩色、塵埃與以高度差計算的表面凹凸。
#include "res://assets/shaders/noise.gdshaderinc"

uniform vec3 dark_color : source_color = vec3(0.2, 0.18, 0.165);
uniform vec3 light_color : source_color = vec3(0.5, 0.45, 0.39);

varying vec3 world_position;

float height(vec3 p) {
	return fbm3(p * 0.7) + 0.16 * noise3(p * 4.0);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float h = height(world_position);
	float e = 0.06;
	vec3 slope = (vec3(height(world_position + vec3(e, 0.0, 0.0)), height(world_position + vec3(0.0, e, 0.0)),
		height(world_position + vec3(0.0, 0.0, e))) - h) / e;
	// 遠處減弱凹凸，避免閃爍。
	float strength = 0.5 * (1.0 - smoothstep(60.0, 260.0, length(VERTEX)));
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(slope, 0.0)).xyz * strength);
	ALBEDO = mix(dark_color, light_color, smoothstep(0.35, 0.95, h));
	ROUGHNESS = 0.95;
}
