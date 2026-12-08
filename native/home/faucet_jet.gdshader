shader_type spatial;
render_mode shadows_disabled, blend_mix, specular_schlick_ggx;

uniform float progress : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	float v = UV.y;
	float wave = sin(v * 35.0 - TIME * 12.0) * 0.032
		+ sin(v * 83.0 - TIME * 31.0 + UV.x * 6.2831853) * 0.023;
	VERTEX.xz *= 1.0 + wave * smoothstep(0.0, 0.16, v);
}

void fragment() {
	if (UV.y > progress) { discard; }
	float u = UV.x * 6.2831853;
	float y = UV.y;
	float phase = 44.0 * y - 19.0 * TIME;
	float folds = sin(phase + sin(u * 3.0) * 0.65 + sin(u * 9.0) * 0.22);
	float cords = sin(u * 5.0 + y * 3.0 + sin(phase * 0.46));
	float rivulet = sin(u * 4.0 + y * 47.0 - TIME * 23.0);
	float breakup = smoothstep(0.55, 1.0, y);
	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.4);
	float bead = smoothstep(0.46, 0.95, folds * rivulet);
	ALBEDO = mix(vec3(0.53, 0.59, 0.62), vec3(0.83, 0.87, 0.86), fresnel * 0.68 + bead * 0.17);
	ROUGHNESS = mix(0.13, 0.24, breakup);
	SPECULAR = 0.44;
	ALPHA = clamp(0.22 + fresnel * 0.35 + cords * 0.06 + bead * (0.07 + breakup * 0.12), 0.16, 0.69);
}
