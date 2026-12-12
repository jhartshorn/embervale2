shader_type spatial;
render_mode unshaded;

uniform float clock;

// Two spiral bands of cream break around the boiling centre.
void fragment() {
	vec2 p = UV - vec2(0.5);
	float r = length(p);
	float a = atan(p.y, p.x) + 11.0 * r - clock * 0.95;
	float foam = smoothstep(0.70, 0.94, sin(2.0 * a + 0.70 * sin(19.0 * r + clock * 2.5)));
	vec3 broth = mix(vec3(0.64, 0.045, 0.01), vec3(1.0, 0.31, 0.025), sin(a) * 0.5 + 0.5);
	ALBEDO = mix(broth, vec3(1.0, 0.72, 0.32), foam);
}
