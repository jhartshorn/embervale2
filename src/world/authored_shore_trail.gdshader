shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D fractures : repeat_enable, filter_linear_mipmap;
varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
}

void fragment() {
	float tide = texture(grain, ground * 0.13).r;
	float grit = texture(grain, ground * 0.68).r;
	float shingle = texture(fractures, ground * 0.36).r;
	if (abs(UV.x) > 0.36 + tide * 0.74 + grit * 0.49) discard;
	vec3 sand = COLOR.rgb * (0.48 + 0.43 * grit + 0.37 * tide);
	ALBEDO = mix(sand, vec3(0.66, 0.58, 0.43), 0.61 * smoothstep(0.23, 0.48, shingle));
	ROUGHNESS = 0.97;
}
