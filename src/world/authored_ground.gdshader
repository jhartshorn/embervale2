shader_type spatial;

uniform vec2 map_origin;
uniform float rain;
uniform float frost;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D fractures : repeat_enable, filter_linear_mipmap;
uniform sampler2D leaf_litter : source_color, repeat_enable, filter_linear_mipmap;

varying vec3 map_point;
varying vec3 slope;

void vertex() {
	map_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	map_point.xz += map_origin;
	slope = NORMAL;
}

void fragment() {
	vec2 p = map_point.xz;
	float close = 1.0 - smoothstep(32.0, 95.0, length(VERTEX));
	float wood = COLOR.a;
	float sand = smoothstep(0.02, 0.87, UV2.y);
	float wet = smoothstep(0.0, 0.85, -UV2.y);
	float crag = smoothstep(0.08, 0.38, 1.0 - slope.y);

	// Irregular light and shadow in broad banks, clumps and individual strokes.
	float bank = texture(grain, p * 0.0083).r - 0.5;
	float clump = texture(grain, vec2(p.x + p.y, p.y - p.x) * 0.044).r - 0.5;
	vec2 brush = vec2(p.x + p.y * 0.42, p.y * 0.58) * 0.39;
	float stroke = texture(grain, brush + vec2(bank, clump) * 0.12).r - 0.5;
	// Turn the pebble field off the map axes. Break up its short repeat in
	// both directions so clusters don't line up with the road or each other.
	vec2 scatter = vec2(p.x * 0.35 - p.y * 0.21, p.x * 0.24 + p.y * 0.40);
	float chips = texture(fractures, scatter + vec2(clump, bank) * 0.15).r;
	float gravel = smoothstep(0.34, 0.55, chips + stroke * 0.38);
	float shade = bank * 0.51 + clump * 0.32 + stroke * 0.31;
	vec3 ground = COLOR.rgb * vec3(0.83, 0.92, 0.78);
	ground = mix(ground, ground * vec3(1.17, 1.06, 0.89), smoothstep(0.02, 0.32, shade));
	ground = mix(ground, vec3(0.13, 0.26, 0.25), smoothstep(0.08, 0.45, -shade) * 0.5);
	ground *= 0.92 + shade;

	// Leaves gather in drifts. A small amount of the same litter drifts
	// onto the shoulders, with a quieter, cooler cast under the canopy.
	float litter = smoothstep(0.01, 0.34, clump * 0.76 - bank * 0.21) * wood * close;
	// Take derivatives before branching so partially covered pixels still
	// use the right mip level along woods, cliffs and broken paving.
	vec2 leaf_uv = p * 0.24 + vec2(bank, clump) * 0.049;
	vec2 leaf_dx = dFdx(leaf_uv);
	vec2 leaf_dy = dFdy(leaf_uv);
	vec3 leaf = vec3(0.0);
	if (litter > 0.0) {
		leaf = textureGrad(leaf_litter, leaf_uv, leaf_dx, leaf_dy).rgb;
		ground = mix(ground, leaf * vec3(0.84, 0.87, 0.75), litter * 0.44);
	}
	ground *= 1.0 + (gravel - 0.12) * 0.065 * close;

	// Long ripples blow across open dunes. The shore darkens to a band of
	// wet shingle as it approaches the water clipped against this same mesh.
	float ridge = sin(p.x * 3.4 + p.y * 8.6 + bank * 11.0 + clump * 4.0 + stroke * 0.9);
	vec3 dune = mix(COLOR.rgb, vec3(0.79, 0.57, 0.34), 0.41);
	dune *= 0.87 + shade * 0.53 + (ridge * 0.027 + smoothstep(0.55, 1.0, ridge) * 0.067) * close;
	ground = mix(ground, dune, max(sand, 1.0 - smoothstep(0.1, 3.6, map_point.y)));
	ground = mix(ground, vec3(0.33, 0.29, 0.21) * (0.98 + shade + gravel * 0.53), wet);

	// Project split slate onto both cliff axes so steep slopes keep their
	// strata. The narrow pale seam catches the light above each fissure.
	float height = map_point.y * 2.42 + 0.17 * (p.x + p.y) + bank * 1.9;
	vec3 plate_uv = vec3(p + clump + stroke * 0.18, height + stroke * 0.12) * 0.036;
	vec3 plate_dx = dFdx(plate_uv);
	vec3 plate_dy = dFdy(plate_uv);
	if (crag > 0.0) {
		float plate_x = textureGrad(fractures, plate_uv.xz, plate_dx.xz, plate_dy.xz).r;
		float plate_z = textureGrad(fractures, plate_uv.yz, plate_dx.yz, plate_dy.yz).r;
		float plate = mix(plate_x, plate_z, smoothstep(-0.21, 0.21, abs(slope.x) - abs(slope.z)));
		float stratum = sin(height * 2.1 + bank * 1.8);
		vec3 slate = mix(COLOR.rgb, vec3(0.31, 0.30, 0.35), 0.5);
		slate *= 0.71 + smoothstep(0.005, 0.138, plate) * 0.36 + shade * 0.74 + stratum * 0.078;
		slate += vec3(0.081, 0.076, 0.061) * (1.0 - smoothstep(0.0, 0.09, abs(plate - 0.14)));
		ground = mix(ground, slate, crag);
	}

	// Roads keep a continuous compacted centre and a broken verge. The
	// wheels scour two interrupted darker lines into the same earth.
	float edge = UV2.x + bank * 1.7 + clump * 3.1 + stroke * 1.54;
	float road = 1.0 - smoothstep(3.1, 5.85, edge);
	float rut = abs(length(UV) - 1.05 - clump * 0.18 - stroke * 0.07);
	float track = (1.0 - smoothstep(0.025, 0.24, rut)) * smoothstep(-0.22, 0.16, bank - clump);
	float verge = smoothstep(1.4, 4.6, edge);
	float exposed = smoothstep(-0.10, 0.24, clump + stroke * 0.5 - bank);
	vec3 earth = mix(vec3(0.62, 0.48, 0.33), vec3(0.59, 0.41, 0.29), sand);
	earth *= 0.97 + bank * 0.33 + clump * 0.27 + stroke * 0.32 - track * 0.245;
	// The wheels sweep loose chips out of the ruts towards the verge.
	earth *= 1.0 + (gravel - 0.12) * (0.15 * exposed + 0.05 * verge) * (1.0 - track) * close;
	// Remnants of paving show through where the finer dirt has washed out.
	vec2 paving_uv = p * 0.15 + vec2(bank, stroke) * 0.014;
	vec2 paving_dx = dFdx(paving_uv);
	vec2 paving_dy = dFdy(paving_uv);
	float patches = smoothstep(0.07, 0.28, bank - clump * 0.93 - stroke * 0.51) * close;
	if (road * patches > 0.0) {
		float paving = textureGrad(fractures, paving_uv, paving_dx, paving_dy).r;
		vec3 cobble = vec3(0.50, 0.43, 0.37) * (0.78 + stroke * 0.42 + smoothstep(0.015, 0.12, paving) * 0.38);
		earth = mix(earth, cobble, patches * (0.77 - track * 0.51));
	}
	earth = mix(earth, leaf, litter * verge * 0.5);
	ALBEDO = mix(ground, earth, road);
	// Water collects first in wheel ruts and hollows. Snow catches
	// on the shoulders while exposed rock and compacted tracks stay clear.
	float puddle = rain * smoothstep(-0.07, 0.19, -bank - clump + track * 0.22);
	ALBEDO *= 1.0 - 0.16 * rain - puddle * 0.12;
	float powder = smoothstep(-0.21, 0.17, bank + clump - 0.19 * road);
	ALBEDO = mix(ALBEDO, vec3(0.83, 0.87, 0.92), frost * powder * (1.0 - crag) * 0.83);
	ROUGHNESS = 0.98 - wet * 0.41 * (1.0 - road) - puddle * 0.45;
}
