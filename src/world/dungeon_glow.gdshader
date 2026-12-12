shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform float motion = 1.0;

void vertex() {
	// Only the small lights over the water drift. A fixed pool identifies
	// each walkable lamp even with motion disabled.
	float t = TIME * motion * 0.55 + INSTANCE_CUSTOM.x;
	VERTEX += INSTANCE_CUSTOM.y * vec3(sin(t), cos(t * 1.32), sin(t * 0.86)) * motion;
}

void fragment() {
	vec2 offset = 2.0 * UV - 1.0;
	float falloff = max(0.0, 1.0 - length(offset));
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * falloff * falloff;
}
