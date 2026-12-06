shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform sampler2D detail : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D path_detail : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 rim_color : source_color = vec4(0.8, 0.72, 0.55, 1.0);
uniform float field_limit = 42.0;

varying vec2 ground_position;

void vertex() {
	ground_position = VERTEX.xz;
}

void fragment() {
	vec3 luma = vec3(0.2126, 0.7152, 0.0722);
	float turf = dot(texture(detail, ground_position * 0.29).rgb, luma);
	float path = dot(texture(path_detail, ground_position * 0.24).rgb, luma);
	float turf_shade = 0.81 + turf * 0.28;
	float path_shade = 0.77 + path * 0.32;
	vec3 ground = COLOR.rgb * mix(turf_shade, path_shade, COLOR.a);

	float radial = length(ground_position) - field_limit;
	float antialias = max(fwidth(radial), 0.04);
	float outer_shade = smoothstep(-0.25, 0.20, radial) * (1.0 - smoothstep(0.20, 2.2, radial));
	float chalk = 1.0 - smoothstep(0.055, 0.055 + antialias, abs(radial));
	float angle = atan(ground_position.y, ground_position.x);
	float dashes = smoothstep(0.23, 0.30, abs(fract(angle * 10.185916) - 0.5));
	float markers = dashes * (1.0 - smoothstep(0.07, 0.07 + antialias, abs(radial - 0.56)));
	ground *= 1.0 - outer_shade * 0.29;
	ALBEDO = mix(ground, rim_color.rgb, max(chalk * 0.78, markers * 0.48));
	ROUGHNESS = 1.0;
}
