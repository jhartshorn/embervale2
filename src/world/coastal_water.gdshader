shader_type spatial;
render_mode cull_disabled;

uniform float motion = 1.0;

varying vec2 surface_position;
varying vec3 depth_colour;

void vertex() {
	surface_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	depth_colour = COLOR.rgb;
}

void fragment() {
	float depth = UV.x;
	float ocean = UV.y;
	float distance_fade = 1.0 - smoothstep(22.0, 61.0, length(VERTEX));
	float tide = TIME * motion;
	vec2 p = surface_position;
	// All spatial periods divide the 128 m streaming origin increment.
	float long_wave = sin((p.x + p.y * 0.5) * (TAU / 16.0) - tide * 0.58);
	float cross_wave = sin((p.x * 0.25 - p.y) * (TAU / 8.0) + tide * 0.86);
	float crests = smoothstep(0.48, 0.90, long_wave * 0.60 + cross_wave * 0.40);
	float fringe = 1.0 - smoothstep(0.025, 0.33, depth);
	float wash = (1.0 - smoothstep(0.18, 0.48, abs(depth - 0.43 - long_wave * 0.14)))
		* smoothstep(-0.45, 0.90, cross_wave) * ocean;
	vec3 water = depth_colour * vec3(0.82, 0.97, 1.04);
	water = mix(water, vec3(0.76, 0.88, 0.82), crests * distance_fade * 0.095);
	ALBEDO = mix(water, vec3(0.83, 0.91, 0.83), distance_fade * (fringe * 0.42 + wash * 0.20));
	ROUGHNESS = 0.28 + long_wave * 0.05 * distance_fade;
	SPECULAR = 0.44;
}
