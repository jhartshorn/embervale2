shader_type spatial;
render_mode cull_disabled;

uniform sampler2D cobblestone : source_color, repeat_enable, filter_linear_mipmap;

void fragment() {
	vec3 stone = texture(cobblestone, UV).rgb;
	float shade = dot(stone, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = mix(vec3(shade), stone, 0.33) * COLOR.rgb;
	ALPHA = smoothstep(0.0, 0.74, COLOR.a);
	ROUGHNESS = 0.97;
}
