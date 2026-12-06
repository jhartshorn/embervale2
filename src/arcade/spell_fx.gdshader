shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

varying vec3 spell;
varying vec4 tint;

void vertex() {
	spell = INSTANCE_CUSTOM.xyz;
	tint = COLOR;
}

float band(float value, float center, float width, float feather) {
	return 1.0 - smoothstep(width, width + feather, abs(value - center));
}

void fragment() {
	float kind = spell.x;
	float body;
	float core;
	vec3 hue = tint.rgb;

	if (kind < 0.09) {
		// Star-shaped impact with a wider, softer outer glow.
		vec2 point = UV * 2.0 - 1.0;
		float edge = 1.0 - smoothstep(0.08, 0.97, length(point));
		float rays = band(min(abs(point.x), abs(point.y)), 0.0, 0.018, 0.16);
		core = edge * rays;
		body = max(edge * edge * 0.48, core);
	} else if (kind < 0.18) {
		vec2 point = UV * 2.0 - 1.0;
		float bulb = 1.0 - smoothstep(0.59, 0.65, length((point - vec2(0.0, 0.18)) * vec2(1.0, 1.24)));
		float leaf_y = 1.0 - smoothstep(0.18, 0.46, abs(point.y + 0.51));
		float leaves = band(abs(point.x), max(0.0, -point.y - 0.22) * 0.79, 0.06, 0.11) * leaf_y;
		float shine = 1.0 - smoothstep(0.04, 0.28, length(point - vec2(-0.18, 0.02)));
		body = max(bulb, leaves);
		core = bulb * shine;
		hue = mix(hue, vec3(0.44, 0.92, 0.57), leaves);
	} else if (kind < 0.43) {
		float along = UV.y;
		float taper = smoothstep(0.0, 0.13, along) * (1.0 - smoothstep(0.9, 1.0, along));
		float center = 0.5 + sin(along * 3.14159) * spell.z * 0.13;
		float width = mix(0.05, 0.21, along);
		core = band(UV.x, center, width * 0.30, 0.035) * taper;
		body = max(core, band(UV.x, center, width, 0.16) * taper * 0.63);
	} else if (kind < 0.68) {
		float along = UV.y;
		float taper = smoothstep(0.0, 0.10, along) * (1.0 - smoothstep(0.94, 1.0, along));
		float zig = abs(fract(along * (5.2 + spell.z) + spell.z) - 0.5) * 4.0 - 1.0;
		float fork = abs(fract(along * 13.0 - spell.z) - 0.5) * 4.0 - 1.0;
		float center = 0.5 + (zig + fork * 0.24) * 0.20 * taper;
		core = band(UV.x, center, 0.058, 0.07) * taper;
		body = max(core, band(UV.x, center, 0.125, 0.20) * taper * 0.54);
	} else {
		// The mesh covers only an annulus, even for the largest seals.
		float radial = UV.y;
		float rays = abs(fract(UV.x * 24.0 + spell.z) - 0.5);
		float etch = band(rays, 0.0, 0.055, 0.062) * band(radial, 0.54, 0.23, 0.05);
		float rim = band(radial, 0.78, 0.023, 0.09);
		float inner = band(radial, 0.26, 0.028, 0.067) * (0.45 + 0.55 * etch);
		core = max(rim, etch * 0.85);
		body = max(max(core, inner), band(radial, 0.68, 0.075, 0.23) * 0.34);
	}

	ALBEDO = mix(hue, vec3(1.0), core * 0.58);
	ALPHA = body * spell.y * tint.a;
}
