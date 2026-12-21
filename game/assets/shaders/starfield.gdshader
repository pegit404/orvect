shader_type sky;
// 寫實星空：近黑太空、低彩度塵埃帶、疏密不一的星點與太陽，不使用貼圖。
#include "res://assets/shaders/noise.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.085, 0.092, 0.105);
uniform vec3 dust_warm : source_color = vec3(0.56, 0.44, 0.34);
uniform vec3 dust_cold : source_color = vec3(0.3, 0.38, 0.41);

float stars(vec3 dir, float density, float radius) {
	vec3 p = dir * density;
	vec3 cell = floor(p);
	float seed = hash13(cell + 100.0);
	vec3 center = cell + 0.3 + 0.4 * vec3(hash13(cell + 117.0), hash13(cell + 131.0), hash13(cell + 159.0));
	float brightness = pow((seed - 0.75) * 4.0, 3.0);
	return (1.0 - smoothstep(0.0, radius, distance(p, center))) * step(0.75, seed) * (0.12 + brightness);
}

void sky() {
	vec3 band_axis = normalize(vec3(0.35, 0.85, 0.3));
	float band = exp(-pow(dot(EYEDIR, band_axis) * 2.6, 2.0));
	float cloud = fbm3(EYEDIR * 3.0 + 20.0);
	float lanes = fbm3(EYEDIR * 7.0 + 55.0);
	float dust = band * smoothstep(0.32, 0.75, cloud);
	vec3 color = base_color + mix(dust_cold, dust_warm, smoothstep(0.35, 0.65, lanes)) * dust * 0.3;
	color *= 1.0 - 0.65 * band * smoothstep(0.5, 0.68, lanes);
	color += vec3(0.9, 0.93, 1.0) * stars(EYEDIR, 70.0, 0.13);
	color += vec3(0.95, 0.88, 0.8) * stars(EYEDIR, 130.0, 0.19) * (0.35 + band * 0.6);
	if (LIGHT0_ENABLED) {
		float sun = dot(EYEDIR, LIGHT0_DIRECTION);
		color += LIGHT0_COLOR * (smoothstep(0.99975, 0.9999, sun) * 12.0 + pow(max(sun, 0.0), 900.0) * 0.7 + pow(max(sun, 0.0), 40.0) * 0.06);
	}
	COLOR = color;
}
