shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

uniform vec3 haze : source_color;
uniform vec3 zenith : source_color;
uniform float visibility;
uniform float night;
uniform float dusk;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031, .1030, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y)*q.z);
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * vec2(3.5, -1.0);
	vec3 sky = mix(haze, zenith, smoothstep(-0.04, 0.36, p.y));
	// The lower edge fades into the same fog colour as the sea.
	vec2 v = p - vec2(0.3, 0.17 - 0.10 * dusk);
	float r = length(v);
	vec3 light = mix(vec3(1.0, 0.96, 0.76), vec3(1.0, 0.56, 0.23), dusk);
	sky += visibility * (light * 0.17 * exp(-r * 6.0) + light * 0.32 * exp(-r * 30.0));
	float disc = 1.0 - smoothstep(0.027, 0.029, r);
	disc *= mix(1.0, smoothstep(0.024, 0.026, length(v - vec2(0.014, 0.01))), smoothstep(0.55, 0.82, night));
	sky = mix(sky, vec3(1., 0.96, 0.79), disc * visibility);
	vec2 cell = floor(p * 34.0);
	vec2 star = fract(p * 34.0) - 0.5;
	float roll = hash(cell);
	star += vec2(hash(cell + 203.0), hash(cell - 0.47)) * 0.6 - 0.3;
	sky += (1.0-smoothstep(0.0, 0.055,length(star))) * smoothstep(0.9, 1.0, roll) * smoothstep(0.029, 0.034, r) * night * visibility;
	// A few long low bands of high cloud catch the sunset.
	float wave = sin(13.0 * p.x + 4.0 * sin(p.y * 9.0)) * 0.005;
	float bands = sin(78.0 * (p.y + wave)) * 0.5 + sin(3.1 * p.x - p.y * 72.0);
	float wisps = smoothstep(1.08, 1.5, bands) * (1.0 - night) * visibility;
	sky = mix(sky, light, wisps * 0.18);
	ALBEDO = mix(haze, sky, smoothstep(-0.04, 0.06, p.y));
}
