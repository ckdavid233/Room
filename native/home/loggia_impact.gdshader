shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;
uniform float wetness=0.0;
uniform vec3 glint : source_color = vec3(0.62, 0.76, 0.80);
varying flat vec3 seed;

void vertex() {
	seed = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// One impact fans out from a broad dot into two thin rings, then disappears.
	float t = fract(TIME * (0.95 + seed.y * 0.52) + seed.x);
	float r = length(p * vec2(1.0, 1.14));
	float ring = 1.0 - smoothstep(0.027, 0.093, abs(r - mix(0.06, 0.79, t)));
	float inside = 1.0 - smoothstep(0.02, 0.067, abs(r - max(0.01, t * 0.49 - 0.13)));
	float impact = (1.0 - smoothstep(0.014, 0.10, r)) * (1.0 - smoothstep(0.07, 0.15, t));
	float fade = smoothstep(0.01, 0.17, t) * (1.0 - smoothstep(0.53, 0.99, t));
	float sky_edge = 0.51 + 0.49 * smoothstep(-0.28, 0.42, p.y);
	ALBEDO = glint;
	ALPHA = wetness * sky_edge * ((ring * 0.52 + inside * 0.22) * fade + impact * 0.66) * (0.36 + 0.36 * seed.z);
}
