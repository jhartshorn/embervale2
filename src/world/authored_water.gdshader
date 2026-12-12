shader_type spatial;
render_mode cull_disabled;

uniform vec2 map_origin;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D fractures : repeat_enable, filter_linear_mipmap;
uniform float motion = 1.0;

varying vec3 map_point;

void vertex() {
	map_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	map_point.xz += map_origin;
}

void fragment() {
	vec2 p = map_point.xz;
	float t = TIME * motion;
	float depth = UV.x;
	float surf = 1.0 - smoothstep(0.1, 1.0, map_point.y);
	// Slow, dark pools in the peat beds west of the river mouth.
	float mire = smoothstep(330.0, 420.0, -p.x) * smoothstep(-140.0, -80.0, p.y) * (1.0 - surf);
	t *= 1.0 - mire * 0.68;
	float near = 1.0 - smoothstep(27.0, 82.0, length(VERTEX));
	float drift = texture(grain, p * 0.031 + vec2(0.0, -t * 0.012)).r - 0.5;
	float wake = texture(grain, p * vec2(0.087, 0.22) + vec2(t * 0.016, -t * 0.03)).r - 0.5;
	float crest = texture(grain, p * vec2(0.19, 0.59) + vec2(drift * 0.14, t * 0.028)).r - 0.5;
	float cells = texture(fractures, p * 0.16 + vec2(drift, wake) * 0.094 - t * 0.009).r;
	float tide = sin(t * 1.3 + drift * 5.0 + p.x * 0.42);
	float foam = 1.0 - smoothstep(0.02, 0.28 + surf * 0.32, depth + wake * 0.34 + tide * 0.09);
	float lace = 1.0 - smoothstep(0.0, 0.11, cells);
	float pool = smoothstep(0.0, 3.8, depth + drift * 1.1);
	vec3 shallow = mix(vec3(0.31, 0.56, 0.51), vec3(0.33, 0.43, 0.22), mire);
	vec3 deep = mix(vec3(0.066, 0.31, 0.34), vec3(0.065, 0.27, 0.41), surf);
	vec3 water = mix(shallow, mix(deep, vec3(0.11, 0.20, 0.15), mire), min(1.0, pool * (1.0 + 1.9 * mire)));
	water *= 0.97 + drift * 0.39 + wake * 0.23 + crest * 0.14;
	float shine = smoothstep(0.28, 0.47, crest + wake * 0.55 + drift * 0.38);
	water = mix(water, vec3(0.79, 0.94, 0.95), near * (shine * 0.61 + lace * (1.0 - pool) * 0.19));
	ALBEDO = mix(water, vec3(0.89, 0.97, 0.88), foam * (0.32 + 0.53 * lace) * (1.0 - mire * 0.78));
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(wake, 0.0, crest) * near * 0.45);
	ROUGHNESS = 0.32 + foam * 0.44;
	SPECULAR = 0.38;
}
