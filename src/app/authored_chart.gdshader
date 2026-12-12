shader_type canvas_item;
render_mode unshaded;

// Terrain occupies RGB. Alpha stores elevation, with the lowest band reserved
// for water. Isolines therefore remain sharp when magnifying the same survey.
uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0);

void fragment() {
	vec2 uv = crop.xy + UV * crop.zw;
	vec4 terrain = texture(TEXTURE, uv);
	float water = 1.0 - smoothstep(0.045, 0.09, terrain.a);
	float elevation = terrain.a * 16.0;
	float delta = max(fwidth(elevation), 0.008);
	float contour = 1.0 - smoothstep(0.0, delta * 1.4, abs(fract(elevation) - 0.5));
	float grain = fract(52.982 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711, 0.00584))));
	float edge = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	vec3 paper = terrain.rgb * (1.0 - 0.16 * contour * (1.0 - smoothstep(0.2, 0.6, delta)));
	float shore = (1.0 - smoothstep(0.0, 0.02, abs(terrain.a - 0.06))) * 0.25;
	vec3 sea = mix(vec3(0.07, 0.22, 0.29), vec3(0.25, 0.49, 0.52), terrain.a * 12.0);
	vec3 ink = mix(paper, sea, water) + shore * vec3(0.87, 0.79, 0.52);
	ink *= 0.80 + 0.20 * smoothstep(0.0, 0.08, edge);
	COLOR = vec4(ink + (grain - 0.5) * 0.048, 1.0);
}
