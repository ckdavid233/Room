shader_type spatial;
render_mode cull_disabled, shadows_disabled, blend_mix, specular_schlick_ggx;

varying float drop;
varying float flight;

void vertex() {
	drop = UV2.y;
	flight = 0.0;
	if (drop > 0.5) {
		float seed = UV2.x;
		float angle = seed * 87.9645943 * 0.61803399;
		float cycle = 0.20 + fract(seed * 8.7) * 0.11;
		float t = fract(TIME / cycle + seed * 7.31);
		float speed = 0.06 + fract(seed * 12.9) * 0.24;
		float height = 0.013 + fract(seed * 19.7) * 0.033;
		vec2 direction = vec2(cos(angle), sin(angle));
		VERTEX.xz += direction * (0.005 + speed * cycle * t);
		VERTEX.y += height * 4.0 * t * (1.0 - t);
		flight = t;
	}
}

void fragment() {
	if (drop > 0.5) {
		ALBEDO = vec3(0.77, 0.84, 0.84);
		ROUGHNESS = 0.19;
		SPECULAR = 0.42;
		ALPHA = 0.65 * smoothstep(0.0, 0.13, flight) * (1.0 - smoothstep(0.70, 1.0, flight));
	} else {
		vec2 uv = UV * 2.0 - 1.0;
		float r = length(uv);
		if (r > 0.99) { discard; }
		float t = TIME;
		float irregular = sin(uv.x * 22.0 + t * 5.0) * sin(uv.y * 17.0 - t * 6.0);
		float wave = pow(0.5 + 0.5 * sin((r - t * 1.66) * 37.0 + irregular * 0.55), 7.0);
		float envelope = smoothstep(0.07, 0.24, r) * (1.0 - smoothstep(0.55, 0.98, r));
		float impact_core = (1.0 - smoothstep(0.02, 0.28, r)) * (0.65 + irregular * 0.33);
		ALBEDO = vec3(0.61, 0.68, 0.69);
		ROUGHNESS = 0.23;
		SPECULAR = 0.42;
		float fragments = smoothstep(-0.47, 0.35, irregular);
		ALPHA = envelope * wave * mix(0.06, 0.27, fragments) + impact_core * 0.32;
	}
}
