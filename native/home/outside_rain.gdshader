shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;

uniform float wetness : hint_range(0.,1.) = 0.;
uniform float daylight : hint_range(0.,1.) = .8;
varying float intensity;

void vertex(){
	vec4 drop=INSTANCE_CUSTOM;
	float clock=fract(TIME*(.74+drop.x*.59)+drop.y);
	float fall=clamp(clock/.74,0.,1.);
	// Starts fast, accelerates slightly, points aim at their own ground anchor.
	float depth=1.-pow(fall,1.14);
	float start=mix(2.88,4.4,drop.z);
	float h=depth*start;
	float length_scale=mix(.64,1.50,drop.z)*mix(.73,1.06,fall);
	VERTEX.x=VERTEX.x*mix(.53,1.24,drop.w)+h*.085;
	VERTEX.y=VERTEX.y*length_scale+h;
	float active_drop=1.-step(wetness,mix(.024,.99,drop.w));
	intensity=active_drop*smoothstep(.02,.12,fall)*(1.-smoothstep(.94,1.,fall));
	intensity*=mix(.4,1.,drop.z);
}
void fragment(){
	float stroke=1.-smoothstep(.13,.91,abs(UV.x*2.-1.));
	float taper=smoothstep(.0,.33,UV.y)*(1.-smoothstep(.77,1.,UV.y));
	vec3 steel=mix(vec3(.38,.51,.66),vec3(.61,.73,.78),daylight);
	ALBEDO=steel;
	ALPHA=stroke*taper*intensity*wetness*.44;
}
