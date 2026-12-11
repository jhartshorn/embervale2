shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

// UV.x selects local colour (bark, flowers, seed heads) instead of the
// instance's regional leaf tint. UV.y is the weight of a free end in wind.
uniform bool canopy = false;
instance uniform float breeze = 1.0;
varying vec3 wood_uv;
varying float bark;

float fleck(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float phase = INSTANCE_CUSTOM.a * 6.2831853;
	wood_uv = VERTEX + vec3(phase, 0.0, phase * 0.25);
	bark = UV.x;
	float sway = sin(TIME * 1.7 + phase) * 0.06 + sin(TIME * 3.1 + phase * 4.0) * 0.016;
	VERTEX.xz += UV.y * sway * breeze * vec2(0.87, 0.48);
	COLOR.rgb *= mix(INSTANCE_CUSTOM.rgb, vec3(1.0), UV.x);
	// Suppress distant fine detail at the root, avoiding a hard tile seam.
	float d = length(CAMERA_POSITION_WORLD - base);
	float fade = canopy ? smoothstep(66.0, 81.0, d) : smoothstep(35.0, 50.0, d);
	VERTEX *= 1.0 - fade;
}

void fragment() {
	// Behind a tree the fixed outdoor camera looks just past the traveller.
	// Cut a feathered peephole through *foreground* crowns and trunks alone.
	if (canopy && VERTEX.z > -26.0) {
		float r = length(VERTEX.xy - vec2(0.0, 0.06 * VERTEX.z));
		float cover = smoothstep(2.3, 5.8, r) * smoothstep(2.0, 10.0, -VERTEX.z);
		float screen = fract(dot(floor(FRAGCOORD.xy), vec2(0.75488, 0.56984)));
		// A player can run into the trunk. Keep the foot legible even
		// where the overhanging branches would eclipse the character.
		cover = max(cover, bark * (1.0 - smoothstep(0.48, 1.14, wood_uv.y)));
		if (cover < screen) discard;
	}
	vec3 paint = COLOR.rgb;
	if (canopy) {
		// Irregular flecks of light on the crowns, long narrow marks on bark.
		// Bind to the undisturbed tree so the pattern follows the wind.
		vec3 p = wood_uv * mix(vec3(7.0, 10.5, 7.0), vec3(13.0, 1.5, 13.0), bark);
		p += 0.37 * sin(p.yzx * 1.6 + p.zxy * 0.8);
		float flecks = fleck(floor(p)) + 0.58 * fleck(floor(p * 0.4));
		float variation = 1.0 - smoothstep(28.0, 54.0, -VERTEX.z);
		paint *= 1.0 + (flecks - 0.8) * 0.23 * variation;
		paint += vec3(0.17, 0.15, 0.05) * smoothstep(1.28, 1.6, flecks)
				* variation * (1.0 - bark);
	} else {
		// Blade backs catch light through the thin leaf.
		if (!FRONT_FACING) NORMAL = -NORMAL;
	}
	ALBEDO = paint;
	ROUGHNESS = 0.94;
}
