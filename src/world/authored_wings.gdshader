shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float flight;
uniform vec3 plumage : source_color;
varying float tip;

void vertex() {
	float phase = flight * 13.0 + float(INSTANCE_ID) * 1.72;
	float glide = smoothstep(-0.7, 0.3, sin(phase * 0.14));
	float stretch = max(0.0, abs(VERTEX.x) - 0.06);
	float beat = sin(phase - stretch * 1.7) * glide;
	VERTEX.y += beat * stretch * 0.84 + 0.36 * sin(phase * 0.12);
	VERTEX.x += 0.43 * sin(phase * 0.1) - sign(VERTEX.x) * stretch * beat * beat * 0.36;
	tip = smoothstep(0.18, 0.37, stretch);
	VERTEX *= smoothstep(0.0, 1.1, min(flight, 11.0 - flight));
}

void fragment() {
	ALBEDO = mix(plumage, vec3(0.07, 0.065, 0.078), tip);
}
