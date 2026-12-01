uniform bool leaf_litter_enabled = false;
uniform sampler2D leaf_litter_mask : repeat_disable, filter_linear;
uniform sampler2D leaf_litter_base : source_color, repeat_enable, filter_linear_mipmap;
uniform vec4 leaf_litter_extent;

vec3 district_leaf_litter(vec3 meadow, vec2 world_position, float seam_weight) {
	if (!leaf_litter_enabled) {
		return meadow;
	}
	vec2 mask_uv = (world_position - leaf_litter_extent.xy) / leaf_litter_extent.zw;
	float shade = texture(leaf_litter_mask, mask_uv).r * (1.0 - seam_weight);
	vec3 leaf = texture(leaf_litter_base, world_position).rgb;
	float lightness = dot(leaf, vec3(0.2126, 0.7152, 0.0722));
	// Keep the forest floor low contrast at the overhead camera's distance.
	vec3 litter = mix(vec3(lightness), leaf, 0.45) * vec3(0.58, 0.58, 0.51);
	return mix(meadow, litter, shade * 0.56);
}
