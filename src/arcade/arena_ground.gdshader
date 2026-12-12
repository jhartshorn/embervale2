shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D litter : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cobbles : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 turf : source_color;
uniform vec4 meadow : source_color;
uniform vec4 earth : source_color;
uniform vec2 heading;
uniform vec2 offset;

varying vec2 ground_position;

void vertex() {
	// The plane moves with the scenery window. All paint stays in world space.
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	ground_position = vec2(dot(p, heading), dot(p, vec2(-heading.y, heading.x)));
}

void fragment() {
	vec2 p = ground_position;
	float bank = texture(grain, p * 0.0037 + offset).r - 0.5;
	float clump = texture(grain, (p + offset) * 0.014).r - 0.5;
	float fleck = texture(grain, (p + offset) * 0.059).r - 0.5;
	// Two families of winding paths, with a crossroads near the starting mage.
	vec2 bends = sin(p.yx * vec2(0.083, 0.121) + offset) - sin(offset);
	vec2 trail = p + bends * vec2(5.1, 3.1) + sin(p.yx * 0.029) * 8.0;
	vec2 period = vec2(34.0, 49.0);
	vec2 distance_to_trail = abs(mod(trail + period * 0.5, period) - period * 0.5);
	float center = min(distance_to_trail.x, distance_to_trail.y * 1.28);
	float edge = center + 1.5 * clump + 0.82 * fleck;
	float road = 1.0 - smoothstep(1.04, 2.65, edge);
	float rut = 1.0 - smoothstep(0.02, 0.23, abs(center - 0.79 + fleck * 0.25));

	vec2 uv = p * 0.22 + vec2(bank, clump) * 0.083;
	vec3 leaves = texture(litter, uv).rgb;
	vec3 paving = texture(cobbles, p * 0.17).rgb;
	vec3 luma = vec3(0.2126, 0.7152, 0.0722);
	vec3 grass = mix(turf.rgb, meadow.rgb, smoothstep(-0.33, 0.35, bank + clump * 0.46));
	grass *= 0.72 + dot(leaves, luma) * 0.38 + clump * 0.19 + fleck * 0.10;
	vec3 path = earth.rgb * (0.49 + dot(paving, luma) * 0.73 - rut * 0.13);
	ALBEDO = mix(grass, path, road * (0.82 + fleck * 0.33));
	ROUGHNESS = 1.0;
}
