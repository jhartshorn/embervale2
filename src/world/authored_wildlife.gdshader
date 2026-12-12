shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

// One batch per family. UV encodes a signed leg pair, neck, tail or firefly.
// UV2 is the hinge in the animal's local sagittal plane.
uniform float motion = 1.0;
uniform float dusk = 0.0;
varying float glow;

vec2 turn(vec2 v, float a) {
	float s = sin(a), c = cos(a);
	return mat2(vec2(c, s), vec2(-s, c)) * v;
}

void vertex() {
	float t = TIME * motion;
	float phase = INSTANCE_CUSTOM.r * 6.283185;
	float gait = INSTANCE_CUSTOM.g;
	float graze = INSTANCE_CUSTOM.b;
	float step_cycle = t * (8.1 + 0.62 * sin(phase)) + phase;
	float swing = sin(step_cycle) * gait;
	if (abs(UV.x) == 1.0) {
		float angle = swing * UV.x * UV.y;
		VERTEX.xy = turn(VERTEX.xy - UV2, angle) + UV2;
		VERTEX.y += max(0.0, cos(step_cycle) * UV.x) * gait * 0.09;
		NORMAL.xy = turn(NORMAL.xy, angle);
	} else if (UV.x == 2.0) {
		float lower = smoothstep(-0.3, 0.72, sin(t * 1.35 + phase));
		float angle = -UV.y * graze * lower + 0.045 * motion * sin(t * 3.4 + phase);
		VERTEX.xy = turn(VERTEX.xy - UV2, angle) + UV2;
		NORMAL.xy = turn(NORMAL.xy, angle);
	} else if (UV.x == 3.0) {
		float wag = sin(t * 4.1 + phase) * UV.y * motion;
		VERTEX.xz = turn(VERTEX.xz - UV2, wag) + UV2;
		NORMAL.xz = turn(NORMAL.xz, wag);
	}
	glow = 0.0;
	if (UV.x == 4.0) {
		float spark = smoothstep(-0.72, 0.3, sin(t * 1.7 + phase));
		glow = spark * dusk;
		VERTEX *= glow;
		VERTEX += vec3(0.77 * sin(phase + t * 0.96), 0.35 * sin(phase + t * 1.25),
				0.68 * cos(t + phase * 2.1)) * motion;
	} else {
		VERTEX.y += gait * abs(sin(step_cycle)) * 0.037;
		COLOR.rgb *= 0.83 + 0.29 * INSTANCE_CUSTOM.a;
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * glow * 2.4;
	ROUGHNESS = 0.92;
}
