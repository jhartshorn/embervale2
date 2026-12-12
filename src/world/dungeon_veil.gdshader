shader_type spatial;
render_mode unshaded, cull_disabled;

// Concentric echoes of the survey bell run through each open threshold.
uniform float motion = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float t = TIME * motion * 0.6;
	float r = length(p);
	float drift = 0.034 * sin(11.0 * p.y + t) + 0.024 * sin(19.0 * p.x - t);
	float echo = 0.5 + 0.5 * cos(23.0 * (r + drift) - t);
	float band = smoothstep(0.78, 1.0, echo);
	float rim = smoothstep(0.70, 0.96, r);
	float core = 1.0 - smoothstep(0.0, 0.36, r);
	vec3 lagoon = mix(vec3(0.045, 0.16, 0.25), vec3(0.13, 0.62, 0.63), 0.3 * echo + 0.7 * r);
	ALBEDO = lagoon + vec3(0.52, 0.85, 0.76) * (0.38 * band + 0.60 * rim + core);
}
