shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

// Metre-space swells keep their scale as the gate changes the water level.
uniform float motion : hint_range(0.0, 1.0) = 1.0;
uniform vec3 glint : source_color = vec3(0.50, 0.83, 0.83);
varying vec2 basin;

void vertex() {
	basin = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float t = TIME * motion;
	vec2 p = basin + 0.23 * sin(basin.yx * vec2(0.94, 1.41) + t * 0.39);
	float swell = sin(dot(p, vec2(0.61, 0.44)) - t * 0.28) + sin(p.y * 1.85 + t * 0.37);
	float wave = sin(6.9 * p.y + 1.6 * swell + t * 0.85 + p.x * 1.2);
	float cross_wave = sin(4.1 * p.x + p.y * 4.4 + t * 0.41);
	float ripple = wave + cross_wave + 0.38 * sin(p.y * 15.0 - t);
	float crest = smoothstep(1.76, 2.32, ripple) * smoothstep(0.1, 1.8, swell);
	ALBEDO = COLOR.rgb * (0.70 + 0.09 * swell + 0.022 * ripple);
	EMISSION = glint * (0.024 + 0.035 * max(swell, 0.0) + 0.60 * crest);
	ROUGHNESS = 0.8;
}
