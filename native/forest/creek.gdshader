shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, diffuse_lambert, specular_schlick_ggx;

// Metric flow, no scene color or depth read. Terrain depth comes from mesh UV2.x.
varying vec3 site;
varying vec3 normal_world;
uniform vec4 boot_contacts[4]; // local X, local Z, seconds since impact, and amplitude
#include "res://forest/waterways_flow.gdshaderinc"

void vertex() {
	float stream = 1. - COLOR.a;
	float s = (VERTEX.z - TIME * 1.07);
	float a = s * 5.5 + VERTEX.x * 4.0;
	float b = s * 9.2 - VERTEX.x * 7.2;
	VERTEX.y += stream * (0.0049 * sin(a) + 0.0028 * sin(b));
	site = VERTEX;
	normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float pearl(vec2 p) {
	float n = sin(p.x * 22.3 + sin(p.y * 3.9) * 1.9);
	float m = sin(p.x * 37.1 - p.y * 17.2 + n * 1.3);
	return smoothstep(0.68, 1.49, n * 0.62 + m);
}

float rock_wake(vec2 p, vec2 rock, float width) {
	vec2 d = p - rock;
	float downstream = max(d.y, 0.);
	float split = abs(d.x) - (width * 0.75 + downstream * 0.19);
	float whisker = 1. - smoothstep(0.019, 0.096 + downstream * 0.086, abs(split));
	float bow = 1. - smoothstep(0.034, 0.119, abs(length(d * vec2(1., 1.38)) - width));
	return max(bow * (1. - smoothstep(-0.09, 0.24, d.y)), whisker *
		smoothstep(-width * 0.45, width * 0.55, d.y) * (1. - smoothstep(0.08, 1.87, downstream)));
}

vec3 local_current(vec2 p) {
	float long_wave = sin(p.x * 19.7 + p.y * 5.7);
	float cross_wave = cos(p.x * 31.2 - p.y * 9.1 + .48 * long_wave);
	return vec3(long_wave, cross_wave, pearl(p*vec2(.97,.83)));
}

void fragment() {
	float fall = step(0.5, COLOR.a);
	float depth = max(UV2.x, 0.);
	float deep = smoothstep(0.019, 0.43, depth);
	float river_center = abs(UV.x * 2. - 1.);
	float bank = 1. - smoothstep(0.014, 0.101, depth);
	float speed = mix(0.57 + 0.59 * (1. - pow(river_center, 1.7)), 2.03 + UV2.y * 1.02, fall);
	// Spatial phase is divided by local speed: the waterfall accelerates without
	// using a TIME*speed term that stretches and reverses the flow over time.
	float t = TIME - (UV.y + 8.78) / (0.6 + 0.55 * (1. - river_center));
	float f = mix(t, TIME - UV2.y * (0.95 - UV2.y * 0.26), fall);
	float lateral = site.x * 4.0 - 0.31 * sin(UV.y * 5.5 - TIME * 5.885);
	vec2 film = vec2(lateral, f * 0.72);
	// Waterways' two phase weights hide the reset; a local flow vector derives
	// from d(channel)/dz, not a uniform diagonal scrolling over the rocks.
	float bend = clamp((1.0 - UV.y) * .10, 0.0, 1.0);
	float dx = .3045 * cos(UV.y * .29 + .67) + 1.308 * bend * (1.0 - bend);
	vec2 current_heading = normalize(vec2(dx,1.0));
	vec2 flow = current_heading * speed * 1.27;
	float phase = TIME * .79 + .11 * sin(site.x*1.7 + UV.y*1.3) + .18 * cos(UV.x*8.4);
	vec2 tile_jump = vec2(.24,.2083333);
	vec3 tiling = vec3(1.27,1.02,1.0);
	vec3 advect_a = FlowUVW(site.xz,flow,tile_jump,tiling,phase,false);
	vec3 advect_b = FlowUVW(site.xz,flow,tile_jump,tiling,phase,true);
	vec3 moving = local_current(advect_a.xy) * advect_a.z + local_current(advect_b.xy) * advect_b.z;
	float cap = mix(pearl(film),moving.z,.71);
	float broad = sin(site.x * 4.0 + (UV.y - TIME * 1.07) * 5.5);
	float fine = sin(-site.x * 7.2 + (UV.y - TIME * 1.07) * 9.2);
	float micro = mix(cos(site.x * 23.1 + f * 14.2) * sin(f * 22.3 - site.x * 9.1),moving.x * .66 + moving.y * .34,.73);
	float edge = smoothstep(0.945, 1.0, river_center);

	vec2 p = site.xz;
	float wakes = rock_wake(p, vec2(1.15, 4.62), 0.33);
	wakes = max(wakes, rock_wake(p, vec2(-2.81, 7.29), 0.22));
	wakes = max(wakes, rock_wake(p, vec2(-2.35, -5.68), 0.25));
	float hit = smoothstep(-8.86, -8.67, p.y) * (1. - smoothstep(-8.50, -6.51, p.y));
	float impact = hit * (1. - smoothstep(0.30, 0.80, river_center + broad * 0.11));
	float sheet = sin(UV.x * 61.9 + sin(f * 9.2 + UV.x * 15.) * (0.69 + UV2.y * 1.54) + f * 5.1) +
		0.56 * sin(UV.x * 118.8 - f * 16.2 + micro * 0.44);
	float aeration = smoothstep(-0.13, 1.12, sheet + 0.29 * micro + UV2.y * 0.42);
	// Slow asymmetric seams and sparse fine strands carry the eye downstream
	// even looking steeply into the clear shallows. Neither is a scrolling bitmap.
	float ribbon_phase = UV.x * 43.1 + sin(f * 1.71 + UV.x * 11.3) * 1.59 + .41 * fine;
	float ribbons = smoothstep(.70,.95,cos(ribbon_phase)) *
		smoothstep(.07,.89,sin(f*6.1+sin(UV.x*18.9))) * (1.0 - edge);
	float shear = abs(UV.x * 2.0 - 1.0) * .39 + .39 * wakes;
	float foam = clamp(mix(cap * ((1. - edge) * bank * 0.22 + impact * 0.72 + wakes * 0.61)
		+ impact * 0.09 + ribbons * shear * 0.19, aeration * 0.74 + UV2.y * cap * 0.17, fall), 0., 0.86);

	// PBR receives actual scene sky/reflection probes and sun; vary surface
	// orientation, not a stretched bitmap purporting to be a reflection.
	vec3 n = normalize(normal_world + vec3(
		mix(broad * 0.026 - fine * 0.031 + micro * 0.025, sheet * 0.072, fall),
		micro * 0.012,
		mix(broad * 0.031 + fine * 0.033, micro * 0.021, fall)) * (0.61 + speed * 0.31));
	if (fall < 0.5) {
		vec2 pressure = vec2(0.);
		for (int i = 0; i < 4; i++) {
			vec4 contact = boot_contacts[i];
			if (contact.w < 0.01) {
				continue;
			}
			vec2 dist = site.xz - contact.xy - vec2(0.,contact.z * 0.25);
			float dist2 = dot(dist,dist);
			if (dist2 > .68 * .68) {
				continue;
			}
			float d = sqrt(dist2);
			float radius = (.10+.53*sqrt(clamp(contact.z/1.06,0.,1.))) *
				mix(.68,1.,contact.w) * .76;
			float band = d-radius;
			float envelope = (1.-abs(clamp(band/.15,-1.,1.))) *
				(1.-smoothstep(.16,1.06,contact.z));
			pressure += (dist/max(d,.025)) * sin(band*57.) * envelope * contact.w * .278;
		}
		n = normalize(n + vec3(pressure.x,0.,pressure.y));
	}
	vec3 facing = normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(site, 1.)).xyz);
	if (dot(n, facing) < 0.) {
		n = -n;
	}
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
	float fresnel = pow(1. - clamp(dot(n, facing), 0., 1.), 5.);
	vec3 tint = mix(vec3(0.14, 0.21, 0.175), vec3(0.023, 0.084, 0.068), deep);
	tint = mix(tint, vec3(0.07, 0.15, 0.145), fall);
	ALBEDO = mix(tint + vec3(.021,.035,.032)*ribbons*(1.0-deep*.46)*(1.0-fall), vec3(0.66, 0.73, 0.70), foam);
	SPECULAR = mix(0.249, 0.22, foam);
	ROUGHNESS = mix(0.096 + (0.055 + 0.054 * hit) * abs(micro), 0.67, foam);
	float transmission = 1. - exp(-depth * 4.65);
	float opacity = mix(0.08 + transmission * 0.73, 0.23 + UV2.y * 0.19, fall);
	ALPHA = (1. - (1. - opacity) * (1. - fresnel * 0.78) * (1. - foam * 0.91)) *
		(1. - edge) * mix(smoothstep(-0.014, 0.016, UV2.x), 1., fall);
}
