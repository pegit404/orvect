shader_type spatial;
render_mode unshaded;
#include "res://assets/shaders/noise.gdshaderinc"

uniform vec4 tint : source_color;
uniform bool ocean = false;
uniform bool gas_giant = false;
varying vec3 surface;

void vertex() {
	surface = normalize(VERTEX);
}

void fragment() {
	vec3 p = normalize(surface);
	float terrain = fbm3(p * 3.2 + 7.0);
	float detail = fbm3(p * 11.0 + 3.0);
	vec3 base = tint.rgb * (0.42 + terrain * 0.72 + detail * 0.35);
	if (ocean) {
		base = mix(vec3(0.018, 0.135, 0.39), vec3(0.14, 0.42, 0.25), smoothstep(0.47, 0.53, terrain));
		base = mix(base, vec3(0.9), smoothstep(0.54, 0.72, detail + abs(p.y) * 0.08));
	} else if (gas_giant) {
		float stripe = sin(p.y * 32.0 + terrain * 4.0 + detail * 1.6);
		base = tint.rgb * (0.72 + stripe * 0.22);
		base = mix(base, vec3(0.96, 0.87, 0.68), smoothstep(0.65, 1.0, stripe) * 0.48);
	} else {
		base *= 0.62 + smoothstep(0.33, 0.61, detail) * 0.65;
	}
	vec3 n = normalize(NORMAL);
	float light = max(0.0, dot(n, normalize(vec3(-0.7, 0.55, 0.52))));
	float rim = pow(1.0 - max(0.0, dot(n, VIEW)), 2.6);
	ALBEDO = base * (0.075 + light * 1.24) + tint.rgb * rim * 0.55;
}
