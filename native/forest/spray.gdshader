shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float seed = 0.;

float cloud(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3. - 2. * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1., 0.), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0., 1.), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1., 1.), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
void fragment() {
	vec2 p = vec2(UV.x * 2. - 1., 1. - UV.y);
	float t = TIME * 0.68 + seed;
	float lift = p.y * 3.5 - t;
	float drift = sin(p.y * 4.2 + 0.8 * t) * 0.12 * p.y;
	vec2 q = vec2((p.x - drift) * 3.7 + seed * 1.2, lift);
	float curls = mix(cloud(q), cloud(q * 2.16 + vec2(-t * 0.22, 2.2)), 0.34);
	float envelope = (1. - smoothstep(0.23, 0.94, abs(p.x) + p.y * 0.13)) *
		smoothstep(0., 0.16, p.y) * (1. - smoothstep(0.43, 0.96, p.y));
	ALBEDO = vec3(0.69, 0.76, 0.75);
	ALPHA = envelope * (0.021 + 0.19 * smoothstep(0.26, 0.91, curls));
}
