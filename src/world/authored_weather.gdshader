shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// One camera-facing batch, wrapped around the traveller in map space. Wind,
// snowfall and falling rain continue past the player during camera movement.
uniform vec3 centre;
uniform float clock;
uniform float amount;
uniform float flurry;
uniform float sand;
uniform float gale;
uniform float light_level;
varying float opacity;
varying vec3 tint;
void vertex() {
	float i = float(INSTANCE_ID) + 1.0;
	vec3 key = fract(i * vec3(0.1031, 0.1030, 0.0973));
	key += dot(key, key.yxz + 33.33);
	vec3 seed = fract((key.xxy + key.yxx) * key.zyx);
	float phase = seed.y * 6.283185;
	float speed = mix(12.0 + gale * 4.0, 1.42, flurry) * (0.85 + 0.25 * seed.z);
	float wind = mix(2.9 + gale * 4.0, 0.86, flurry);
	vec3 drift = vec3(wind, -speed, 0.4) * clock;
	drift.xz += flurry * vec2(sin(clock + phase), cos(clock * 0.7 + phase));
	drift = mix(drift, vec3(clock * 9.0, 0.6 * sin(clock * 2.2 + phase), clock), sand);
	vec3 size = vec3(47.0, 14.0, 47.0);
	vec3 p = mod(seed * size + drift - centre, size) - size * 0.5;
	p.y += 4.0;
	float low = 1.0 - smoothstep(6.0, 11.0, p.y);
	opacity = amount * low * smoothstep(-3.0, 0.5, p.y);
	float width = mix(0.028, 0.104, flurry);
	float height = mix(0.72 + gale * 0.17, 0.104, flurry);
	vec2 plane = vec2(VERTEX.x * width - VERTEX.y * (0.16 + gale * 0.24) * (1.0 - flurry), VERTEX.y * height);
	plane = mix(plane, vec2(VERTEX.x * 1.25, VERTEX.y * 0.115 + VERTEX.x * 0.13), sand);
	tint = mix(vec3(0.69, 0.83, 0.95), vec3(1.0), flurry);
	tint = mix(tint, vec3(1.0, 0.78, 0.51), sand) * (0.51 + 0.49 * light_level);
	VERTEX = p + INV_VIEW_MATRIX[0].xyz * plane.x + INV_VIEW_MATRIX[1].xyz * plane.y;
}
void fragment() {
	float soft = 1.0 - smoothstep(0.22, 0.51, length(UV - 0.5));
	ALBEDO = tint;
	ALPHA = soft * opacity * mix(0.47 + flurry * 0.37, 0.21, sand) * smoothstep(6.0, 13.0, -VERTEX.z);
}
