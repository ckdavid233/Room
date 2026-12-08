shader_type spatial;
render_mode depth_draw_never, cull_disabled;

varying vec2 glass_uv;
void vertex() {
	glass_uv = UV;
}
void fragment() {
	float edge = smoothstep(.32, .5, max(abs(glass_uv.x-.5), abs(glass_uv.y-.5)));
	float r = 1. - max(0., dot(normalize(NORMAL), normalize(VIEW)));
	float dip = sin(glass_uv.x * 8.6 + glass_uv.y * 10.9) * .036;
	float horizon = smoothstep(.18,.85, glass_uv.y) + dip;
	ALBEDO = mix(vec3(.16,.20,.18), vec3(.42,.49,.50), clamp(horizon,0.,1.));
	ROUGHNESS = .29 + edge*.15;
	SPECULAR = .49;
	ALPHA = clamp(.075 + .38*r*r + .093*edge, .075, .58);
}