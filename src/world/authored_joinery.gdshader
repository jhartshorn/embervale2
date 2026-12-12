shader_type spatial;

// Read the paint as value masks so the same midpoints hold on both renderers.
uniform sampler2D boards : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rubble : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying flat float finish;
varying flat vec3 face_colour;

void vertex() {
	vec3 extent = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 local = VERTEX * extent;
	bool top = abs(NORMAL.y) > 0.5;
	bool end = abs(NORMAL.x) > 0.5;
	vec2 metres = top ? local.xz : (end ? local.zy : local.xy);
	vec2 span = top ? extent.xz : (end ? extent.zy : extent.xy);
	face_colour = COLOR.rgb;
	finish = INSTANCE_CUSTOM.x;
	if (finish < 0.5) {
		// The ten boards run along V. Follow the long edge on each face,
		// centring narrow beams within a board instead of on a dark joint.
		if (span.x > span.y) {
			metres = metres.yx;
		}
		// Adjacent planks take different cuts, stable across world rebases.
		float piece = float(INSTANCE_ID);
		vec2 cut = vec2(0.05 + 0.1 * mod(piece * 3.0, 10.0), fract(piece * 0.382));
		UV = metres * vec2(0.28, 0.24) + cut;
	} else if (finish < 1.5) {
		// Lay slightly longer courses on walls, square cobbles underfoot.
		UV = metres * (top ? vec2(0.34) : vec2(0.23, -0.34));
	} else {
		UV = metres * vec2(0.92, 0.47);
	}
}

void fragment() {
	// A single sample per finish. Take derivatives before the branch to
	// keep mip selection independent of neighbouring instances.
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	float shade;
	if (finish < 0.5) {
		float wood = dot(textureGrad(boards, UV, dx, dy).rgb, vec3(0.3333));
		shade = 0.74 + (wood - 0.32) * 1.32;
	} else if (finish < 1.5) {
		float stone = dot(textureGrad(rubble, UV, dx, dy).rgb, vec3(0.3333));
		shade = 1.18 + (stone - 0.775) * 2.35;
	} else {
		// Cloth, paper and plaster pick up a soft fibre instead of mortar.
		shade = 0.92 + (textureGrad(grain, UV, dx, dy).r - 0.5) * 0.32;
	}
	ALBEDO = face_colour * shade;
	// Finish 3 is lantern glass, lit in the existing timber batch.
	EMISSION = face_colour * step(2.5, finish);
	ROUGHNESS = 0.92;
}
