shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

// GLB 的尾焰頂點使用模型座標；由腳本讀取每個噴口的包圍盒。
uniform vec3 nozzle_center;
uniform float plume_length = 1.0;
uniform float extension = 0.13;
uniform float intensity = 0.12;
uniform float flow_phase = 0.0;
uniform float side_phase = 0.0;
uniform float thrust = 0.0;
varying float axial;
varying vec2 radial;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0)), f.x), f.y);
}

void vertex() {
	axial = clamp((VERTEX.z - nozzle_center.z) / plume_length, 0.0, 1.0);
	radial = VERTEX.xy - nozzle_center.xy;
	// 鎖住噴口，只讓尾端隨推力伸縮；細小波動沿向後方向流動。
	float taper = smoothstep(0.08, 0.95, axial);
	float wave = sin(axial * 22.0 - flow_phase * 5.0 + side_phase);
	VERTEX.xy = nozzle_center.xy + radial * (1.0 + taper * thrust * 0.09 * wave);
	VERTEX.z = nozzle_center.z + axial * plume_length * extension;
}

void fragment() {
	float t = clamp(axial, 0.0, 1.0);
	float angle = atan(radial.y, radial.x + 0.00001) + side_phase;
	// 暫定：沿同一流向疊加細絲與短促亮點，兩側噴口錯開相位。
	float travel = t * 5.0 - flow_phase;
	float stream = noise2(vec2(travel, sin(angle * 3.0) * 2.8));
	float strand = noise2(vec2(travel * 1.6, cos(angle * 4.0) * 2.0));
	float filament = smoothstep(0.39, 0.88, strand + 0.16 * (stream - 0.5));
	float speck = noise2(vec2(travel * 6.0, sin(angle * 5.0) * 3.0));
	float sparks = smoothstep(0.84, 0.98, speck) * thrust * smoothstep(0.07, 0.32, t);

	// 側緣與尾端逐漸消散，避免整圈同時截斷。
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = smoothstep(0.0, 0.84, facing);
	float end = mix(0.59, 1.0, filament);
	float fade = (1.0 - smoothstep(0.04, end, t)) * (1.0 - t);
	float body = 0.54 + 0.35 * stream + 0.37 * filament;
	float heat = smoothstep(0.015, 0.26, t + (stream - 0.5) * 0.065);
	vec3 core = vec3(1.0, 0.21, 0.035);
	vec3 ice = mix(vec3(0.055, 0.31, 1.0), vec3(0.49, 0.91, 1.0), filament);
	ALBEDO = intensity * (mix(core, ice, heat) * body + vec3(0.72, 0.91, 1.0) * sparks);
	ALPHA = clamp(edge * (fade * body + sparks * fade), 0.0, 1.0);
}
