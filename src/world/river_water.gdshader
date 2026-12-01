shader_type spatial;
render_mode cull_disabled;

uniform float motion = 1.0;

varying vec2 water_position;
varying vec3 depth_colour;

void vertex() {
	water_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	depth_colour = COLOR.rgb;
}

void fragment() {
	vec2 p = water_position;
	float long_ripple = sin(p.x * 0.39 + p.y * 0.27 + sin(p.y * 0.12 + TIME * motion * 0.42) * 2.2);
	float cross_ripple = sin(p.x * 1.46 - p.y * 0.51 + TIME * motion * 0.74);
	float shimmer = smoothstep(0.49, 0.84, long_ripple * 0.67 + cross_ripple * 0.33);
	vec3 water = depth_colour * vec3(0.73, 0.88, 0.90);
	ALBEDO = mix(water, vec3(0.69, 0.84, 0.79), shimmer * 0.09);
	SPECULAR = 0.35;
	ROUGHNESS = 0.26 + cross_ripple * 0.034;
}
