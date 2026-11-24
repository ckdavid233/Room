shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D beads: filter_linear_mipmap, repeat_enable;
uniform sampler2D background: hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec2 metres=vec2(1.5,1.32);
uniform float wetness=1.;
uniform float wind=.2;
uniform float phase=0.;

void fragment(){
	vec2 p=UV*metres;
	vec4 fixed_drops=texture(beads,p*1.64+phase);
	vec2 drift=p*vec2(1.12,.70)+vec2(.13,phase-TIME*.067);
	drift.x+=.016*sin(drift.y*14.+phase);
	vec4 running=texture(beads,drift);
	float stream_gate=smoothstep(.42,.87,sin(p.x*16.5+phase)*.5+.5);
	float moving=running.b*stream_gate;
	vec2 normal=(fixed_drops.rg-.5)*fixed_drops.b+(running.rg-.5)*moving;
	float profile=max(fixed_drops.b,moving);
	float trace=max(fixed_drops.a*.71,running.a*stream_gate);
	vec2 warp=vec2(normal.x,-normal.y)*vec2(.0055,.009);
	vec3 through=textureLod(background,clamp(SCREEN_UV+warp,vec2(.001),vec2(.999)),profile*.6).rgb;
	float edge=max(dot(normal,normalize(vec2(-.48,-.87))),0.);
	float reflected=.10*edge+.04*pow(edge*1.45,3.);
	ALBEDO=through*vec3(.975,.992,1.0)+vec3(.70,.81,.87)*reflected;
	ALPHA=clamp(wetness*(.025+profile*.82+trace*.24),0.,.9);
}
