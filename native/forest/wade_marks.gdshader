shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never;
uniform int effect = 0;
varying vec4 data;
void vertex() {
	data = INSTANCE_CUSTOM;
}
float ellipse(vec2 p, vec2 center, vec2 radius) {
	return 1.0 - smoothstep(.88,1.0,length((p-center)/radius));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float strength = data.x;
	float grain = fract(sin(dot(floor(UV * vec2(67.0,87.0)),vec2(121.39,323.72)))*43758.5453);
	if (effect == 0) {
		// Boot sole: left/right arch, distinct heel and toe, with wet tread gaps.
		p.x *= data.y < 0.5 ? -1.0 : 1.0;
		float toe = ellipse(p, vec2(-.11,-.50),vec2(.84,.49));
		float ball = ellipse(p,vec2(-.07,-.20),vec2(.77,.48));
		float heel = ellipse(p,vec2(.12,.60),vec2(.62,.36));
		float arch = ellipse(p,vec2(.24,.25),vec2(.41,.39))*.56;
		float tread = .74 + .26 * smoothstep(.15,.46,abs(fract((p.y + .095 * abs(p.x))*5.3)-.5));
		float ink = max(max(toe,ball),max(heel,arch));
		float board = data.z;
		ALBEDO = mix(vec3(.043,.039,.026),vec3(.045,.026,.019),board);
		ROUGHNESS = mix(.66,.24,board);
		SPECULAR = mix(.25,.48,board);
		ALPHA = ink * strength * tread * (.76+.24*grain) * mix(.63,.51,board);
	} else if (effect == 1) {
		float theta = atan(p.y,p.x);
		float d = length(p);
		float inner = 1.0 - smoothstep(.009,.035,abs(d-.64 + .027*sin(theta*7.0 + data.z)));
		float outer = 1.0 - smoothstep(.009,.030,abs(d-.85 + .018*cos(theta*13.0 - data.z)));
		float streak_a = smoothstep(-.02,.64,sin(theta*5.0+data.z+3.0*data.y));
		float streak_b = smoothstep(.12,.72,sin(theta*7.0-data.z+2.0*data.y));
		ALBEDO = vec3(.21,.31,.29);
		SPECULAR = .32;
		ROUGHNESS = .29;
		ALPHA = (inner*.20*streak_a + outer*.27*streak_b) * strength;
	} else {
		float mask = 1.0 - smoothstep(.19,.97,length(p * vec2(.96,1.)));
		ALBEDO = vec3(.67,.81,.79);
		ROUGHNESS = .19;
		SPECULAR = .71;
		ALPHA = mask * strength;
	}
}
