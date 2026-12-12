shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;

uniform float strength = 1.0;

void fragment() {
	// Soften the sides and lose the beam gradually in the sea mist.
	// CylinderMesh maps the mantle to the first half of its UV atlas.
	float edge = smoothstep(0.0, 0.84, dot(NORMAL, VIEW));
	ALBEDO = vec3(1.0, 0.83, 0.51);
	ALPHA = 0.34 * strength * edge * (1.0 - smoothstep(0.0, 0.5, UV.y));
}
