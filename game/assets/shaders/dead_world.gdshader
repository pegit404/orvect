shader_type spatial;
// 死寂行星：塵土與焦黑盆地，夜面殘留失落文明的幾何燈網。
#include "res://assets/shaders/noise.gdshaderinc"

uniform vec3 sun_direction = vec3(0.63, 0.53, 0.57);

uniform vec3 rim_color : source_color = vec3(0.77, 0.89, 1.0);
uniform float rim_energy : hint_range(0.0, 6.0) = 2.8;

varying vec3 direction;

void vertex() {
	direction = normalize(VERTEX);
}

void fragment() {
	vec3 d = normalize(direction);
	float land = fbm3(d * 3.0 + 7.0);
	float detail = fbm3(d * 14.0 + 3.0);
	vec3 color = mix(vec3(0.075, 0.06, 0.05), vec3(0.36, 0.25, 0.17), smoothstep(0.35, 0.68, land + (detail - 0.5) * 0.3));
	color = mix(color, vec3(0.5, 0.44, 0.38), smoothstep(0.62, 0.78, land) * 0.6);

	// 以斜軸為中心的巨大同心刻痕，只殘存於部分區域。
	vec3 pole = normalize(vec3(0.35, 0.25, 0.9));
	float angle = acos(clamp(dot(d, pole), -1.0, 1.0));
	vec3 side = normalize(cross(pole, vec3(0.0, 1.0, 0.0)));
	float around = atan(dot(d, cross(side, pole)), dot(d, side)) / TAU * 36.0;
	float ring_line = 1.0 - smoothstep(0.03, 0.09, abs(fract(angle * 13.0) - 0.5));
	float spoke = 1.0 - smoothstep(0.02, 0.05, abs(fract(around) - 0.5));
	float grid = max(ring_line, spoke * step(0.5, hash13(vec3(floor(around) + 40.0, floor(angle * 13.0), 2.0))));
	grid *= smoothstep(0.42, 0.6, fbm3(d * 5.0 + 30.0)) * (1.0 - smoothstep(0.7, 1.1, angle));
	color *= 1.0 - grid * 0.35;

	float day = dot(d, normalize(sun_direction));
	float night = 1.0 - smoothstep(-0.12, 0.08, day);
	// 掠射角的冷白亮邊帶動泛光，較寬的微光柔化月面與星空的交界。
	float grazing = 1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float fresnel = pow(grazing, 5.0);
	float sunlit = smoothstep(-0.10, 0.50, day);
	vec3 rim = rim_color * rim_energy * sunlit * (0.24 * fresnel + 0.76 * fresnel * fresnel);

	ALBEDO = color;
	ROUGHNESS = 1.0;
	EMISSION = vec3(0.62, 0.95, 0.9) * grid * night * 0.22 * smoothstep(0.4, 0.7, detail)
		+ rim;
}
