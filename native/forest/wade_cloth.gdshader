shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform float amount = 0.0;
uniform float hem = 0.0;
uniform float sole_y = 0.0;
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float local_y = place.y - sole_y;
	float wick = sin(place.x*53.0 + place.z*29.0) * .008 + sin(place.z*103.0 - place.x*73.0) * .005;
	float depth = hem + wick - local_y;
	float line = smoothstep(-.026,.028,depth);
	if (line * amount < .005 || local_y > .64) {
		discard;
	}
	float fibre = .5 + .5*sin(UV.x*650.0+sin(UV.y*201.0)*.7)*cos(UV.y*490.0);
	float saturation = .75 + .25*smoothstep(0.0,.12,depth);
	ALBEDO = mix(vec3(.026,.036,.039),vec3(.055,.063,.062),fibre);
	ROUGHNESS = mix(.62,.30,amount * saturation);
	SPECULAR = .38;
	ALPHA = line * amount * saturation * (.43 + .06 * fibre);
}
