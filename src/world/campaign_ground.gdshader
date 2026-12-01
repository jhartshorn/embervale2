shader_type spatial;

uniform sampler2D leaf_litter : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D ground_stone : source_color, repeat_enable, filter_linear_mipmap;

void fragment() {
	vec3 relief = COLOR.rgb;
	float near_weight = 1.0 - smoothstep(24.0, 68.0, length(VERTEX));
	vec2 uv_dx = dFdx(UV);
	vec2 uv_dy = dFdy(UV);
	vec2 detail = UV2 * near_weight;
	if (abs(detail.x) > 0.015) {
		// Keep the region's grass colour and borrow the foliage's shapes.
		vec3 leaf = textureGrad(leaf_litter, UV * 0.5, uv_dx * 0.5, uv_dy * 0.5).rgb;
		float grain = dot(leaf, vec3(0.2126, 0.7152, 0.0722));
		vec3 loam = relief * vec3(1.10, 0.92, 0.83) * (0.79 + grain * 0.64);
		if (detail.x > 0.0) {
			relief = mix(relief, loam, detail.x * 0.65);
		} else {
			relief *= 1.0 + (grain - 0.52) * -detail.x * 0.48;
		}
	}
	if (detail.y > 0.015) {
		// Bend the source's regular rows into a finer ground pattern. The
		// eight-metre warp also repeats exactly across a streamed rebase.
		vec2 warp = abs(fract(UV.yx * 0.125 + vec2(0.13, 0.37)) - 0.5) - 0.25;
		vec3 stone = textureGrad(ground_stone, UV + warp * 0.82, uv_dx, uv_dy).rgb;
		float grain = dot(stone, vec3(0.2126, 0.7152, 0.0722));
		relief *= 1.0 + (grain - 0.57) * detail.y * 0.27;
	}
	ALBEDO = relief;
	ROUGHNESS = 1.0;
}
