shader_type spatial;

uniform sampler2D cobblestone : source_color, repeat_enable, filter_linear_mipmap;
varying vec2 yard_position;

void vertex() {
	yard_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 stone = texture(cobblestone, yard_position * 0.40).rgb;
	float lightness = dot(stone, vec3(0.2126, 0.7152, 0.0722));
	vec3 weathered = mix(vec3(lightness), stone, 0.45) * vec3(0.84, 0.78, 0.68);
	ALBEDO = mix(COLOR.rgb, weathered, smoothstep(0.0, 0.56, COLOR.a));
	ALPHA = min(COLOR.a * 1.14, 1.0);
	ROUGHNESS = 1.0;
}
