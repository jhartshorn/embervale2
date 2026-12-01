shader_type spatial;
render_mode depth_draw_never;

float oval(vec2 p) {
	return 1.0 - smoothstep(0.46, 1.0, dot(p, p));
}

void fragment() {
	vec2 p = UV;
	float profile = floor(UV2.x);
	float kind = mod(profile, 4.0);
	float phase = fract(UV2.x) * 8.38;
	float road = UV2.y;
	float band = smoothstep(7.0, 7.65, road);
	if (profile < 4.0) {
		band *= 1.0 - smoothstep(11.9, 12.22, road);
	} else {
		band *= smoothstep(13.67, 14.23, road);
	}

	// Undulate the verge's edge without a separate texture or ground decal.
	vec2 q = p + vec2(sin(p.y * 2.5 + phase) * 0.19, sin(p.x * 2.3 - phase) * 0.15);
	vec2 grain_cell = floor((p + vec2(phase, -phase)) * vec2(19.0, 14.0));
	float grain = fract(52.9829189 * fract(dot(grain_cell, vec2(0.06711056, 0.00583715))));
	vec3 earth;
	float wear;
	if (kind < 0.5) {
		float apron = oval((q - vec2(0.18, 0.05)) / vec2(3.45, 1.6));
		float chips = oval((q - vec2(0.94, -0.42)) / vec2(2.05, 0.94)) * smoothstep(0.86, 0.98, grain);
		earth = mix(COLOR.rgb * vec3(0.80, 0.67, 0.51), vec3(0.73, 0.54, 0.28), chips * 0.63);
		wear = max(apron * 0.61, chips * 0.73);
	} else if (kind < 1.5) {
		float apron = oval((q - vec2(0.12, 0.00)) / vec2(3.05, 1.53));
		vec2 haul = vec2(p.x + 0.52, p.y + 0.18 + sin(p.x * 0.63 + phase) * 0.26);
		float spread = 0.41 + sin(p.x * 1.37 - phase) * 0.055;
		float erosion = mix(0.48, 1.0, smoothstep(-0.3, 0.65, sin(p.x * 1.87 + phase + sign(haul.y))));
		float ruts = oval(vec2(haul.x / 4.6, (abs(haul.y) - spread) / 0.23)) * erosion;
		earth = COLOR.rgb * mix(vec3(0.77, 0.67, 0.55), vec3(0.63, 0.56, 0.46), ruts * 0.31);
		wear = max(apron * 0.51, ruts * 0.59);
	} else {
		float apron = oval(q / vec2(2.7, 1.5));
		float footpath = oval(vec2((q.x + q.y * 0.25) / 0.81, (q.y + 1.58) / 2.12));
		earth = COLOR.rgb * vec3(0.82, 0.74, 0.62);
		wear = max(apron * 0.56, footpath * 0.41);
	}
	ALBEDO = earth * mix(0.86, 1.09, grain);
	ROUGHNESS = 1.0;
	ALPHA = wear * band;
}
