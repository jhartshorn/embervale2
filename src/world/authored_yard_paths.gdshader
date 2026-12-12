shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_disabled;

uniform sampler2D paving : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec2 local;

void vertex() {
	local = VERTEX.xz;
}

void fragment() {
	// Local coordinates keep the same stones underfoot across floating origin shifts.
	float patch = texture(grain, local * 0.11).r - 0.5;
	float grit = texture(grain, local * 0.52).r - 0.5;
	float edge = max(abs(UV.x), 1.0 - UV.y) + patch * 0.46 + grit * 0.52;
	float wear = smoothstep(0.25, 0.95, edge);
	vec3 stone = texture(paving, local / 3.55 + patch * 0.018).rgb;
	vec3 dirt = vec3(0.58, 0.43, 0.29) * (1.0 + patch * 0.38 + grit * 0.53);
	float exposed = smoothstep(-0.25, 0.16, 0.12 + patch + grit * 0.4 - wear * 0.52);
	ALBEDO = mix(dirt, stone * COLOR.rgb * (1.0 + grit * 0.22), exposed);
	ROUGHNESS = 0.96;
	ALPHA = (1.0 - wear) * 0.91;
}
