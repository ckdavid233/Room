shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, blend_mix;

uniform float height = 2.079;
uniform float elapsed = 0.0;
varying float strength;
varying float kind;
varying float phase;

void vertex() {
	vec4 seed_data = INSTANCE_CUSTOM;
	kind = seed_data.a;
	float seed = seed_data.b;
	float launch = 1.26 + 0.64 * fract(seed * 11.03);
	float hit_time = (sqrt(launch * launch + 19.62 * height) - launch) / 9.81;
	float cycle = hit_time + mix(0.23, 0.36, fract(seed * 31.7));
	float age = fract(TIME / cycle + seed) * cycle;
	float y = launch * age + 4.905 * age * age;
	vec2 nozzle = seed_data.rg;
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	if (kind < 0.5) {
		float speed = launch + 9.81 * age;
		float len = clamp(speed * 0.015, 0.018, 0.092);
		vec2 xz = nozzle * (0.078 + 0.076 * min(y / height, 1.0));
		// The nose touches the stone but the trailing edge is still in the air.
		float foot = min(y, height);
		float tail = min(foot, len);
		VERTEX = vec3(xz.x, -foot + (UV.y * tail), xz.y) + side * VERTEX.x * mix(0.0015, 0.0036, seed);
		strength = float(age <= hit_time && age <= elapsed) * smoothstep(0.007, 0.085, foot);
		phase = 0.0;
	} else {
		float post = age - hit_time;
		vec2 hit = nozzle * (0.078 + 0.076);
		float keep = float(age <= elapsed && post > 0.0);
		if (kind < 1.5) {
			float splash_rate = mix(0.37, 0.62, seed);
			float bounce_time = 2.0 * splash_rate / 9.81;
			float a = seed * 173.5037;
			vec2 toward = vec2(cos(a),sin(a));
			vec2 bead = hit + toward * max(post, 0.0) * (0.25 + 0.34 * seed);
			float rise = max(0.0, post * (splash_rate - 4.905 * post));
			VERTEX = vec3(bead.x, -height + rise + 0.001, bead.y) +
				side * (VERTEX.x * 0.0042) + vec3(0.0, VERTEX.y * 0.0069, 0.0);
			phase = clamp(post / bounce_time, 0.0, 1.0);
			strength = keep * float(post < bounce_time) * (1.0 - smoothstep(0.45, 1.0, phase));
		} else {
			phase = clamp(post / 0.24, 0.0, 1.0);
			float radius = mix(0.011, 0.064, phase) * mix(0.73, 1.24, seed);
			VERTEX = vec3(hit.x + VERTEX.x * 2.0 * radius, -height + 0.0008 + 0.0006 * seed, hit.y + VERTEX.y * 2.0 * radius);
			strength = keep * smoothstep(0.0, 0.065, phase) * (1.0 - smoothstep(0.20, 1.0, phase));
		}
	}
}

void fragment() {
	if (strength < 0.002) { discard; }
	vec2 uv = UV * 2.0 - 1.0;
	if (kind < 0.5) {
		float edge = 1.0 - smoothstep(0.21, 1.0, abs(uv.x));
		float nose = 1.0 - smoothstep(-0.22, 1.0, uv.y);
		ALBEDO = vec3(0.58, 0.68, 0.72);
		ALPHA = edge * nose * strength * 0.32;
	} else if (kind < 1.5) {
		float r = length(uv);
		ALBEDO = vec3(0.68, 0.78, 0.80);
		ALPHA = (1.0 - smoothstep(0.32, 0.96, r)) * strength * 0.49;
	} else {
		float r = length(uv);
		float arc = 0.67 + 0.25 * sin(uv.x * 19.0 + uv.y * 13.0 + phase * 6.0);
		float ring = 1.0 - smoothstep(0.046, 0.11 + fwidth(r) * 0.40, abs(r - 0.74));
		ALBEDO = vec3(0.61, 0.70, 0.72);
		ALPHA = strength * ring * arc * 0.23;
	}
}
