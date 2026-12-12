shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform float motion = 1.0;
varying float lamp;

void vertex() {
	float phase = float(INSTANCE_ID) * 2.39;
	float t = TIME * motion + phase;
	bool coloured_jib = UV.x == 5.0 && INSTANCE_CUSTOM.a > 0.5;
	if (UV.x == 1.0 || UV.x == 4.0 || coloured_jib) COLOR.rgb *= INSTANCE_CUSTOM.rgb;
	if (UV.x == 4.0 && VERTEX.z > 0.0) {
		VERTEX.x += sin(t * 5.0) * 0.20 * motion;
		VERTEX.y += cos(t * 3.3) * 0.08 * motion;
	}
	lamp = UV.x == 2.0 ? 1.0 : 0.0;
	if (UV.x == 3.0) {
		// Broken lines of foam stay on the water while the hull pitches.
		VERTEX.x *= 1.0 + 0.045 * sin(t * 3.5 + VERTEX.z * 2.8) * motion;
		VERTEX.z += 0.15 * sin(t * 3.5 + VERTEX.z) * motion;
	} else {
		float wave = sin(t * 1.82);
		VERTEX.y += (0.053 * wave + VERTEX.z * 0.026 * cos(t * 1.82)) * motion;
		float angle = 0.049 * sin(t * 1.34) * motion;
		mat2 lean = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
		VERTEX.xy = lean * VERTEX.xy;
		NORMAL.xy = lean * NORMAL.xy;
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * lamp * 1.65;
	ROUGHNESS = 0.84;
}
