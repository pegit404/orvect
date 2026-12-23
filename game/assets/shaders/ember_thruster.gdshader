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
	float angle = atan(radial.y, radial.x);
	// 相位向尾端移動：等離子條帶與不規則細絲。
	float p = t * 9.0 - flow_phase;
	float stream = noise2(vec2(p, sin(angle * 3.0 + side_phase) * 2.8));
	float fine = noise2(vec2(p * 2.9, cos(angle * 7.0) * 3.0));
	float bands = pow(0.5 + 0.5 * sin(t * 40.0 - flow_phase * 6.283 + stream * 2.0), 5.0);
	float fade = pow(max(1.0 - t, 0.0), 1.35);
	float rim = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.7);
	float structure = 0.32 + stream * 0.48 + fine * 0.22 + bands * 0.34;
	vec3 ice = mix(vec3(0.075, 0.32, 1.0), vec3(0.58, 0.94, 1.0), clamp((1.0-t)*0.7 + bands*0.35, 0.0, 1.0));
	ALBEDO = ice * intensity * (0.75 + structure);
	ALPHA = clamp(fade * structure * (0.24 + 0.76 * rim), 0.0, 1.0);
}
