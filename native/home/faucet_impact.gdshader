shader_type spatial;
render_mode cull_disabled, shadows_disabled, blend_mix, specular_schlick_ggx;

uniform float wet_age = 0.0;
uniform float plate_contact = 0.0;
uniform bool baked_plate = false;
uniform sampler2D sph_paths : filter_nearest, repeat_disable;
varying float drop;
varying float flight;
varying float grain;
varying float path_visibility;

void vertex() {
	drop = UV2.y;
	flight = 0.0;
	grain = UV2.x;
	path_visibility = 1.0;
	if (drop > 0.5 && baked_plate) {
		int id = clamp(int(round(grain * 22.0)) - 1, 0, 21);
		float phase = fract(TIME * 2.85 + grain * 13.71);
		float frame = clamp(phase * 20.0, 0.0, 19.999);
		int lo = int(floor(frame));
		vec4 p = texelFetch(sph_paths, ivec2(id, lo), 0);
		vec4 q = texelFetch(sph_paths, ivec2(id, lo + 1), 0);
		vec4 motion = mix(p, q, fract(frame));
		path_visibility = motion.w * smoothstep(0.02, 0.13, phase) * (1.0 - smoothstep(0.88, 1.0, phase));
		VERTEX *= 1.16;
		if (length(q.xyz - p.xyz) > 0.001) {
			vec3 flow = normalize(q.xyz - p.xyz);
			VERTEX += flow * dot(VERTEX, flow) * 0.76;
		}
		VERTEX += motion.xyz;
		flight = phase;
	} else if (drop > 0.5) {
		float angle = grain * 137.507764 * 0.017453293 * 31.0;
		float cycle = 0.13 + fract(grain * 17.6) * 0.15;
		float age = fract(TIME / cycle + grain * 8.73) * cycle;
		float launch = mix(0.48, 0.79, fract(grain * 5.63));
		float flight_time = 2.0 * launch / 9.81;
		flight = age / flight_time;
		vec2 direction = vec2(cos(angle), sin(angle));
		float range_factor = mix(1.0, 0.79, plate_contact);
		VERTEX.xz += direction * (0.003 + age * range_factor * mix(0.16, 0.61, fract(grain * 17.3)));
		VERTEX.y += max(0.0, age * (launch - 4.905 * age));
	}
}

float ridge(float d, float center, float band) {
	return 1.0 - smoothstep(band * 0.34, band, abs(d - center));
}

void fragment() {
	if (drop > 0.5) {
		if (flight > 1.0 || path_visibility < 0.002) { discard; }
		ALBEDO = vec3(0.71, 0.83, 0.84);
		ROUGHNESS = 0.105;
		SPECULAR = 0.48;
		ALPHA = (0.59 + grain * 0.16) * (baked_plate ? path_visibility : smoothstep(0.0, 0.12, flight) * (1.0 - smoothstep(0.69, 1.0, flight)));
	} else {
		vec2 p = UV * 2.0 - 1.0;
		float puddle = length(vec2(p.x, p.y * mix(0.81, 1.06, plate_contact)));
		float r = length(p);
		if (r > 0.99) { discard; }
		float water_time = TIME;
		float angle_noise = sin(p.x * 31.0 - p.y * 23.0 + water_time * 19.0);
		float front = min(wet_age * 5.3, 0.95);
		float mask = 1.0 - smoothstep(front - 0.045, front + 0.035, r);
		float wave = 0.0;
		for (int i = 0; i < 3; i++) {
			float age = fract(water_time * (2.65 + float(i) * 0.52) + float(i) * 0.38);
			float arc = age * mix(0.81, 0.61, plate_contact);
			wave += ridge(r + angle_noise * 0.009, arc, 0.016 + fwidth(r) * 0.68)
				* smoothstep(0.05, 0.16, age) * (1.0 - smoothstep(0.32, 1.0, age));
		}
		float white = (1.0 - smoothstep(0.025, 0.13, r)) * (0.60 + 0.28 * angle_noise);
		float sheen = (1.0 - smoothstep(0.11, 0.90, puddle)) * 0.085;
		ALBEDO = mix(vec3(0.29, 0.39, 0.42), vec3(0.83, 0.90, 0.87), clamp(wave * 0.31 + white, 0.0, 1.0));
		ROUGHNESS = 0.15;
		SPECULAR = 0.45;
		ALPHA = mask * clamp(sheen + wave * 0.19 + white * 0.45, 0.0, 0.52);
	}
}
