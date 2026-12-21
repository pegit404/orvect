shader_type spatial;
// 失落文明材質：玄武岩、青銅鑲嵌與殘存的冷光刻紋。刻紋沿著直立面的中線排列。
#include "res://assets/shaders/noise.gdshaderinc"

uniform vec3 stone_color : source_color = vec3(0.2, 0.195, 0.19);
uniform vec3 bronze_color : source_color = vec3(0.55, 0.4, 0.22);
uniform vec3 glyph_color : source_color = vec3(0.62, 0.95, 0.9);
uniform float glyph_size = 5.0;
uniform float glyph_energy = 1.6;
uniform float glyph_presence : hint_range(0.0, 1.0) = 0.5;

varying vec3 local_position;
varying vec3 local_normal;
varying float instance_seed;

void vertex() {
	vec3 model_scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	local_position = VERTEX * model_scale;
	local_normal = NORMAL;
	instance_seed = hash13(floor(MODEL_MATRIX[3].xyz * 3.0) + 500.0) * 40.0;
}

void fragment() {
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(face, VIEW) < 0.0 ? -face : face;
	vec3 flat_local = normalize((inverse(MODEL_MATRIX) * INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);

	vec3 p = local_position / glyph_size;
	float weather = fbm3(p * 2.2 + instance_seed);
	float fine = fbm3(p * 9.0 + instance_seed);
	float layers = noise3(vec3(p.x * 0.6, p.y * 9.0, p.z * 0.6) + instance_seed);
	vec3 color = stone_color * (0.45 + 0.75 * weather + 0.35 * (fine - 0.5) + 0.25 * (layers - 0.5));
	float metal = 0.0;
	float rough = 0.7 + 0.25 * fine;
	vec3 glow = vec3(0.0);

	if (abs(flat_local.y) < 0.5) {
		vec3 tangent = normalize(cross(vec3(0.0, 1.0, 0.0), flat_local));
		vec2 uv = vec2(dot(p, tangent), p.y);
		float id_y = floor(uv.y);
		vec2 f = vec2(uv.x, fract(uv.y) - 0.5);
		float aa = max(length(fwidth(uv)), 0.0001);
		float face_id = floor(atan(flat_local.z, flat_local.x) * 3.0 + 0.5);
		float near_fade = 1.0 - smoothstep(0.02, 0.09, aa);
		// 兩側青銅鑲線，風化處剝落。
		float inlay = 1.0 - smoothstep(0.012, 0.02 + aa, abs(abs(uv.x) - 0.4));
		inlay *= smoothstep(0.34, 0.46, weather) * near_fade;
		color = mix(color, bronze_color * (0.6 + 0.6 * fine), inlay);
		metal = inlay * 0.8;
		rough = mix(rough, 0.42, inlay);
		// 刻紋：左右對稱的巢狀六角斷線，加上一條中軸。
		vec2 m = abs(f);
		float hex = max(m.x * 0.866 + m.y * 0.5, m.y) * 11.0;
		float ring = floor(hex);
		float sector = floor(atan(f.y, m.x) / PI * 3.0 + 1.5);
		float key = id_y + face_id * 7.0 + floor(instance_seed);
		float lit = step(0.45, hash13(vec3(ring + 11.0, sector + 23.0, key + 101.0)));
		float line = 1.0 - smoothstep(0.1, 0.15 + aa * 11.0, abs(fract(hex) - 0.5));
		float mark = line * lit * step(1.0, ring) * step(ring, 3.0);
		float axis_line = (1.0 - smoothstep(0.008, 0.012 + aa, m.x)) * step(m.y, 0.46);
		mark = max(mark, axis_line * step(0.5, hash13(vec3(key, 3.0, 5.0)))) * near_fade;
		float carved = step(0.45, hash13(vec3(key + 7.0, 61.0, 13.0)));
		float alive = step(1.0 - glyph_presence, hash13(vec3(key + 60.0, 30.0, 9.0)));
		mark *= max(carved, alive);
		color *= 1.0 - mark * 0.6;
		glow = glyph_color * mark * alive * glyph_energy * smoothstep(0.32, 0.55, weather) * (0.8 + 0.2 * sin(TIME * 0.6 + key));
		// 遠處看不清刻紋時，改以平均亮度呈現。
		glow += glyph_color * glyph_presence * glyph_presence * glyph_energy * 0.2 * (1.0 - near_fade);
	}
	ALBEDO = color;
	METALLIC = metal;
	ROUGHNESS = rough;
	EMISSION = glow;
}
