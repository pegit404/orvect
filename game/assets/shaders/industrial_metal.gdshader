shader_type spatial;
// 人類工業材質：塗裝、面板接縫、掉漆、鏽蝕與油汙。以物件座標計算，不需要 UV。
#include "res://assets/shaders/noise.gdshaderinc"

uniform vec3 paint_color : source_color = vec3(0.6, 0.58, 0.53);
uniform vec3 metal_color : source_color = vec3(0.42, 0.42, 0.43);
uniform vec3 rust_color : source_color = vec3(0.36, 0.17, 0.08);
uniform vec2 panel_size = vec2(0.7, 0.45);
uniform float wear : hint_range(0.0, 1.0) = 0.45;
uniform float rust : hint_range(0.0, 1.0) = 0.35;
uniform bool hazard_stripes = false;
uniform bool flat_shading = true;

varying vec3 local_position;
varying vec3 local_normal;

void vertex() {
	vec3 model_scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	local_position = VERTEX * model_scale;
	local_normal = NORMAL;
}

void fragment() {
	if (flat_shading) {
		vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		NORMAL = dot(face, VIEW) < 0.0 ? -face : face;
	}
	vec3 axis = abs(local_normal);
	vec2 uv = axis.x > axis.y && axis.x > axis.z ? local_position.zy : (axis.y > axis.z ? local_position.xz : local_position.xy);
	vec2 grid = uv / panel_size;
	vec2 cell = floor(grid);
	vec2 edge = min(fract(grid), 1.0 - fract(grid)) * panel_size;
	float pixel = max(length(fwidth(uv)), 0.0001);
	float seam = (1.0 - smoothstep(0.002, 0.005 + pixel * 0.6, min(edge.x, edge.y))) * (1.0 - smoothstep(0.012, 0.05, pixel));

	float tone = 0.88 + 0.18 * hash13(vec3(cell, 3.0));
	float grime = fbm3(local_position * 1.6 + 5.0);
	// 遠處淡化細節，避免閃爍雜點。
	float detail = mix(fbm3(local_position * 6.0), 0.45, smoothstep(0.04, 0.16, pixel));
	float chipped = smoothstep(0.78 - wear * 0.3, 0.82 - wear * 0.3, detail + seam * 0.1);
	float rusted = smoothstep(0.62 - rust * 0.2, 0.8 - rust * 0.2, fbm3(local_position * 2.6 + 19.0)) * rust;

	vec3 paint = paint_color * tone;
	if (hazard_stripes) {
		paint = mix(vec3(0.02), paint, smoothstep(0.48, 0.52, abs(fract((uv.x + uv.y) / 0.36) * 2.0 - 1.0)));
	}
	vec3 color = mix(paint, metal_color, chipped);
	color = mix(color, rust_color, rusted);
	color *= mix(1.1, 0.55, smoothstep(0.35, 0.75, grime));
	ALBEDO = color * (1.0 - seam * 0.5);
	METALLIC = mix(0.15, 0.85, chipped) * (1.0 - rusted);
	ROUGHNESS = clamp(mix(0.62, 0.38, chipped) + rusted * 0.35 + (grime - 0.5) * 0.3, 0.2, 1.0);
}
