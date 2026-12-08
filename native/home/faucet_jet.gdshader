shader_type spatial;
render_mode shadows_disabled, blend_mix, specular_schlick_ggx;

uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float fall_length = 0.392;
uniform float initial_speed = 0.42;
const float TAU_ = 6.28318530718;

float travel(float v) {
	return (sqrt(initial_speed * initial_speed + 19.62 * v * fall_length) - initial_speed) / 9.81;
}

void vertex() {
	float v = UV.y;
	float speed = sqrt(initial_speed * initial_speed + 19.62 * v * fall_length);
	float t = TIME - travel(v);
	float source = 1.0 + sin(t * 48.0) * 0.055 + sin(t * 91.0 + UV.x * TAU_) * 0.042;
	// Conservation of discharge: a faster portion of a falling jet is narrower.
	VERTEX.xz *= sqrt(initial_speed / speed) * source;
	VERTEX.xz += 0.00085 * smoothstep(0.10, 1.0, v) * vec2(sin(t * 23.0), cos(t * 29.0));
}

void fragment() {
	float v = UV.y;
	if (v > progress) { discard; }
	float t = TIME - travel(v);
	float azimuth = UV.x * TAU_;
	float ridge = sin(t * 86.0 + sin(azimuth * 3.0) * 1.5);
	float cords = sin(azimuth * 7.0 + sin(t * 54.0));
	float shell = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.3);
	float silver = smoothstep(0.15, 0.88, ridge * cords) * smoothstep(0.12, 0.97, v);
	float nose = 1.0 - smoothstep(0.0, 0.028, progress - v);
	nose *= 1.0 - step(0.9999, progress);
	ALBEDO = mix(vec3(0.29, 0.35, 0.37), vec3(0.81, 0.88, 0.87), shell * 0.62 + silver * 0.34);
	ROUGHNESS = mix(0.105, 0.18, silver);
	SPECULAR = 0.49;
	ALPHA = clamp(0.18 + shell * 0.27 + silver * 0.30 + nose * 0.16, 0.13, 0.58);
}
