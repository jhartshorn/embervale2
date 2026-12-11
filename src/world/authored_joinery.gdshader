shader_type spatial;

// Texture coordinates follow each timber in metres, independent of world rebases.
uniform sampler2D boards : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rubble : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 face_colour;
varying vec2 metres;
varying float finish;

void vertex() {
	vec3 extent = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 local = VERTEX * extent;
	metres = abs(NORMAL.y) > 0.5 ? local.xz : (abs(NORMAL.x) > 0.5 ? local.zy : local.xy);
	if (extent.y > max(extent.x, extent.z)) {
		metres = metres.yx;
	}
	face_colour = COLOR.rgb;
	finish = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec3 grain = texture(boards, metres * vec2(0.31, 0.36)).rgb;
	vec3 stone = texture(rubble, metres * 0.40).rgb;
	float value = finish > 0.5 ? dot(stone, vec3(0.33)) : dot(grain, vec3(0.33));
	float strength = finish > 1.5 ? 0.36 : 1.0;
	ALBEDO = face_colour * (1.0 + strength * (value - 0.52) * 1.60);
	ROUGHNESS = 0.92;
}
