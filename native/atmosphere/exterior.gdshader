shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, fog_disabled;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform bool foliage = false;
uniform float daylight : hint_range(0.,1.) = .8;
varying vec3 world;
varying vec3 direction;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	direction = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	// SurfaceTool vertex RGBA stores authored sRGB tints, unlike sampled source_color.
	vec3 base = pow(max(COLOR.rgb, vec3(0.)), vec3(foliage ? 1.72 : 2.18));
	if (foliage) {
		vec4 tex = texture(atlas, UV);
		if (tex.a < .42) { discard; }
		base *= tex.rgb;
	} else {
		// Small grain and larger damp patches keep straight masonry from reading as plastic.
		float grain = fract(sin(dot(floor(world * 94.), vec3(127.1, 311.7, 74.7))) * 43758.5453);
		float cloud = sin(world.x * 3.5 + world.z * 4.7) * sin(world.z * 2.7 - world.y * 5.1);
		base *= .89 + .20 * grain + .10 * cloud;
	}
	float light = .62 + .26 * max(dot(direction, normalize(vec3(-.4, .8, .4))),0.);
	vec3 twilight = vec3(.046,.072,.125);
	vec3 sun = vec3(.91,.87,.80);
	ALBEDO = base * light * mix(twilight, sun, daylight);
	// Force the inexpensive forward transparent pass: the far HDR and interior RT buffers
	// are not rebuilt on account of a few static decorative exterior pixels.
	ALPHA = .999;
}
