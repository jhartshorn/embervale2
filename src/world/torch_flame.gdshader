shader_type spatial;
render_mode unshaded;

instance uniform float flame_phase = 0.0;
instance uniform float flame_time = 0.0;
instance uniform float flame_motion = 0.0;

void vertex() {
	if (UV.y > 0.5) {
		float age = fract(flame_time * 0.77 + flame_phase * 0.29 + UV.x);
		float glow = smoothstep(0.0, 0.19, age) * (1.0 - smoothstep(0.51, 1.0, age));
		float heading = UV.x * TAU + flame_phase + age * 1.4;
		vec2 drift = vec2(cos(heading), sin(heading)) * (0.13 + age * 0.24);
		VERTEX *= glow * flame_motion;
		VERTEX += vec3(drift.x, 0.39 + age * 0.96, drift.y);
	} else {
		float time = flame_time + flame_phase;
		float height = VERTEX.y;
		float weight = smoothstep(0.025, 0.72, height) * flame_motion;
		float roll = time * 7.2 - height * 5.5 + UV.x;
		float lick = time * 11.1 - height * 8.0 - UV.x;
		VERTEX.x += weight * (sin(roll) * 0.095 + sin(lick) * 0.035);
		VERTEX.z += weight * (cos(roll * 0.84) * 0.085 + sin(lick) * 0.028);
		VERTEX.y += weight * (sin(roll * 0.71) * 0.079 + cos(lick) * 0.044);
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
