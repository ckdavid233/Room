shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;

uniform float wetness : hint_range(0.,1.) = 0.;
uniform float daylight : hint_range(0.,1.) = .8;
varying flat vec4 seed;

void vertex(){
	seed=INSTANCE_CUSTOM;
}
void fragment(){
	float clock=fract(TIME*(.74+seed.x*.59)+seed.y);
	float t=clamp((clock-.739)/.26,0.,1.);
	float gate=step(.739,clock)*(1.-step(wetness,mix(.024,.99,seed.w)));
	vec2 p=UV*2.-1.;
	float rough=sin((p.x*4.2-p.y*.8)+seed.z*5.1)*.032;
	float radius=length(p*vec2(1.,mix(.93,1.18,seed.z)))+rough;
	float r=.025+.78*sqrt(t);
	float grazing=.28+.72*smoothstep(-.67,.57,p.y);
	float ring=1.-smoothstep(.020,.059,abs(radius-r));
	float broad=1.-smoothstep(.038,.126,abs(radius-r*.75));
	float bounce=1.-smoothstep(.025,.058,abs(radius-.19*sqrt(t)));
	float crest=step(.59,abs(sin(atan(p.y,p.x)*3.+seed.y*6.3)));
	float splash=bounce*crest*(1.-smoothstep(.08,.40,t));
	float fade=smoothstep(.01,.16,t)*(1.-smoothstep(.45,.99,t));
	ALBEDO=mix(vec3(.40,.53,.66),vec3(.56,.66,.69),daylight);
	ALPHA=gate*wetness*grazing*(ring*fade*.32+broad*fade*.12+splash*.27);
}
